-- ============================================================================
-- Toplan & Oyna - Store Compliance, KVKK Privacy & Anti-Fraud Safeguards
-- Migration: 20261127000004_compliance_privacy_safeguards.sql
-- ============================================================================

-- 1. Enforce App Store / Google Play rule on DB level:
--    E-Sports or locationless (online) events must be free (price_per_person = 0)
ALTER TABLE public.events
    DROP CONSTRAINT IF EXISTS chk_online_esports_free,
    ADD CONSTRAINT chk_online_esports_free CHECK (
        (category <> 'esports' AND location IS NOT NULL) OR price_per_person = 0
    );

-- 2. Minimum reliability threshold (75+) to host paid IBAN events (anti-fraud)
CREATE OR REPLACE FUNCTION public.enforce_paid_event_host_trust()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_score INT;
BEGIN
    IF NEW.price_per_person > 0 THEN
        SELECT reliability_score INTO v_score
        FROM public.profiles
        WHERE id = NEW.host_id;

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
    FOR EACH ROW
    EXECUTE FUNCTION public.enforce_paid_event_host_trust();

-- 3. Secure RPC to fetch full payment_info (IBAN) ONLY for host or CONFIRMED participants
CREATE OR REPLACE FUNCTION public.get_event_payment_info(p_event_id UUID)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_host UUID;
    v_info TEXT;
    v_is_confirmed BOOLEAN;
BEGIN
    SELECT host_id, payment_info INTO v_host, v_info
    FROM public.events
    WHERE id = p_event_id;

    IF v_info IS NULL THEN
        RETURN NULL;
    END IF;

    IF auth.uid() = v_host THEN
        RETURN v_info;
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.event_participants
        WHERE event_id = p_event_id
          AND user_id = auth.uid()
          AND join_status = 'CONFIRMED'
    ) INTO v_is_confirmed;

    IF v_is_confirmed THEN
        RETURN v_info;
    END IF;

    -- Masked preview for non-participants
    RETURN 'Kadroya onaylandıktan sonra IBAN bilgisi görünür.';
END;
$$;

-- 4. Tighten Storage RLS on `receipts` bucket:
--    ONLY the uploader (participant) or the event's host can view receipt images!
DROP POLICY IF EXISTS "Receipts readable by authenticated users" ON storage.objects;
DROP POLICY IF EXISTS "receipts_select_authenticated" ON storage.objects;
DROP POLICY IF EXISTS "receipts_strict_host_or_owner_select" ON storage.objects;

CREATE POLICY "receipts_strict_host_or_owner_select"
ON storage.objects
FOR SELECT
TO authenticated
USING (
    bucket_id = 'receipts'
    AND (
        owner = auth.uid()
        OR EXISTS (
            SELECT 1
            FROM public.events ev
            WHERE ev.id::TEXT = split_part(name, '/', 1)
              AND ev.host_id = auth.uid()
        )
    )
);

-- 5. KVKK Data Minimization: purge receipt URLs 7 days after event completion
CREATE OR REPLACE FUNCTION public.purge_expired_receipts()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_count INT;
BEGIN
    WITH cleared AS (
        UPDATE public.event_participants ep
        SET receipt_url = NULL
        FROM public.events ev
        WHERE ep.event_id = ev.id
          AND ep.receipt_url IS NOT NULL
          AND ev.start_time < NOW() - INTERVAL '7 days'
        RETURNING ep.id
    )
    SELECT COUNT(*) INTO v_count FROM cleared;

    RETURN v_count;
END;
$$;

-- 6. Event & Host Fraud / Abuse Reporting Table (App Store UGC requirement)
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

ALTER TABLE public.event_reports ENABLE ROW LEVEL SECURITY;

CREATE POLICY event_reports_insert_self
    ON public.event_reports
    FOR INSERT
    TO authenticated
    WITH CHECK (reporter_id = auth.uid());

CREATE POLICY event_reports_select_self
    ON public.event_reports
    FOR SELECT
    TO authenticated
    USING (reporter_id = auth.uid());
