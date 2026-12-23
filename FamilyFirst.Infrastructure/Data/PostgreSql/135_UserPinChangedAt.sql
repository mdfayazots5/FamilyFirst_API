-- FamilyFirst · Supabase (PostgreSQL) migration 135 · 2026-12-23
-- FF-174: one sign-in for every user (mobile number + 6-digit PIN, no OTP, no password).
--   1. tblUser."PinChangedAt": when the user last changed their own PIN (null = never, or reset by an admin).
--      Drives the "own PIN change at most once per 24 hours" rule.
--   2. The PIN regex rules (SetPin, VerifyPin = sign-in PIN) move from 4 to 6 digits.
--      The vault emergency PIN (UpdateVaultSettings / EmergencyPin) is a separate 4-digit code and is NOT changed.
-- NOT APPLIED TO LIVE YET: needs the founder's approval (FF-164). Additive and idempotent.
BEGIN;

ALTER TABLE dbo."tblUser" ADD COLUMN IF NOT EXISTS "PinChangedAt" timestamp with time zone NULL;

UPDATE dbo."tblRegularExpression" AS expression
SET "RegexPattern" = '\A\d{6}\z'
FROM dbo."tblAPIMethod" AS method
WHERE method."APIMethodId" = expression."APIMethodId"
  AND method."MethodName" IN ('SetPin', 'VerifyPin')
  AND expression."FieldName" = 'Pin'
  AND expression."IsDeleted" = false
  AND expression."RegexPattern" <> '\A\d{6}\z';

UPDATE dbo."tblAPIMethod"
SET "APIURL" = '/api/auth/login'
WHERE "MethodName" = 'VerifyPin' AND "IsDeleted" = false;

COMMIT;
