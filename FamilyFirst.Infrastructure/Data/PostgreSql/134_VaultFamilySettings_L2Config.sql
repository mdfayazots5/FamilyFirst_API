-- FamilyFirst · Supabase (PostgreSQL) migration 134 · 2026-12-23
-- FF-049 / FF-050 / FF-051 / FF-052: Level 2 admin config stored as JSON on tblVaultFamilySettings
-- (Safe Zone rules, Report automation, Escalation, Document category config). Additive and nullable; null = defaults.
-- Applied to live by claude 2026-12-23 under the founder's "complete the S4 todos in live" instruction.
BEGIN;
ALTER TABLE dbo."tblVaultFamilySettings" ADD COLUMN IF NOT EXISTS "SafeZoneRulesJson" character varying(2000) NULL;
ALTER TABLE dbo."tblVaultFamilySettings" ADD COLUMN IF NOT EXISTS "ReportAutomationJson" character varying(1000) NULL;
ALTER TABLE dbo."tblVaultFamilySettings" ADD COLUMN IF NOT EXISTS "EscalationJson" character varying(1000) NULL;
ALTER TABLE dbo."tblVaultFamilySettings" ADD COLUMN IF NOT EXISTS "DocumentCategoryConfigJson" character varying(4000) NULL;
COMMIT;
