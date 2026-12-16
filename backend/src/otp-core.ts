import { createHmac, randomInt, timingSafeEqual } from "node:crypto";

export const OTP_EXPIRY_MINUTES = 10;
export const OTP_RESEND_COOLDOWN_SECONDS = 60;
export const OTP_MAX_ATTEMPTS = 5;
export const OTP_MAX_PER_HOUR = 5;

export function generateSixDigitOtp(): string {
  return String(randomInt(100000, 1000000));
}

export function hashOtp(email: string, otp: string, secret: string): string {
  return createHmac("sha256", secret)
    .update(`${email.trim().toLowerCase()}:${otp.trim()}`)
    .digest("hex");
}

export function verifyOtpHash(email: string, otp: string, expectedHash: string, secret: string): boolean {
  if (!/^\d{6}$/.test(otp.trim())) return false;
  const candidate = Buffer.from(hashOtp(email, otp, secret));
  const expected = Buffer.from(expectedHash);
  return candidate.length === expected.length && timingSafeEqual(candidate, expected);
}

export interface OtpRecord {
  id: string;
  email: string;
  code_hash: string;
  attempts: number;
  expires_at: string;
  used_at: string | null;
  created_at: string;
}

export function canSendOtp(recentRecords: OtpRecord[], nowMs = Date.now()): { ok: true } | { ok: false; reason: string } {
  const hourAgo = nowMs - 3600_000;
  const inLastHour = recentRecords.filter((r) => Date.parse(r.created_at) >= hourAgo);
  if (inLastHour.length >= OTP_MAX_PER_HOUR) {
    return { ok: false, reason: "Too many OTP requests. Please wait an hour before trying again." };
  }
  const latest = recentRecords[0];
  if (latest) {
    const elapsedSec = (nowMs - Date.parse(latest.created_at)) / 1000;
    if (elapsedSec < OTP_RESEND_COOLDOWN_SECONDS) {
      return {
        ok: false,
        reason: `Please wait ${Math.ceil(OTP_RESEND_COOLDOWN_SECONDS - elapsedSec)}s before requesting another code.`,
      };
    }
  }
  return { ok: true };
}

export function evaluateOtpAttempt(
  record: OtpRecord | null,
  email: string,
  otp: string,
  secret: string,
  nowMs = Date.now(),
): { ok: true } | { ok: false; incrementAttempt: boolean; message: string } {
  if (!record || record.used_at) {
    return { ok: false, incrementAttempt: false, message: "No active OTP found. Request a new code." };
  }
  if (Date.parse(record.expires_at) < nowMs) {
    return { ok: false, incrementAttempt: false, message: "OTP has expired. Request a new code." };
  }
  if (record.attempts >= OTP_MAX_ATTEMPTS) {
    return { ok: false, incrementAttempt: false, message: "Maximum OTP attempts exceeded. Request a new code." };
  }
  if (!verifyOtpHash(email, otp, record.code_hash, secret)) {
    return { ok: false, incrementAttempt: true, message: "Invalid OTP code." };
  }
  return { ok: true };
}
