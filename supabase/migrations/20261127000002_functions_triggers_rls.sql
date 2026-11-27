-- ============================================================================
-- Toplan & Oyna MVP - Functions, Triggers, Storage, Realtime & RLS Policies
-- Migration: 20261127000002_functions_triggers_rls.sql
-- ============================================================================

-- 1. Auto-create profile row upon Supabase Auth signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.profiles (id, full_name, username, avatar_url)
    VALUES (
        NEW.id,
        COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1), 'Yeni Oyuncu'),
        LOWER(
            REGEXP_REPLACE(
                COALESCE(NEW.raw_user_meta_data->>'username', split_part(NEW.email, '@', 1)),
                '[^a-zA-Z0-9_]',
                '',
                'g'
            )
        ) || '_' || SUBSTR(NEW.id::TEXT, 1, 4),
        NEW.raw_user_meta_data->>'avatar_url'
    )
    ON CONFLICT (id) DO NOTHING;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 2. Sync latitude/longitude with PostGIS GEOGRAPHY(Point, 4326)
CREATE OR REPLACE FUNCTION public.sync_event_location()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.latitude IS NOT NULL AND NEW.longitude IS NOT NULL THEN
        NEW.location := ST_SetSRID(ST_MakePoint(NEW.longitude, NEW.latitude), 4326)::GEOGRAPHY;
    ELSIF NEW.location IS NOT NULL AND (NEW.latitude IS NULL OR NEW.longitude IS NULL) THEN
        NEW.longitude := ST_X(NEW.location::GEOMETRY);
        NEW.latitude := ST_Y(NEW.location::GEOMETRY);
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_event_location ON public.events;
CREATE TRIGGER trg_sync_event_location
    BEFORE INSERT OR UPDATE OF latitude, longitude, location ON public.events
    FOR EACH ROW EXECUTE FUNCTION public.sync_event_location();

-- 3. Automatically add the event host as the first confirmed participant
CREATE OR REPLACE FUNCTION public.auto_add_host_participant()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_default_side TEXT := 'NONE';
    v_default_role TEXT := 'Kaptan';
BEGIN
    IF NEW.category IN ('football', 'basketball') THEN
        v_default_side := 'A';
    END IF;

    INSERT INTO public.event_participants (
        event_id,
        user_id,
        added_by,
        role_or_position,
        slot_index,
        team_side,
        join_status,
        payment_status
    ) VALUES (
        NEW.id,
        NEW.host_id,
        NEW.host_id,
        v_default_role,
        0,
        v_default_side,
        'CONFIRMED',
        'VERIFIED'
    );
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_auto_add_host_participant ON public.events;
CREATE TRIGGER trg_auto_add_host_participant
    AFTER INSERT ON public.events
    FOR EACH ROW EXECUTE FUNCTION public.auto_add_host_participant();

-- 4. Automatically recount confirmed participants & update OPEN / FULL status
CREATE OR REPLACE FUNCTION public.recount_event_participants()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_event_id UUID;
    v_confirmed_count INT;
    v_max INT;
    v_current_status TEXT;
BEGIN
    v_event_id := COALESCE(NEW.event_id, OLD.event_id);

    SELECT COUNT(*) INTO v_confirmed_count
    FROM public.event_participants
    WHERE event_id = v_event_id AND join_status = 'CONFIRMED';

    SELECT max_participants, status INTO v_max, v_current_status
    FROM public.events
    WHERE id = v_event_id;

    IF v_max IS NOT NULL THEN
        UPDATE public.events
        SET current_participants_count = v_confirmed_count,
            status = CASE
                WHEN v_current_status IN ('COMPLETED', 'CANCELLED') THEN v_current_status
                WHEN v_confirmed_count >= v_max THEN 'FULL'
                ELSE 'OPEN'
            END
        WHERE id = v_event_id;
    END IF;

    RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS trg_recount_event_participants ON public.event_participants;
CREATE TRIGGER trg_recount_event_participants
    AFTER INSERT OR UPDATE OR DELETE ON public.event_participants
    FOR EACH ROW EXECUTE FUNCTION public.recount_event_participants();

-- 5. PostGIS Nearby Events RPC
CREATE OR REPLACE FUNCTION public.nearby_events(
    p_lat DOUBLE PRECISION,
    p_lng DOUBLE PRECISION,
    p_radius_km DOUBLE PRECISION DEFAULT 25.0,
    p_category TEXT DEFAULT NULL
)
RETURNS SETOF public.events
LANGUAGE sql
STABLE
AS $$
    SELECT e.*
    FROM public.events e
    WHERE e.status IN ('OPEN', 'FULL')
      AND (p_category IS NULL OR e.category = p_category)
      AND (
          e.location IS NULL
          OR ST_DWithin(
              e.location,
              ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::GEOGRAPHY,
              p_radius_km * 1000.0
          )
      )
    ORDER BY e.start_time ASC;
$$;

