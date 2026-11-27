-- ============================================================================
-- TOPLAN & OYNA — TEK SEFERDE TAM SUPABASE KURULUM DOSYASI (IDEMPOTENT)
-- Kullanım:
--   1. Supabase Dashboard -> SQL Editor -> "New query" açın.
--   2. Bu dosyanın TAMAMINI (Ctrl+A -> Ctrl+C) yapıştırın.
--   3. ÖNEMLİ: Fare ile tek bir satırı seçili bırakmayın (hiçbir yer mavi seçili
--      olmasın, yoksa Supabase sadece seçili satırı çalıştırır!) ve "Run"a basın.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "postgis";

SET search_path = public, extensions;

-- ============================================================================
-- 1. TABLOLAR
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    username TEXT UNIQUE,
    avatar_url TEXT,
    bio TEXT,
    city TEXT,
    district TEXT,
    favorite_categories TEXT[] NOT NULL DEFAULT '{}'::TEXT[],
    preferred_positions JSONB NOT NULL DEFAULT '{}'::JSONB,
    reliability_score INT NOT NULL DEFAULT 100 CHECK (reliability_score >= 0 AND reliability_score <= 100),
    matches_played INT NOT NULL DEFAULT 0 CHECK (matches_played >= 0),
    no_show_count INT NOT NULL DEFAULT 0 CHECK (no_show_count >= 0),
    elo_rating INT NOT NULL DEFAULT 1200,
    wins_count INT NOT NULL DEFAULT 0,
    mvp_count INT NOT NULL DEFAULT 0,
    endorsement_counts JSONB NOT NULL DEFAULT '{"punctual":0,"fair_play":0,"communicative":0}'::JSONB,
    fcm_token TEXT,
    onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE,
    terms_accepted_at TIMESTAMPTZ DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.profiles
    ADD COLUMN IF NOT EXISTS elo_rating INT NOT NULL DEFAULT 1200,
    ADD COLUMN IF NOT EXISTS wins_count INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS mvp_count INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS endorsement_counts JSONB NOT NULL DEFAULT '{"punctual":0,"fair_play":0,"communicative":0}'::JSONB,
    ADD COLUMN IF NOT EXISTS terms_accepted_at TIMESTAMPTZ DEFAULT NOW();

CREATE INDEX IF NOT EXISTS idx_profiles_city_district ON public.profiles (city, district);
CREATE INDEX IF NOT EXISTS idx_profiles_favorite_categories ON public.profiles USING GIN (favorite_categories);

