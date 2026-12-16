import test from "node:test";
import assert from "node:assert/strict";
import {
  canSendOtp,
  evaluateOtpAttempt,
  generateSixDigitOtp,
  hashOtp,
  OTP_MAX_ATTEMPTS,
  type OtpRecord,
} from "../dist/otp-core.js";

const SECRET = "unit_test_otp_hmac_secret";

test("OTP generation is 6 digits and hash verification is case-insensitive on email", () => {
  const code = generateSixDigitOtp();
  assert.match(code, /^\d{6}$/);
  const hash = hashOtp("User@Example.com", code, SECRET);

  const record: OtpRecord = {
    id: "1",
    email: "user@example.com",
    code_hash: hash,
    attempts: 0,
    expires_at: new Date(Date.now() + 5 * 60_000).toISOString(),
    used_at: null,
    created_at: new Date().toISOString(),
  };

  const pass = evaluateOtpAttempt(record, "user@example.com", code, SECRET);
  assert.equal(pass.ok, true);
});

test("OTP enforces expiry, one-time use, and attempt limit", () => {
  const hash = hashOtp("a@b.com", "123456", SECRET);
  const now = 1_700_000_000_000;

  const expired: OtpRecord = {
    id: "1",
    email: "a@b.com",
    code_hash: hash,
    attempts: 0,
    expires_at: new Date(now - 1000).toISOString(),
    used_at: null,
    created_at: new Date(now - 600_000).toISOString(),
  };
  assert.equal(evaluateOtpAttempt(expired, "a@b.com", "123456", SECRET, now).ok, false);

  const used: OtpRecord = {
    ...expired,
    expires_at: new Date(now + 60_000).toISOString(),
    used_at: new Date(now - 5000).toISOString(),
  };
  assert.equal(evaluateOtpAttempt(used, "a@b.com", "123456", SECRET, now).ok, false);

  const exhausted: OtpRecord = {
    ...expired,
    expires_at: new Date(now + 60_000).toISOString(),
    attempts: OTP_MAX_ATTEMPTS,
  };
  assert.equal(evaluateOtpAttempt(exhausted, "a@b.com", "123456", SECRET, now).ok, false);

  const wrong = evaluateOtpAttempt(
    { ...expired, expires_at: new Date(now + 60_000).toISOString() },
    "a@b.com",
    "000000",
    SECRET,
    now,
  );
  assert.equal(wrong.ok, false);
  if (!wrong.ok) assert.equal(wrong.incrementAttempt, true);
});

test("OTP resend enforces 60s cooldown and hourly cap", () => {
  const now = 1_700_000_000_000;
  const recent: OtpRecord[] = [
    {
      id: "1",
      email: "a@b.com",
      code_hash: "h",
      attempts: 0,
      expires_at: new Date(now + 600_000).toISOString(),
      used_at: null,
      created_at: new Date(now - 20_000).toISOString(),
    },
  ];
  const cooldown = canSendOtp(recent, now);
  assert.equal(cooldown.ok, false);

  const fiveRecent: OtpRecord[] = Array.from({ length: 5 }, (_, i) => ({
    id: String(i),
    email: "a@b.com",
    code_hash: "h",
    attempts: 0,
    expires_at: new Date(now + 600_000).toISOString(),
    used_at: null,
    created_at: new Date(now - (i + 2) * 120_000).toISOString(),
  }));
  const hourly = canSendOtp(fiveRecent, now);
  assert.equal(hourly.ok, false);
});