-- 6. Post-Event Attendance & Reliability Score (-15 on No-Show) RPC
CREATE OR REPLACE FUNCTION public.submit_event_attendance(
    p_event_id UUID,
    p_records JSONB -- Format: [{"participant_id": "uuid", "attended": true}, ...]
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_host_id UUID;
    v_already_done BOOLEAN;
    v_item JSONB;
    v_participant_id UUID;
    v_attended BOOLEAN;
    v_target_user_id UUID;
BEGIN
    SELECT host_id, attendance_completed
    INTO v_host_id, v_already_done
    FROM public.events
    WHERE id = p_event_id;

    IF v_host_id IS NULL THEN
        RAISE EXCEPTION 'Etkinlik bulunamadı.';
    END IF;

    IF v_host_id <> auth.uid() THEN
        RAISE EXCEPTION 'Sadece etkinlik organizatörü yoklama alabilir.';
    END IF;

    IF v_already_done THEN
        RAISE EXCEPTION 'Bu etkinlik için yoklama zaten tamamlandı.';
    END IF;

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_records)
    LOOP
        v_participant_id := (v_item->>'participant_id')::UUID;
        v_attended := (v_item->>'attended')::BOOLEAN;

        UPDATE public.event_participants
        SET attended = v_attended
        WHERE id = v_participant_id AND event_id = p_event_id
        RETURNING user_id INTO v_target_user_id;

        IF v_target_user_id IS NOT NULL THEN
            IF v_attended THEN
                UPDATE public.profiles
                SET matches_played = matches_played + 1,
                    reliability_score = LEAST(100, reliability_score + 2)
                WHERE id = v_target_user_id;
            ELSE
                UPDATE public.profiles
                SET no_show_count = no_show_count + 1,
                    reliability_score = GREATEST(0, reliability_score - 15)
                WHERE id = v_target_user_id;
            END IF;
        END IF;
    END LOOP;

    UPDATE public.events
    SET status = 'COMPLETED',
        attendance_completed = TRUE
    WHERE id = p_event_id;
END;
$$;

-- ============================================================================
-- Row Level Security (RLS)
-- ============================================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_messages ENABLE ROW LEVEL SECURITY;

-- Profiles Policies
CREATE POLICY "Profiles are viewable by everyone"
    ON public.profiles FOR SELECT
    USING (TRUE);

CREATE POLICY "Users can insert own profile"
    ON public.profiles FOR INSERT
    WITH CHECK (auth.uid() = id);

CREATE POLICY "Users can update own profile"
    ON public.profiles FOR UPDATE
    USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id);

-- Events Policies
CREATE POLICY "Events are viewable by everyone"
    ON public.events FOR SELECT
    USING (TRUE);

CREATE POLICY "Authenticated users can create events"
    ON public.events FOR INSERT
    WITH CHECK (auth.uid() = host_id);

CREATE POLICY "Hosts can update their own events"
    ON public.events FOR UPDATE
    USING (auth.uid() = host_id)
    WITH CHECK (auth.uid() = host_id);

CREATE POLICY "Hosts can delete their own events"
    ON public.events FOR DELETE
    USING (auth.uid() = host_id);

-- Event Participants Policies
CREATE POLICY "Event participants are viewable by everyone"
    ON public.event_participants FOR SELECT
    USING (TRUE);

CREATE POLICY "Users can join events or hosts can add guests"
    ON public.event_participants FOR INSERT
    WITH CHECK (
        auth.uid() = user_id
        OR EXISTS (
            SELECT 1 FROM public.events e
            WHERE e.id = event_id AND e.host_id = auth.uid()
        )
    );

CREATE POLICY "Participants can update own record or host can manage squad/payments"
    ON public.event_participants FOR UPDATE
    USING (
        auth.uid() = user_id
        OR EXISTS (
            SELECT 1 FROM public.events e
            WHERE e.id = event_id AND e.host_id = auth.uid()
        )
    );

CREATE POLICY "Participants can leave or host can remove"
    ON public.event_participants FOR DELETE
    USING (
        auth.uid() = user_id
        OR EXISTS (
            SELECT 1 FROM public.events e
            WHERE e.id = event_id AND e.host_id = auth.uid()
        )
    );

-- Event Messages Policies (Only registered event participants & host can read/send)
CREATE POLICY "Registered participants can read event messages"
    ON public.event_messages FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.event_participants ep
            WHERE ep.event_id = event_messages.event_id
              AND ep.user_id = auth.uid()
              AND ep.join_status = 'CONFIRMED'
        )
        OR EXISTS (
            SELECT 1 FROM public.events e
            WHERE e.id = event_messages.event_id
              AND e.host_id = auth.uid()
        )
    );

CREATE POLICY "Registered participants can send event messages"
    ON public.event_messages FOR INSERT
    WITH CHECK (
        auth.uid() = sender_id
        AND (
            EXISTS (
                SELECT 1 FROM public.event_participants ep
                WHERE ep.event_id = event_messages.event_id
                  AND ep.user_id = auth.uid()
                  AND ep.join_status = 'CONFIRMED'
            )
            OR EXISTS (
                SELECT 1 FROM public.events e
                WHERE e.id = event_messages.event_id
                  AND e.host_id = auth.uid()
            )
        )
    );

-- ============================================================================
-- Storage Buckets (avatars & receipts)
-- ============================================================================
INSERT INTO storage.buckets (id, name, public)
VALUES
    ('avatars', 'avatars', TRUE),
    ('receipts', 'receipts', TRUE)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "Public read access for avatars and receipts"
    ON storage.objects FOR SELECT
    USING (bucket_id IN ('avatars', 'receipts'));

CREATE POLICY "Authenticated users can upload avatars and receipts"
    ON storage.objects FOR INSERT
    WITH CHECK (
        bucket_id IN ('avatars', 'receipts')
        AND auth.role() = 'authenticated'
    );

-- ============================================================================
-- Supabase Realtime Publication
-- ============================================================================
ALTER PUBLICATION supabase_realtime ADD TABLE public.event_messages;
ALTER PUBLICATION supabase_realtime ADD TABLE public.event_participants;
