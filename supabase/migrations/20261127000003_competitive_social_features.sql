-- ============================================================================
-- Toplan & Oyna - Phase 2 Social, Competitive & Operational Modules
-- Migration: 20261127000003_competitive_social_features.sql
-- ============================================================================

-- 1. Profile competitive & sportsmanship fields
ALTER TABLE public.profiles
    ADD COLUMN IF NOT EXISTS elo_rating INT NOT NULL DEFAULT 1200,
    ADD COLUMN IF NOT EXISTS wins_count INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS mvp_count INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS endorsement_counts JSONB NOT NULL DEFAULT '{"punctual":0,"fair_play":0,"communicative":0}'::JSONB;

-- 2. Event operational fields: recurring weekly series, SOS urgent call,
--    post-match score, timed payment hold, QR check-in code, club link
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

-- 3. QR Check-in timestamp on participants
ALTER TABLE public.event_participants
    ADD COLUMN IF NOT EXISTS checked_in_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS payment_due_at TIMESTAMPTZ;

-- 4. Peer Endorsements & MVP Votes (Dakik / Sportmen / İyi İletişim / MVP)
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

-- 5. RPC: Spawn next week's recurring event and pre-fill confirmed regular players
CREATE OR REPLACE FUNCTION public.spawn_next_weekly_event(p_event_id UUID)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_src public.events%ROWTYPE;
    v_new_id UUID;
BEGIN
    SELECT * INTO v_src FROM public.events WHERE id = p_event_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Kaynak etkinlik bulunamadı.';
    END IF;
    IF v_src.host_id <> auth.uid() THEN
        RAISE EXCEPTION 'Sadece organizatör sonraki hafta etkinliğini oluşturabilir.';
    END IF;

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

-- 6. RPC: Record match score & update Elo/win stats for Team A vs Team B
CREATE OR REPLACE FUNCTION public.record_event_score(
    p_event_id UUID,
    p_score_a INT,
    p_score_b INT,
    p_summary TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_host UUID;
    v_winner TEXT;
BEGIN
    SELECT host_id INTO v_host FROM public.events WHERE id = p_event_id;
    IF v_host <> auth.uid() THEN
        RAISE EXCEPTION 'Skoru yalnızca kaptan kaydedebilir.';
    END IF;

    UPDATE public.events
    SET score_team_a = p_score_a,
        score_team_b = p_score_b,
        score_summary = p_summary
    WHERE id = p_event_id;

    IF p_score_a > p_score_b THEN v_winner := 'A';
    ELSIF p_score_b > p_score_a THEN v_winner := 'B';
    ELSE v_winner := 'DRAW';
    END IF;

    IF v_winner IN ('A', 'B') THEN
        UPDATE public.profiles pr
        SET wins_count = wins_count + 1,
            elo_rating = elo_rating + 16
        FROM public.event_participants ep
        WHERE ep.event_id = p_event_id
          AND ep.user_id = pr.id
          AND ep.join_status = 'CONFIRMED'
          AND ep.team_side = v_winner;

        UPDATE public.profiles pr
        SET elo_rating = GREATEST(800, elo_rating - 12)
        FROM public.event_participants ep
        WHERE ep.event_id = p_event_id
          AND ep.user_id = pr.id
          AND ep.join_status = 'CONFIRMED'
          AND ep.team_side IN ('A', 'B')
          AND ep.team_side <> v_winner;
    END IF;
END;
$$;

-- 7. RPC: QR Check-in by participant at the venue
CREATE OR REPLACE FUNCTION public.checkin_with_qr(p_event_id UUID, p_token TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_expected TEXT;
BEGIN
    SELECT checkin_qr_token INTO v_expected FROM public.events WHERE id = p_event_id;
    IF v_expected IS NULL OR upper(trim(p_token)) <> upper(v_expected) THEN
        RETURN FALSE;
    END IF;

    UPDATE public.event_participants
    SET checked_in_at = NOW(),
        attended = TRUE
    WHERE event_id = p_event_id
      AND user_id = auth.uid()
      AND join_status = 'CONFIRMED';

    RETURN FOUND;
END;
$$;

-- RLS policies for clubs & endorsements
ALTER TABLE public.clubs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.club_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_endorsements ENABLE ROW LEVEL SECURITY;

CREATE POLICY clubs_read_all ON public.clubs FOR SELECT USING (NOT is_private OR owner_id = auth.uid());
CREATE POLICY clubs_insert_owner ON public.clubs FOR INSERT WITH CHECK (owner_id = auth.uid());
CREATE POLICY club_members_read_all ON public.club_members FOR SELECT USING (TRUE);
CREATE POLICY club_members_self_join ON public.club_members FOR INSERT WITH CHECK (user_id = auth.uid());
CREATE POLICY endorsements_read_all ON public.player_endorsements FOR SELECT USING (TRUE);
CREATE POLICY endorsements_insert_self ON public.player_endorsements FOR INSERT WITH CHECK (from_user_id = auth.uid());
