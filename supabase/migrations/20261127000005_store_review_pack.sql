-- ============================================================================
-- Toplan & Oyna - App Store & Google Play Review Requirements Pack
-- Migration: 20261127000005_store_review_pack.sql
--   1. KVKK & Terms acceptance timestamp on profiles
--   2. UGC User Blocking table (`blocked_users`) + RLS (Apple Guideline 1.2)
--   3. Self-service Account & Data Deletion RPC (`delete_my_account`, Apple 5.1.1(v))
-- ============================================================================

ALTER TABLE public.profiles
    ADD COLUMN IF NOT EXISTS terms_accepted_at TIMESTAMPTZ DEFAULT NOW();

-- 1. User Blocking Table (UGC Safety)
CREATE TABLE IF NOT EXISTS public.blocked_users (
    blocker_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    blocked_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (blocker_id, blocked_id),
    CONSTRAINT chk_cannot_block_self CHECK (blocker_id <> blocked_id)
);

ALTER TABLE public.blocked_users ENABLE ROW LEVEL SECURITY;

CREATE POLICY blocked_users_select_own
    ON public.blocked_users
    FOR SELECT
    TO authenticated
    USING (blocker_id = auth.uid());

CREATE POLICY blocked_users_insert_own
    ON public.blocked_users
    FOR INSERT
    TO authenticated
    WITH CHECK (blocker_id = auth.uid());

CREATE POLICY blocked_users_delete_own
    ON public.blocked_users
    FOR DELETE
    TO authenticated
    USING (blocker_id = auth.uid());

-- 2. Self-Service Account & Personal Data Deletion RPC (Apple 5.1.1(v) & Play Data Safety)
CREATE OR REPLACE FUNCTION public.delete_my_account()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Hesap silmek için oturum açık olmalıdır.';
    END IF;

    -- Cancel upcoming events hosted by user so participants see clear status
    UPDATE public.events
    SET status = 'CANCELLED'
    WHERE host_id = v_uid
      AND status IN ('OPEN', 'FULL')
      AND start_time > NOW();

    -- Delete profile (cascades to participations, messages, reports, blocks)
    DELETE FROM public.profiles WHERE id = v_uid;

    -- Delete auth user record
    DELETE FROM auth.users WHERE id = v_uid;
END;
$$;
