-- Server-only OTP storage table for send-email-otp / verify-email-otp Edge Functions.
-- Do NOT grant SELECT/INSERT/UPDATE to anon or authenticated clients.
CREATE TABLE IF NOT EXISTS public.email_otp_codes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email TEXT NOT NULL,
  code_hash TEXT NOT NULL,
  attempts INTEGER NOT NULL DEFAULT 0,
  expires_at TIMESTAMPTZ NOT NULL,
  used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS email_otp_codes_email_created_idx
  ON public.email_otp_codes (lower(email), created_at DESC);

REVOKE ALL ON public.email_otp_codes FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.email_otp_codes TO service_role;
ALTER TABLE public.email_otp_codes ENABLE ROW LEVEL SECURITY;
