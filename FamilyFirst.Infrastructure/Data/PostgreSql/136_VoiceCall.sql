-- FamilyFirst · Supabase (PostgreSQL) migration 136 · 2026-12-23
-- FF-175: family voice call log (WebRTC audio, peer to peer). Call log only: who called whom, when, how it ended.
--   No audio is stored. New table only; additive and idempotent.
-- NOT APPLIED TO LIVE YET: needs the founder's approval (FF-164).
BEGIN;

CREATE TABLE IF NOT EXISTS dbo."tblVoiceCall" (
    "VoiceCallId" bigint GENERATED ALWAYS AS IDENTITY,
    "Id" uuid NOT NULL DEFAULT gen_random_uuid(),
    "CompanyId" integer NOT NULL DEFAULT 1,
    "SiteId" integer NOT NULL DEFAULT 1,
    "DepartmentId" integer NULL,
    "FamilyId" bigint NOT NULL,
    "CallerUserId" bigint NOT NULL,
    "CalleeUserId" bigint NOT NULL,
    "Status" character varying(16) NOT NULL,
    "StartedAt" timestamp with time zone NOT NULL,
    "AnsweredAt" timestamp with time zone NULL,
    "EndedAt" timestamp with time zone NULL,
    "EndReason" character varying(32) NULL,
    "Tag" character varying(64) NULL,
    "Comments" character varying(256) NULL,
    "DisplayOnWeb" boolean NOT NULL DEFAULT true,
    "IsPublished" boolean NOT NULL DEFAULT true,
    "DatePublished" timestamp with time zone NULL,
    "PublishedBy" character varying(128) NULL,
    "SortOrder" integer NOT NULL DEFAULT 0,
    "IPAddress" character varying(64) NOT NULL DEFAULT '127.0.0.1',
    "CreatedBy" character varying(128) NOT NULL DEFAULT 'Admin',
    "DateCreated" timestamp with time zone NOT NULL DEFAULT statement_timestamp(),
    "UpdatedBy" character varying(128) NULL,
    "LastUpdated" timestamp with time zone NULL,
    "DeletedBy" character varying(128) NULL,
    "DateDeleted" timestamp with time zone NULL,
    "IsDeleted" boolean NOT NULL DEFAULT false
);
CREATE UNIQUE INDEX IF NOT EXISTS "PK_tblVoiceCall_VoiceCallId" ON dbo."tblVoiceCall" ("VoiceCallId");
CREATE UNIQUE INDEX IF NOT EXISTS "UK_tblVoiceCall_Id" ON dbo."tblVoiceCall" ("Id");
CREATE INDEX IF NOT EXISTS "IDX_tblVoiceCall_FamilyId_StartedAt" ON dbo."tblVoiceCall" ("FamilyId", "StartedAt") WHERE "IsDeleted" = false;
CREATE INDEX IF NOT EXISTS "IDX_tblVoiceCall_CalleeUserId_StartedAt" ON dbo."tblVoiceCall" ("CalleeUserId", "StartedAt") WHERE "IsDeleted" = false;

COMMIT;
