-- ============================================================================
-- Toplan & Oyna MVP - Initial Database Schema
-- Migration: 20261127000001_initial_schema.sql
-- ============================================================================

-- Required PostgreSQL extensions
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "postgis";

-- ============================================================================
-- 3.1. profiles (Kullanıcı Profilleri)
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
    fcm_token TEXT,
    onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_profiles_city_district ON public.profiles (city, district);
CREATE INDEX IF NOT EXISTS idx_profiles_favorite_categories ON public.profiles USING GIN (favorite_categories);

-- ============================================================================
-- 3.2. events (Etkinlikler - Polimorfik Yapı)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    host_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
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
    metadata JSONB NOT NULL DEFAULT '{}'::JSONB,
    status TEXT NOT NULL DEFAULT 'OPEN' CHECK (
        status IN ('OPEN', 'FULL', 'COMPLETED', 'CANCELLED')
    ),
    attendance_completed BOOLEAN NOT NULL DEFAULT FALSE,
    invite_code TEXT UNIQUE NOT NULL DEFAULT upper(substr(encode(gen_random_bytes(4), 'hex'), 1, 6)),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_events_category_status_time
    ON public.events (category, status, start_time);
CREATE INDEX IF NOT EXISTS idx_events_city_district
    ON public.events (city, district);
CREATE INDEX IF NOT EXISTS idx_events_location_gist
    ON public.events USING GIST (location);
CREATE INDEX IF NOT EXISTS idx_events_invite_code
    ON public.events (invite_code);

-- ============================================================================
-- 3.3. event_participants (Katılımcılar & Ödeme Durumu)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.event_participants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
    user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    guest_name TEXT,
    added_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    role_or_position TEXT NOT NULL DEFAULT 'Oyuncu',
    slot_index INT,
    team_side TEXT NOT NULL DEFAULT 'NONE' CHECK (
        team_side IN ('A', 'B', 'NONE')
    ),
    join_status TEXT NOT NULL DEFAULT 'CONFIRMED' CHECK (
        join_status IN ('PENDING', 'CONFIRMED', 'WAITLIST', 'CANCELLED')
    ),
    payment_status TEXT NOT NULL DEFAULT 'UNPAID' CHECK (
        payment_status IN ('UNPAID', 'RECEIPT_UPLOADED', 'VERIFIED')
    ),
    receipt_url TEXT,
    attended BOOLEAN,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_participant_identity CHECK (user_id IS NOT NULL OR guest_name IS NOT NULL)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_event_active_user
    ON public.event_participants (event_id, user_id)
    WHERE user_id IS NOT NULL AND join_status <> 'CANCELLED';

CREATE INDEX IF NOT EXISTS idx_event_participants_event
    ON public.event_participants (event_id, join_status);
CREATE INDEX IF NOT EXISTS idx_event_participants_user
    ON public.event_participants (user_id);

-- ============================================================================
-- 3.4. event_messages (Etkinlik İçi Anlık Sohbet)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.event_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    content TEXT NOT NULL CHECK (char_length(trim(content)) > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_event_messages_event_created
    ON public.event_messages (event_id, created_at ASC);