CREATE TABLE IF NOT EXISTS public.clubs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    category TEXT NOT NULL CHECK (
        category IN ('football', 'basketball', 'tennis', 'board_game', 'esports', 'social')
    ),
    city TEXT,
    district TEXT,
    is_private BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.club_members (
    club_id UUID NOT NULL REFERENCES public.clubs(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    role TEXT NOT NULL DEFAULT 'MEMBER' CHECK (role IN ('OWNER', 'ADMIN', 'MEMBER')),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (club_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    host_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    club_id UUID REFERENCES public.clubs(id) ON DELETE SET NULL,
    category TEXT NOT NULL CHECK (
        category IN ('football', 'basketball', 'tennis', 'board_game', 'esports', 'social')
    ),
    title TEXT NOT NULL,
    description TEXT,
    venue_name TEXT NOT NULL,
    location GEOGRAPHY(Point, 4326),
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    city TEXT,
    district TEXT,
    start_time TIMESTAMPTZ NOT NULL,
    duration_minutes INT NOT NULL DEFAULT 60 CHECK (duration_minutes > 0),
    max_participants INT NOT NULL CHECK (max_participants >= 2),
    current_participants_count INT NOT NULL DEFAULT 1 CHECK (current_participants_count >= 0),
    price_per_person NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (price_per_person >= 0),
    payment_info TEXT,
    requires_approval BOOLEAN NOT NULL DEFAULT FALSE,
    is_recurring_weekly BOOLEAN NOT NULL DEFAULT FALSE,
    parent_series_id UUID REFERENCES public.events(id) ON DELETE SET NULL,
    sos_active BOOLEAN NOT NULL DEFAULT FALSE,
    sos_message TEXT,
    payment_hold_minutes INT,
    checkin_qr_token TEXT UNIQUE DEFAULT upper(substr(encode(gen_random_bytes(5), 'hex'), 1, 8)),
    score_team_a INT,
    score_team_b INT,
    score_summary TEXT,
    metadata JSONB NOT NULL DEFAULT '{}'::JSONB,
    status TEXT NOT NULL DEFAULT 'OPEN' CHECK (
        status IN ('OPEN', 'FULL', 'COMPLETED', 'CANCELLED')
    ),
    attendance_completed BOOLEAN NOT NULL DEFAULT FALSE,
    invite_code TEXT UNIQUE NOT NULL DEFAULT upper(substr(encode(gen_random_bytes(4), 'hex'), 1, 6)),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.events
    ADD COLUMN IF NOT EXISTS club_id UUID REFERENCES public.clubs(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS is_recurring_weekly BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS parent_series_id UUID REFERENCES public.events(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS sos_active BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS sos_message TEXT,
    ADD COLUMN IF NOT EXISTS payment_hold_minutes INT,
    ADD COLUMN IF NOT EXISTS checkin_qr_token TEXT UNIQUE DEFAULT upper(substr(encode(gen_random_bytes(5), 'hex'), 1, 8)),
    ADD COLUMN IF NOT EXISTS score_team_a INT,
    ADD COLUMN IF NOT EXISTS score_team_b INT,
    ADD COLUMN IF NOT EXISTS score_summary TEXT;

ALTER TABLE public.events
    DROP CONSTRAINT IF EXISTS chk_online_esports_free,
    ADD CONSTRAINT chk_online_esports_free CHECK (
        (category <> 'esports' AND (location IS NOT NULL OR latitude IS NOT NULL)) OR price_per_person = 0
    );

CREATE INDEX IF NOT EXISTS idx_events_category_status_time ON public.events (category, status, start_time);
CREATE INDEX IF NOT EXISTS idx_events_city_district ON public.events (city, district);
CREATE INDEX IF NOT EXISTS idx_events_location_gist ON public.events USING GIST (location);
CREATE INDEX IF NOT EXISTS idx_events_invite_code ON public.events (invite_code);

CREATE TABLE IF NOT EXISTS public.event_participants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
    user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    guest_name TEXT,
    added_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    role_or_position TEXT NOT NULL DEFAULT 'Oyuncu',
    slot_index INT,
    team_side TEXT NOT NULL DEFAULT 'NONE' CHECK (team_side IN ('A', 'B', 'NONE')),
    join_status TEXT NOT NULL DEFAULT 'CONFIRMED' CHECK (
        join_status IN ('PENDING', 'CONFIRMED', 'WAITLIST', 'CANCELLED')
    ),
    payment_status TEXT NOT NULL DEFAULT 'UNPAID' CHECK (
        payment_status IN ('UNPAID', 'RECEIPT_UPLOADED', 'VERIFIED')
    ),
    receipt_url TEXT,
    attended BOOLEAN,
    checked_in_at TIMESTAMPTZ,
    payment_due_at TIMESTAMPTZ,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_participant_identity CHECK (user_id IS NOT NULL OR guest_name IS NOT NULL)
);

ALTER TABLE public.event_participants
    ADD COLUMN IF NOT EXISTS checked_in_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS payment_due_at TIMESTAMPTZ;

CREATE UNIQUE INDEX IF NOT EXISTS uq_event_active_user
    ON public.event_participants (event_id, user_id)
    WHERE user_id IS NOT NULL AND join_status <> 'CANCELLED';

CREATE INDEX IF NOT EXISTS idx_event_participants_event ON public.event_participants (event_id, join_status);
CREATE INDEX IF NOT EXISTS idx_event_participants_user ON public.event_participants (user_id);

CREATE TABLE IF NOT EXISTS public.event_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    content TEXT NOT NULL CHECK (char_length(trim(content)) > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_event_messages_event_time ON public.event_messages (event_id, created_at ASC);

CREATE TABLE IF NOT EXISTS public.player_endorsements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
    from_user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    to_user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    badge TEXT NOT NULL CHECK (badge IN ('punctual', 'fair_play', 'communicative', 'mvp')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_endorsement_per_badge UNIQUE (event_id, from_user_id, badge),
    CONSTRAINT chk_no_self_endorse CHECK (from_user_id <> to_user_id)
);

CREATE TABLE IF NOT EXISTS public.event_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
    reporter_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    reason TEXT NOT NULL CHECK (
        reason IN ('fake_event', 'suspicious_iban', 'commercial_spam', 'harassment', 'other')
    ),
    details TEXT,
    status TEXT NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'REVIEWED', 'ACTIONED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_one_report_per_user UNIQUE (event_id, reporter_id)
);

CREATE TABLE IF NOT EXISTS public.blocked_users (
    blocker_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    blocked_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (blocker_id, blocked_id),
    CONSTRAINT chk_cannot_block_self CHECK (blocker_id <> blocked_id)
);

-- ============================================================================
-- 2. TETİKLEYİCİLER (TRIGGERS) VE RPC FONKSİYONLARI
-- ============================================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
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

CREATE OR REPLACE FUNCTION public.sync_event_location()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public, extensions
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

CREATE OR REPLACE FUNCTION public.enforce_paid_event_host_trust()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_score INT;
BEGIN
    IF NEW.price_per_person > 0 THEN
        SELECT reliability_score INTO v_score FROM public.profiles WHERE id = NEW.host_id;
        IF COALESCE(v_score, 0) < 75 THEN
            RAISE EXCEPTION 'Ücretli etkinlik açabilmek için güven puanınızın en az 75 olması gerekir.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_paid_event_host_trust ON public.events;
CREATE TRIGGER trg_enforce_paid_event_host_trust
    BEFORE INSERT OR UPDATE OF price_per_person ON public.events
    FOR EACH ROW EXECUTE FUNCTION public.enforce_paid_event_host_trust();

CREATE OR REPLACE FUNCTION public.auto_add_host_participant()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_default_side TEXT := 'NONE';
BEGIN
    IF NEW.category IN ('football', 'basketball') THEN
        v_default_side := 'A';
    END IF;

    INSERT INTO public.event_participants (
        event_id, user_id, added_by, role_or_position, slot_index, team_side, join_status, payment_status
    ) VALUES (
        NEW.id, NEW.host_id, NEW.host_id, 'Kaptan', 0, v_default_side, 'CONFIRMED', 'VERIFIED'
    )
    ON CONFLICT DO NOTHING;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_auto_add_host_participant ON public.events;
CREATE TRIGGER trg_auto_add_host_participant
    AFTER INSERT ON public.events
    FOR EACH ROW EXECUTE FUNCTION public.auto_add_host_participant();

CREATE OR REPLACE FUNCTION public.recount_event_participants()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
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

CREATE OR REPLACE FUNCTION public.nearby_events(
    p_lat DOUBLE PRECISION,
    p_lng DOUBLE PRECISION,
    p_radius_km DOUBLE PRECISION DEFAULT 25.0,
    p_category TEXT DEFAULT NULL
)
RETURNS SETOF public.events
LANGUAGE sql
STABLE
SET search_path = public, extensions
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

CREATE OR REPLACE FUNCTION public.submit_event_attendance(
    p_event_id UUID,
    p_records JSONB
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_host_id UUID;
    v_already_done BOOLEAN;
    v_item JSONB;
    v_participant_id UUID;
    v_attended BOOLEAN;
    v_target_user_id UUID;
BEGIN
    SELECT host_id, attendance_completed INTO v_host_id, v_already_done
    FROM public.events WHERE id = p_event_id;

    IF v_host_id IS NULL THEN RAISE EXCEPTION 'Etkinlik bulunamadı.'; END IF;
    IF v_host_id <> auth.uid() THEN RAISE EXCEPTION 'Sadece etkinlik organizatörü yoklama alabilir.'; END IF;
    IF v_already_done THEN RAISE EXCEPTION 'Bu etkinlik için yoklama zaten tamamlandı.'; END IF;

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
    SET status = 'COMPLETED', attendance_completed = TRUE
    WHERE id = p_event_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.spawn_next_weekly_event(p_event_id UUID)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_src public.events%ROWTYPE;
    v_new_id UUID;
BEGIN
    SELECT * INTO v_src FROM public.events WHERE id = p_event_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'Kaynak etkinlik bulunamadı.'; END IF;
    IF v_src.host_id <> auth.uid() THEN RAISE EXCEPTION 'Sadece organizatör sonraki hafta etkinliğini oluşturabilir.'; END IF;

    INSERT INTO public.events (
        host_id, club_id, category, title, description, venue_name,
        location, latitude, longitude, city, district,
        start_time, duration_minutes, max_participants, price_per_person,
        payment_info, requires_approval, metadata,
        is_recurring_weekly, parent_series_id, payment_hold_minutes
    ) VALUES (
        v_src.host_id, v_src.club_id, v_src.category, v_src.title, v_src.description, v_src.venue_name,
        v_src.location, v_src.latitude, v_src.longitude, v_src.city, v_src.district,
        v_src.start_time + INTERVAL '7 days', v_src.duration_minutes, v_src.max_participants, v_src.price_per_person,
        v_src.payment_info, v_src.requires_approval, v_src.metadata,
        TRUE, COALESCE(v_src.parent_series_id, v_src.id), v_src.payment_hold_minutes
    ) RETURNING id INTO v_new_id;

    RETURN v_new_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.record_event_score(
    p_event_id UUID,
    p_score_a INT,
    p_score_b INT,
    p_summary TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_host UUID;
    v_winner TEXT;
BEGIN
    SELECT host_id INTO v_host FROM public.events WHERE id = p_event_id;
    IF v_host <> auth.uid() THEN RAISE EXCEPTION 'Skoru yalnızca kaptan kaydedebilir.'; END IF;

    UPDATE public.events
    SET score_team_a = p_score_a, score_team_b = p_score_b, score_summary = p_summary
    WHERE id = p_event_id;

    IF p_score_a > p_score_b THEN v_winner := 'A';
    ELSIF p_score_b > p_score_a THEN v_winner := 'B';
    ELSE v_winner := 'DRAW';
    END IF;

    IF v_winner IN ('A', 'B') THEN
        UPDATE public.profiles pr
        SET wins_count = wins_count + 1, elo_rating = elo_rating + 16
        FROM public.event_participants ep
        WHERE ep.event_id = p_event_id AND ep.user_id = pr.id
          AND ep.join_status = 'CONFIRMED' AND ep.team_side = v_winner;

        UPDATE public.profiles pr
        SET elo_rating = GREATEST(800, elo_rating - 12)
        FROM public.event_participants ep
        WHERE ep.event_id = p_event_id AND ep.user_id = pr.id
          AND ep.join_status = 'CONFIRMED' AND ep.team_side IN ('A', 'B') AND ep.team_side <> v_winner;
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.checkin_with_qr(p_event_id UUID, p_token TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_expected TEXT;
BEGIN
    SELECT checkin_qr_token INTO v_expected FROM public.events WHERE id = p_event_id;
    IF v_expected IS NULL OR upper(trim(p_token)) <> upper(v_expected) THEN RETURN FALSE; END IF;

    UPDATE public.event_participants
    SET checked_in_at = NOW(), attended = TRUE
    WHERE event_id = p_event_id AND user_id = auth.uid() AND join_status = 'CONFIRMED';

    RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_event_payment_info(p_event_id UUID)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_host UUID;
    v_info TEXT;
    v_is_confirmed BOOLEAN;
BEGIN
    SELECT host_id, payment_info INTO v_host, v_info FROM public.events WHERE id = p_event_id;
    IF v_info IS NULL THEN RETURN NULL; END IF;
    IF auth.uid() = v_host THEN RETURN v_info; END IF;

    SELECT EXISTS (
        SELECT 1 FROM public.event_participants
        WHERE event_id = p_event_id AND user_id = auth.uid() AND join_status = 'CONFIRMED'
    ) INTO v_is_confirmed;

    IF v_is_confirmed THEN RETURN v_info; END IF;
    RETURN 'Kadroya onaylandıktan sonra IBAN bilgisi görünür.';
END;
$$;

CREATE OR REPLACE FUNCTION public.purge_expired_receipts()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_count INT;
BEGIN
    WITH cleared AS (
        UPDATE public.event_participants ep
        SET receipt_url = NULL
        FROM public.events ev
        WHERE ep.event_id = ev.id AND ep.receipt_url IS NOT NULL
          AND ev.start_time < NOW() - INTERVAL '7 days'
        RETURNING ep.id
    )
    SELECT COUNT(*) INTO v_count FROM cleared;
    RETURN v_count;
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_my_account()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_uid UUID := auth.uid();
BEGIN
    IF v_uid IS NULL THEN RAISE EXCEPTION 'Hesap silmek için oturum açık olmalıdır.'; END IF;

    UPDATE public.events
    SET status = 'CANCELLED'
    WHERE host_id = v_uid AND status IN ('OPEN', 'FULL') AND start_time > NOW();

    DELETE FROM public.profiles WHERE id = v_uid;
    DELETE FROM auth.users WHERE id = v_uid;
END;
$$;

-- ============================================================================
-- 3. GÜVENLİK POLİTİKALARI (ROW LEVEL SECURITY — TEKRAR ÇALIŞTIRILABİLİR)
-- ============================================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.clubs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.club_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_endorsements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.blocked_users ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Profiles are viewable by everyone" ON public.profiles;
CREATE POLICY "Profiles are viewable by everyone" ON public.profiles FOR SELECT USING (TRUE);

DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;
CREATE POLICY "Users can insert own profile" ON public.profiles FOR INSERT WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE USING (auth.uid() = id) WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Events are viewable by everyone" ON public.events;
CREATE POLICY "Events are viewable by everyone" ON public.events FOR SELECT USING (TRUE);

DROP POLICY IF EXISTS "Authenticated users can create events" ON public.events;
CREATE POLICY "Authenticated users can create events" ON public.events FOR INSERT WITH CHECK (auth.uid() = host_id);

DROP POLICY IF EXISTS "Hosts can update their own events" ON public.events;
CREATE POLICY "Hosts can update their own events" ON public.events FOR UPDATE USING (auth.uid() = host_id) WITH CHECK (auth.uid() = host_id);

DROP POLICY IF EXISTS "Hosts can delete their own events" ON public.events;
CREATE POLICY "Hosts can delete their own events" ON public.events FOR DELETE USING (auth.uid() = host_id);

DROP POLICY IF EXISTS "Event participants are viewable by everyone" ON public.event_participants;
CREATE POLICY "Event participants are viewable by everyone" ON public.event_participants FOR SELECT USING (TRUE);

DROP POLICY IF EXISTS "Users can join events or hosts can add guests" ON public.event_participants;
CREATE POLICY "Users can join events or hosts can add guests" ON public.event_participants FOR INSERT WITH CHECK (
    auth.uid() = user_id
    OR EXISTS (SELECT 1 FROM public.events e WHERE e.id = event_id AND e.host_id = auth.uid())
);

DROP POLICY IF EXISTS "Participants can update own record or host can manage squad/payments" ON public.event_participants;
CREATE POLICY "Participants can update own record or host can manage squad/payments" ON public.event_participants FOR UPDATE USING (
    auth.uid() = user_id
    OR EXISTS (SELECT 1 FROM public.events e WHERE e.id = event_id AND e.host_id = auth.uid())
);

DROP POLICY IF EXISTS "Participants can leave or host can remove" ON public.event_participants;
CREATE POLICY "Participants can leave or host can remove" ON public.event_participants FOR DELETE USING (
    auth.uid() = user_id
    OR EXISTS (SELECT 1 FROM public.events e WHERE e.id = event_id AND e.host_id = auth.uid())
);

DROP POLICY IF EXISTS "Registered participants can read event messages" ON public.event_messages;
CREATE POLICY "Registered participants can read event messages" ON public.event_messages FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM public.event_participants ep
        WHERE ep.event_id = event_messages.event_id AND ep.user_id = auth.uid() AND ep.join_status = 'CONFIRMED'
    )
    OR EXISTS (
        SELECT 1 FROM public.events e
        WHERE e.id = event_messages.event_id AND e.host_id = auth.uid()
    )
);

DROP POLICY IF EXISTS "Registered participants can send event messages" ON public.event_messages;
CREATE POLICY "Registered participants can send event messages" ON public.event_messages FOR INSERT WITH CHECK (
    auth.uid() = sender_id
    AND (
        EXISTS (
            SELECT 1 FROM public.event_participants ep
            WHERE ep.event_id = event_messages.event_id AND ep.user_id = auth.uid() AND ep.join_status = 'CONFIRMED'
        )
        OR EXISTS (
            SELECT 1 FROM public.events e
            WHERE e.id = event_messages.event_id AND e.host_id = auth.uid()
        )
    )
);

DROP POLICY IF EXISTS clubs_read_all ON public.clubs;
CREATE POLICY clubs_read_all ON public.clubs FOR SELECT USING (NOT is_private OR owner_id = auth.uid());

DROP POLICY IF EXISTS clubs_insert_owner ON public.clubs;
CREATE POLICY clubs_insert_owner ON public.clubs FOR INSERT WITH CHECK (owner_id = auth.uid());

DROP POLICY IF EXISTS clubs_update_owner ON public.clubs;
CREATE POLICY clubs_update_owner ON public.clubs FOR UPDATE USING (owner_id = auth.uid());

DROP POLICY IF EXISTS club_members_read_all ON public.club_members;
CREATE POLICY club_members_read_all ON public.club_members FOR SELECT USING (TRUE);

DROP POLICY IF EXISTS club_members_self_join ON public.club_members;
CREATE POLICY club_members_self_join ON public.club_members FOR INSERT WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS club_members_self_leave ON public.club_members;
CREATE POLICY club_members_self_leave ON public.club_members FOR DELETE USING (user_id = auth.uid());

DROP POLICY IF EXISTS endorsements_read_all ON public.player_endorsements;
CREATE POLICY endorsements_read_all ON public.player_endorsements FOR SELECT USING (TRUE);

DROP POLICY IF EXISTS endorsements_insert_self ON public.player_endorsements;
CREATE POLICY endorsements_insert_self ON public.player_endorsements FOR INSERT WITH CHECK (from_user_id = auth.uid());

DROP POLICY IF EXISTS event_reports_insert_self ON public.event_reports;
CREATE POLICY event_reports_insert_self ON public.event_reports FOR INSERT TO authenticated WITH CHECK (reporter_id = auth.uid());

DROP POLICY IF EXISTS event_reports_select_self ON public.event_reports;
CREATE POLICY event_reports_select_self ON public.event_reports FOR SELECT TO authenticated USING (reporter_id = auth.uid());

DROP POLICY IF EXISTS blocked_users_select_own ON public.blocked_users;
CREATE POLICY blocked_users_select_own ON public.blocked_users FOR SELECT TO authenticated USING (blocker_id = auth.uid());

DROP POLICY IF EXISTS blocked_users_insert_own ON public.blocked_users;
CREATE POLICY blocked_users_insert_own ON public.blocked_users FOR INSERT TO authenticated WITH CHECK (blocker_id = auth.uid());

DROP POLICY IF EXISTS blocked_users_delete_own ON public.blocked_users;
CREATE POLICY blocked_users_delete_own ON public.blocked_users FOR DELETE TO authenticated USING (blocker_id = auth.uid());

-- ============================================================================
-- 4. STORAGE BUCKETS & KVKK DEKONT GİZLİLİĞİ
-- ============================================================================

INSERT INTO storage.buckets (id, name, public)
VALUES
    ('avatars', 'avatars', TRUE),
    ('receipts', 'receipts', FALSE)
ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;

DROP POLICY IF EXISTS "Public read access for avatars and receipts" ON storage.objects;
DROP POLICY IF EXISTS "Public read access for avatars" ON storage.objects;
CREATE POLICY "Public read access for avatars"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'avatars');

DROP POLICY IF EXISTS "Authenticated users can upload avatars and receipts" ON storage.objects;
CREATE POLICY "Authenticated users can upload avatars and receipts"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (bucket_id IN ('avatars', 'receipts'));

DROP POLICY IF EXISTS "receipts_strict_host_or_owner_select" ON storage.objects;
CREATE POLICY "receipts_strict_host_or_owner_select"
    ON storage.objects FOR SELECT
    TO authenticated
    USING (
        bucket_id = 'receipts'
        AND (
            owner = auth.uid()
            OR EXISTS (
                SELECT 1 FROM public.events ev
                WHERE ev.id::TEXT = split_part(name, '/', 1) AND ev.host_id = auth.uid()
            )
        )
    );

-- ============================================================================
-- 5. SUPABASE REALTIME YAYINI (TEKRAR ÇALIŞTIRILABİLİR)
-- ============================================================================

DO $$
BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.event_messages;
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

DO $$
BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.event_participants;
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

-- ============================================================================
-- 6. ROL YETKİLERİ (ANON & AUTHENTICATED GRANTS — 42501 ÖNLEYİCİ)
-- ============================================================================

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT ON public.profiles, public.events, public.event_participants, public.clubs, public.club_members, public.player_endorsements TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO anon;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO authenticated;

