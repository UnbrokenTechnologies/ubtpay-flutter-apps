-- Optional normalized table if dedicated numeric columns are desired
-- beyond the existing public.activity_logs security audit trail.
-- UBT Pay Android already writes security location events to public.activity_logs
-- (which already exists and permits authenticated users to INSERT their own rows).

CREATE TABLE IF NOT EXISTS public.security_location_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  event_type TEXT NOT NULL DEFAULT 'session_location',
  latitude DOUBLE PRECISION NOT NULL,
  longitude DOUBLE PRECISION NOT NULL,
  accuracy_meters DOUBLE PRECISION,
  provider TEXT,
  locality TEXT,
  device_info TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS security_location_logs_user_idx
  ON public.security_location_logs(user_id, created_at DESC);

GRANT SELECT, INSERT ON public.security_location_logs TO authenticated;
GRANT ALL ON public.security_location_logs TO service_role;

ALTER TABLE public.security_location_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "own security location select" ON public.security_location_logs;
CREATE POLICY "own security location select"
  ON public.security_location_logs FOR SELECT TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "own security location insert" ON public.security_location_logs;
CREATE POLICY "own security location insert"
  ON public.security_location_logs FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = user_id);
