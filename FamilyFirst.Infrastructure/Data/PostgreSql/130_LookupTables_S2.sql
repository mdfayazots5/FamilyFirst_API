-- FamilyFirst · Supabase (PostgreSQL) migration 130 · 2026-12-23
-- FF-080 / FF-081 / FF-083: new lookups RewardCategory, CalendarVisibility, CalendarReminder, AdminFamilyStatus and
--   CampaignSchedule (tables, registry rows, GetMasters branches), so the app stops hardcoding them. Values equal what
--   the API accepts (RewardCatalog.AllowedCategories, CalendarService.AllowedVisibilityScopes,
--   Create/UpdateEventRequestValidator.AllowedReminderMinutes, AdminFamilies status ACTIVE/FLAGGED, campaign offsets in minutes).
-- The function body is the live definition after migration 128 (exported 2026-12-23) plus five branches. Idempotent.
BEGIN;


CREATE TABLE IF NOT EXISTS dbo."tblRewardCategory" (
    "RewardCategoryId" bigint GENERATED ALWAYS AS IDENTITY,
    "Id" uuid NOT NULL DEFAULT gen_random_uuid(),
    "RewardCategoryName" character varying(128) NOT NULL,
    "RewardCategoryCode" character varying(64) NOT NULL,
    "CompanyId" integer NOT NULL DEFAULT 1,
    "SiteId" integer NOT NULL DEFAULT 1,
    "DepartmentId" integer NULL,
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
CREATE UNIQUE INDEX IF NOT EXISTS "PK_tblRewardCategory_RewardCategoryId" ON dbo."tblRewardCategory" ("RewardCategoryId");
INSERT INTO dbo."tblRewardCategory" ("RewardCategoryName", "RewardCategoryCode", "SortOrder", "CreatedBy")
SELECT s.n, s.c, s.o, 'System' FROM (VALUES
    ('Family activity', 'FamilyActivity', 1),
    ('Food treat', 'FoodTreat', 2),
    ('Outing', 'Outing', 3),
    ('Purchase', 'Purchase', 4),
    ('Screen time', 'ScreenTime', 5)
) AS s(n, c, o)
WHERE NOT EXISTS (SELECT 1 FROM dbo."tblRewardCategory" t WHERE t."RewardCategoryCode" = s.c AND t."IsDeleted" = false);
INSERT INTO dbo."tblMasterData" ("MasterDataName", "MasterDataCode", "IsMasterData", "SortOrder", "CreatedBy")
SELECT 'tblRewardCategory', 'RewardCategory', false, 26, 'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo."tblMasterData" m WHERE m."MasterDataCode" = 'RewardCategory' AND m."IsDeleted" = false);

CREATE TABLE IF NOT EXISTS dbo."tblCalendarVisibility" (
    "CalendarVisibilityId" bigint GENERATED ALWAYS AS IDENTITY,
    "Id" uuid NOT NULL DEFAULT gen_random_uuid(),
    "CalendarVisibilityName" character varying(128) NOT NULL,
    "CalendarVisibilityCode" character varying(64) NOT NULL,
    "CompanyId" integer NOT NULL DEFAULT 1,
    "SiteId" integer NOT NULL DEFAULT 1,
    "DepartmentId" integer NULL,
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
CREATE UNIQUE INDEX IF NOT EXISTS "PK_tblCalendarVisibility_CalendarVisibilityId" ON dbo."tblCalendarVisibility" ("CalendarVisibilityId");
INSERT INTO dbo."tblCalendarVisibility" ("CalendarVisibilityName", "CalendarVisibilityCode", "SortOrder", "CreatedBy")
SELECT s.n, s.c, s.o, 'System' FROM (VALUES
    ('Family', 'Family', 1),
    ('Parent', 'Parent', 2),
    ('Child', 'Child', 3),
    ('Elder', 'Elder', 4),
    ('Caregiver', 'Caregiver', 5)
) AS s(n, c, o)
WHERE NOT EXISTS (SELECT 1 FROM dbo."tblCalendarVisibility" t WHERE t."CalendarVisibilityCode" = s.c AND t."IsDeleted" = false);
INSERT INTO dbo."tblMasterData" ("MasterDataName", "MasterDataCode", "IsMasterData", "SortOrder", "CreatedBy")
SELECT 'tblCalendarVisibility', 'CalendarVisibility', false, 27, 'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo."tblMasterData" m WHERE m."MasterDataCode" = 'CalendarVisibility' AND m."IsDeleted" = false);

CREATE TABLE IF NOT EXISTS dbo."tblCalendarReminder" (
    "CalendarReminderId" bigint GENERATED ALWAYS AS IDENTITY,
    "Id" uuid NOT NULL DEFAULT gen_random_uuid(),
    "CalendarReminderName" character varying(128) NOT NULL,
    "CalendarReminderCode" character varying(64) NOT NULL,
    "CompanyId" integer NOT NULL DEFAULT 1,
    "SiteId" integer NOT NULL DEFAULT 1,
    "DepartmentId" integer NULL,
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
CREATE UNIQUE INDEX IF NOT EXISTS "PK_tblCalendarReminder_CalendarReminderId" ON dbo."tblCalendarReminder" ("CalendarReminderId");
INSERT INTO dbo."tblCalendarReminder" ("CalendarReminderName", "CalendarReminderCode", "SortOrder", "CreatedBy")
SELECT s.n, s.c, s.o, 'System' FROM (VALUES
    ('5 min', '5', 1),
    ('10 min', '10', 2),
    ('15 min', '15', 3),
    ('30 min', '30', 4),
    ('1 hour', '60', 5),
    ('2 hours', '120', 6),
    ('8 hours', '480', 7),
    ('1 day', '1440', 8),
    ('3 days', '4320', 9)
) AS s(n, c, o)
WHERE NOT EXISTS (SELECT 1 FROM dbo."tblCalendarReminder" t WHERE t."CalendarReminderCode" = s.c AND t."IsDeleted" = false);
INSERT INTO dbo."tblMasterData" ("MasterDataName", "MasterDataCode", "IsMasterData", "SortOrder", "CreatedBy")
SELECT 'tblCalendarReminder', 'CalendarReminder', false, 28, 'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo."tblMasterData" m WHERE m."MasterDataCode" = 'CalendarReminder' AND m."IsDeleted" = false);

CREATE TABLE IF NOT EXISTS dbo."tblAdminFamilyStatus" (
    "AdminFamilyStatusId" bigint GENERATED ALWAYS AS IDENTITY,
    "Id" uuid NOT NULL DEFAULT gen_random_uuid(),
    "AdminFamilyStatusName" character varying(128) NOT NULL,
    "AdminFamilyStatusCode" character varying(64) NOT NULL,
    "CompanyId" integer NOT NULL DEFAULT 1,
    "SiteId" integer NOT NULL DEFAULT 1,
    "DepartmentId" integer NULL,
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
CREATE UNIQUE INDEX IF NOT EXISTS "PK_tblAdminFamilyStatus_AdminFamilyStatusId" ON dbo."tblAdminFamilyStatus" ("AdminFamilyStatusId");
INSERT INTO dbo."tblAdminFamilyStatus" ("AdminFamilyStatusName", "AdminFamilyStatusCode", "SortOrder", "CreatedBy")
SELECT s.n, s.c, s.o, 'System' FROM (VALUES
    ('Active', 'Active', 1),
    ('Flagged', 'Flagged', 2)
) AS s(n, c, o)
WHERE NOT EXISTS (SELECT 1 FROM dbo."tblAdminFamilyStatus" t WHERE t."AdminFamilyStatusCode" = s.c AND t."IsDeleted" = false);
INSERT INTO dbo."tblMasterData" ("MasterDataName", "MasterDataCode", "IsMasterData", "SortOrder", "CreatedBy")
SELECT 'tblAdminFamilyStatus', 'AdminFamilyStatus', false, 29, 'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo."tblMasterData" m WHERE m."MasterDataCode" = 'AdminFamilyStatus' AND m."IsDeleted" = false);

CREATE TABLE IF NOT EXISTS dbo."tblCampaignSchedule" (
    "CampaignScheduleId" bigint GENERATED ALWAYS AS IDENTITY,
    "Id" uuid NOT NULL DEFAULT gen_random_uuid(),
    "CampaignScheduleName" character varying(128) NOT NULL,
    "CampaignScheduleCode" character varying(64) NOT NULL,
    "CompanyId" integer NOT NULL DEFAULT 1,
    "SiteId" integer NOT NULL DEFAULT 1,
    "DepartmentId" integer NULL,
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
CREATE UNIQUE INDEX IF NOT EXISTS "PK_tblCampaignSchedule_CampaignScheduleId" ON dbo."tblCampaignSchedule" ("CampaignScheduleId");
INSERT INTO dbo."tblCampaignSchedule" ("CampaignScheduleName", "CampaignScheduleCode", "SortOrder", "CreatedBy")
SELECT s.n, s.c, s.o, 'System' FROM (VALUES
    ('Immediately', '0', 1),
    ('In 1 hour', '60', 2),
    ('Tomorrow', '1440', 3)
) AS s(n, c, o)
WHERE NOT EXISTS (SELECT 1 FROM dbo."tblCampaignSchedule" t WHERE t."CampaignScheduleCode" = s.c AND t."IsDeleted" = false);
INSERT INTO dbo."tblMasterData" ("MasterDataName", "MasterDataCode", "IsMasterData", "SortOrder", "CreatedBy")
SELECT 'tblCampaignSchedule', 'CampaignSchedule', false, 30, 'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo."tblMasterData" m WHERE m."MasterDataCode" = 'CampaignSchedule' AND m."IsDeleted" = false);

CREATE OR REPLACE FUNCTION dbo.uspgetmasterdatabycode(p_masterdatacode text DEFAULT NULL::text, p_code text DEFAULT NULL::text, p_searchword text DEFAULT NULL::text, p_ispublished boolean DEFAULT true, p_languageid integer DEFAULT 1, p_familyid bigint DEFAULT 0)
 RETURNS TABLE("Id" uuid, "Name" text, "Code" text, "SortOrder" integer)
 LANGUAGE plpgsql
 STABLE
AS $function$
DECLARE
    p_parsedcode uuid := dbo.parse_uuid(p_code);
BEGIN
    IF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Family' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT f."Id", f."FamilyName" AS "Name", f."JoinCode" AS "Code", 0 AS "SortOrder"
                            FROM dbo."tblFamily" f
                            WHERE f."IsDeleted" = false AND f."IsActive" = true
                              AND (p_searchword IS NULL OR f."FamilyName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY f."FamilyName" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT f."Id", f."FamilyName" AS "Name", f."JoinCode" AS "Code", 0 AS "SortOrder"
                            FROM dbo."tblFamily" f
                            WHERE f."IsDeleted" = false AND f."IsActive" = true AND f."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Role' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT r."Id", r."RoleName" AS "Name", r."RoleCode" AS "Code", r."SortOrder"
                            FROM dbo."tblRole" r
                            WHERE r."IsDeleted" = false AND r."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR r."RoleName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY r."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT r."Id", r."RoleName" AS "Name", r."RoleCode" AS "Code", r."SortOrder"
                            FROM dbo."tblRole" r
                            WHERE r."IsDeleted" = false AND r."IsPublished" = p_ispublished AND r."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Module' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT m."Id", m."ModuleName" AS "Name", m."ModuleCode" AS "Code", m."SortOrder"
                            FROM dbo."tblModule" m
                            WHERE m."IsDeleted" = false AND m."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR m."ModuleName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY m."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT m."Id", m."ModuleName" AS "Name", m."ModuleCode" AS "Code", m."SortOrder"
                            FROM dbo."tblModule" m
                            WHERE m."IsDeleted" = false AND m."IsPublished" = p_ispublished AND m."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Permission' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT p."Id", p."PermissionName" AS "Name", p."PermissionCode" AS "Code", p."SortOrder"
                            FROM dbo."tblPermission" p
                            WHERE p."IsDeleted" = false AND p."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR p."PermissionName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY p."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT p."Id", p."PermissionName" AS "Name", p."PermissionCode" AS "Code", p."SortOrder"
                            FROM dbo."tblPermission" p
                            WHERE p."IsDeleted" = false AND p."IsPublished" = p_ispublished AND p."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Plan' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT pl."Id", pl."PlanName" AS "Name", pl."PlanCode" AS "Code", pl."SortOrder"
                            FROM dbo."tblPlan" pl
                            WHERE pl."IsDeleted" = false AND pl."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR pl."PlanName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY pl."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT pl."Id", pl."PlanName" AS "Name", pl."PlanCode" AS "Code", pl."SortOrder"
                            FROM dbo."tblPlan" pl
                            WHERE pl."IsDeleted" = false AND pl."IsPublished" = p_ispublished AND pl."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'User' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT u."Id", u."FullName" AS "Name", u."PhoneNumber" AS "Code", 0 AS "SortOrder"
                            FROM dbo."tblUser" u
                            WHERE u."IsDeleted" = false AND u."IsActive" = true
                              AND (p_searchword IS NULL
                                   OR u."FullName"    ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
                                   OR u."PhoneNumber" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY u."FullName" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT u."Id", u."FullName" AS "Name", u."PhoneNumber" AS "Code", 0 AS "SortOrder"
                            FROM dbo."tblUser" u
                            WHERE u."IsDeleted" = false AND u."IsActive" = true AND u."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'FamilyMember' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT fm."Id",
                                   coalesce(fm."DisplayName", u."FullName")  AS "Name",
                                   CAST(fm."Role" AS varchar(8))          AS "Code",
                                   0                                    AS "SortOrder"
                            FROM dbo."tblFamilyMember" fm
                            LEFT JOIN dbo."tblUser" u ON u."UserId" = fm."UserId" AND u."IsDeleted" = false
                            WHERE fm."IsDeleted" = false AND fm."IsActive" = true
                              AND (p_familyid = 0 OR fm."FamilyId" = p_familyid)
                              AND (p_searchword IS NULL
                                   OR coalesce(fm."DisplayName", u."FullName") ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY coalesce(fm."DisplayName", u."FullName")
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT
                                   fm."Id",
                                   coalesce(fm."DisplayName", u."FullName")  AS "Name",
                                   CAST(fm."Role" AS varchar(8))          AS "Code",
                                   0                                    AS "SortOrder"
                            FROM dbo."tblFamilyMember" fm
                            LEFT JOIN dbo."tblUser" u ON u."UserId" = fm."UserId" AND u."IsDeleted" = false
                            WHERE fm."IsDeleted" = false AND fm."IsActive" = true
                              AND (p_familyid = 0 OR fm."FamilyId" = p_familyid)
                              AND fm."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'ChildProfile' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cp."Id", u."FullName" AS "Name", coalesce(cp."GradeLevel", '') AS "Code", 0 AS "SortOrder"
                            FROM dbo."tblChildProfile" cp
                            JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
                            WHERE cp."IsDeleted" = false
                              AND (p_familyid = 0 OR cp."FamilyId" = p_familyid)
                              AND (p_searchword IS NULL
                                   OR u."FullName"      ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
                                   OR cp."GradeLevel"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
                                   OR cp."SchoolName"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY u."FullName" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cp."Id", u."FullName" AS "Name", coalesce(cp."GradeLevel", '') AS "Code", 0 AS "SortOrder"
                            FROM dbo."tblChildProfile" cp
                            JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
                            WHERE cp."IsDeleted" = false
                              AND (p_familyid = 0 OR cp."FamilyId" = p_familyid)
                              AND cp."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'TeacherProfile' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT tp."Id", u."FullName" AS "Name", tp."SubjectName" AS "Code", 0 AS "SortOrder"
                            FROM dbo."tblTeacherProfile" tp
                            JOIN dbo."tblUser" u ON u."UserId" = tp."UserId" AND u."IsDeleted" = false
                            WHERE tp."IsDeleted" = false AND tp."IsActive" = true
                              AND (p_familyid = 0 OR tp."FamilyId" = p_familyid)
                              AND (p_searchword IS NULL
                                   OR u."FullName"      ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
                                   OR tp."SubjectName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY u."FullName" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT tp."Id", u."FullName" AS "Name", tp."SubjectName" AS "Code", 0 AS "SortOrder"
                            FROM dbo."tblTeacherProfile" tp
                            JOIN dbo."tblUser" u ON u."UserId" = tp."UserId" AND u."IsDeleted" = false
                            WHERE tp."IsDeleted" = false AND tp."IsActive" = true
                              AND (p_familyid = 0 OR tp."FamilyId" = p_familyid)
                              AND tp."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'CustomAttendanceStatus' THEN
        -- The live SQL Server table is singular. The source routine references the old plural name.
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cas."Id", cas."StatusName" AS "Name", cas."ColorHex" AS "Code", cas."SortOrder"
                            FROM dbo."tblCustomAttendanceStatus" cas
                            WHERE cas."IsDeleted" = false
                              AND (p_familyid = 0 OR cas."FamilyId" = p_familyid)
                              AND (p_searchword IS NULL OR cas."StatusName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY cas."SortOrder" NULLS FIRST, cas."StatusName" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cas."Id", cas."StatusName" AS "Name", cas."ColorHex" AS "Code", cas."SortOrder"
                            FROM dbo."tblCustomAttendanceStatus" cas
                            WHERE cas."IsDeleted" = false
                              AND (p_familyid = 0 OR cas."FamilyId" = p_familyid)
                              AND cas."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Reward' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT r."Id", r."RewardName" AS "Name", CAST(r."CoinCost" AS varchar(16)) AS "Code", r."SortOrder"
                            FROM dbo."tblReward" r
                            WHERE r."IsDeleted" = false AND r."IsPublished" = p_ispublished
                              AND (p_familyid = 0 OR r."FamilyId" = p_familyid OR r."FamilyId" IS NULL)
                              AND (p_searchword IS NULL OR r."RewardName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY r."SortOrder" NULLS FIRST, r."RewardName" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT r."Id", r."RewardName" AS "Name", CAST(r."CoinCost" AS varchar(16)) AS "Code", r."SortOrder"
                            FROM dbo."tblReward" r
                            WHERE r."IsDeleted" = false AND r."IsPublished" = p_ispublished
                              AND (p_familyid = 0 OR r."FamilyId" = p_familyid OR r."FamilyId" IS NULL)
                              AND r."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'TaskType' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT tt."Id", tt."TaskTypeName" AS "Name", tt."TaskTypeCode" AS "Code", tt."SortOrder"
                            FROM dbo."tblTaskType" tt
                            WHERE tt."IsDeleted" = false AND tt."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR tt."TaskTypeName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY tt."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT tt."Id", tt."TaskTypeName" AS "Name", tt."TaskTypeCode" AS "Code", tt."SortOrder"
                            FROM dbo."tblTaskType" tt
                            WHERE tt."IsDeleted" = false AND tt."IsPublished" = p_ispublished AND tt."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'TaskStatus' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT ts."Id", ts."TaskStatusName" AS "Name", ts."TaskStatusCode" AS "Code", ts."SortOrder"
                            FROM dbo."tblTaskStatus" ts
                            WHERE ts."IsDeleted" = false AND ts."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR ts."TaskStatusName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY ts."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT ts."Id", ts."TaskStatusName" AS "Name", ts."TaskStatusCode" AS "Code", ts."SortOrder"
                            FROM dbo."tblTaskStatus" ts
                            WHERE ts."IsDeleted" = false AND ts."IsPublished" = p_ispublished AND ts."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'AttendanceStatus' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT ast."Id", ast."AttendanceStatusName" AS "Name", ast."AttendanceStatusCode" AS "Code", ast."SortOrder"
                            FROM dbo."tblAttendanceStatus" ast
                            WHERE ast."IsDeleted" = false AND ast."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR ast."AttendanceStatusName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY ast."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT ast."Id", ast."AttendanceStatusName" AS "Name", ast."AttendanceStatusCode" AS "Code", ast."SortOrder"
                            FROM dbo."tblAttendanceStatus" ast
                            WHERE ast."IsDeleted" = false AND ast."IsPublished" = p_ispublished AND ast."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'RewardType' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT rt."Id", rt."RewardTypeName" AS "Name", rt."RewardTypeCode" AS "Code", rt."SortOrder"
                            FROM dbo."tblRewardType" rt
                            WHERE rt."IsDeleted" = false AND rt."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR rt."RewardTypeName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY rt."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT rt."Id", rt."RewardTypeName" AS "Name", rt."RewardTypeCode" AS "Code", rt."SortOrder"
                            FROM dbo."tblRewardType" rt
                            WHERE rt."IsDeleted" = false AND rt."IsPublished" = p_ispublished AND rt."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'CoinTransactionType' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT ct."Id", ct."CoinTransactionTypeName" AS "Name", ct."CoinTransactionTypeCode" AS "Code", ct."SortOrder"
                            FROM dbo."tblCoinTransactionType" ct
                            WHERE ct."IsDeleted" = false AND ct."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR ct."CoinTransactionTypeName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY ct."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT ct."Id", ct."CoinTransactionTypeName" AS "Name", ct."CoinTransactionTypeCode" AS "Code", ct."SortOrder"
                            FROM dbo."tblCoinTransactionType" ct
                            WHERE ct."IsDeleted" = false AND ct."IsPublished" = p_ispublished AND ct."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'FeedbackRating' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT fr."Id", fr."FeedbackRatingName" AS "Name", fr."FeedbackRatingCode" AS "Code", fr."SortOrder"
                            FROM dbo."tblFeedbackRating" fr
                            WHERE fr."IsDeleted" = false AND fr."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR fr."FeedbackRatingName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY fr."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT fr."Id", fr."FeedbackRatingName" AS "Name", fr."FeedbackRatingCode" AS "Code", fr."SortOrder"
                            FROM dbo."tblFeedbackRating" fr
                            WHERE fr."IsDeleted" = false AND fr."IsPublished" = p_ispublished AND fr."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'CalendarEventType' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cet."Id", cet."CalendarEventTypeName" AS "Name", cet."CalendarEventTypeCode" AS "Code", cet."SortOrder"
                            FROM dbo."tblCalendarEventType" cet
                            WHERE cet."IsDeleted" = false AND cet."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR cet."CalendarEventTypeName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY cet."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cet."Id", cet."CalendarEventTypeName" AS "Name", cet."CalendarEventTypeCode" AS "Code", cet."SortOrder"
                            FROM dbo."tblCalendarEventType" cet
                            WHERE cet."IsDeleted" = false AND cet."IsPublished" = p_ispublished AND cet."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'NotificationType' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT nt."Id", nt."NotificationTypeName" AS "Name", nt."NotificationTypeCode" AS "Code", nt."SortOrder"
                            FROM dbo."tblNotificationType" nt
                            WHERE nt."IsDeleted" = false AND nt."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR nt."NotificationTypeName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY nt."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT nt."Id", nt."NotificationTypeName" AS "Name", nt."NotificationTypeCode" AS "Code", nt."SortOrder"
                            FROM dbo."tblNotificationType" nt
                            WHERE nt."IsDeleted" = false AND nt."IsPublished" = p_ispublished AND nt."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'OTPType' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT ot."Id", ot."OTPTypeName" AS "Name", ot."OTPTypeCode" AS "Code", ot."SortOrder"
                            FROM dbo."tblOTPType" ot
                            WHERE ot."IsDeleted" = false AND ot."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR ot."OTPTypeName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY ot."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT ot."Id", ot."OTPTypeName" AS "Name", ot."OTPTypeCode" AS "Code", ot."SortOrder"
                            FROM dbo."tblOTPType" ot
                            WHERE ot."IsDeleted" = false AND ot."IsPublished" = p_ispublished AND ot."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'DocumentCategory' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT dc."Id", dc."DocumentCategoryName" AS "Name", dc."DocumentCategoryCode" AS "Code", dc."SortOrder"
                            FROM dbo."tblDocumentCategory" dc
                            WHERE dc."IsDeleted" = false AND dc."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR dc."DocumentCategoryName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY dc."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT dc."Id", dc."DocumentCategoryName" AS "Name", dc."DocumentCategoryCode" AS "Code", dc."SortOrder"
                            FROM dbo."tblDocumentCategory" dc
                            WHERE dc."IsDeleted" = false AND dc."IsPublished" = p_ispublished AND dc."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'HealthRecordType' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT hrt."Id", hrt."HealthRecordTypeName" AS "Name", hrt."HealthRecordTypeCode" AS "Code", hrt."SortOrder"
                            FROM dbo."tblHealthRecordType" hrt
                            WHERE hrt."IsDeleted" = false AND hrt."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR hrt."HealthRecordTypeName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY hrt."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT hrt."Id", hrt."HealthRecordTypeName" AS "Name", hrt."HealthRecordTypeCode" AS "Code", hrt."SortOrder"
                            FROM dbo."tblHealthRecordType" hrt
                            WHERE hrt."IsDeleted" = false AND hrt."IsPublished" = p_ispublished AND hrt."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'SafeZoneType' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT szt."Id", szt."SafeZoneTypeName" AS "Name", szt."SafeZoneTypeCode" AS "Code", szt."SortOrder"
                            FROM dbo."tblSafeZoneType" szt
                            WHERE szt."IsDeleted" = false AND szt."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR szt."SafeZoneTypeName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY szt."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT szt."Id", szt."SafeZoneTypeName" AS "Name", szt."SafeZoneTypeCode" AS "Code", szt."SortOrder"
                            FROM dbo."tblSafeZoneType" szt
                            WHERE szt."IsDeleted" = false AND szt."IsPublished" = p_ispublished AND szt."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'FinanceCategory' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT fc."Id", fc."FinanceCategoryName" AS "Name", fc."FinanceCategoryCode" AS "Code", fc."SortOrder"
                            FROM dbo."tblFinanceCategory" fc
                            WHERE fc."IsDeleted" = false AND fc."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR fc."FinanceCategoryName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY fc."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT fc."Id", fc."FinanceCategoryName" AS "Name", fc."FinanceCategoryCode" AS "Code", fc."SortOrder"
                            FROM dbo."tblFinanceCategory" fc
                            WHERE fc."IsDeleted" = false AND fc."IsPublished" = p_ispublished AND fc."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'PillarTag' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT pt."Id", pt."PillarTagName" AS "Name", pt."PillarTagCode" AS "Code", pt."SortOrder"
                            FROM dbo."tblPillarTag" pt
                            WHERE pt."IsDeleted" = false AND pt."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR pt."PillarTagName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY pt."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT pt."Id", pt."PillarTagName" AS "Name", pt."PillarTagCode" AS "Code", pt."SortOrder"
                            FROM dbo."tblPillarTag" pt
                            WHERE pt."IsDeleted" = false AND pt."IsPublished" = p_ispublished AND pt."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'FamilyLinkType' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT flt."Id", flt."FamilyLinkTypeName" AS "Name", flt."FamilyLinkTypeCode" AS "Code", flt."SortOrder"
                            FROM dbo."tblFamilyLinkType" flt
                            WHERE flt."IsDeleted" = false AND flt."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR flt."FamilyLinkTypeName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY flt."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT flt."Id", flt."FamilyLinkTypeName" AS "Name", flt."FamilyLinkTypeCode" AS "Code", flt."SortOrder"
                            FROM dbo."tblFamilyLinkType" flt
                            WHERE flt."IsDeleted" = false AND flt."IsPublished" = p_ispublished AND flt."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'RewardCategory' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT rc."Id", rc."RewardCategoryName" AS "Name", rc."RewardCategoryCode" AS "Code", rc."SortOrder"
                            FROM dbo."tblRewardCategory" rc
                            WHERE rc."IsDeleted" = false AND rc."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR rc."RewardCategoryName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY rc."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT rc."Id", rc."RewardCategoryName" AS "Name", rc."RewardCategoryCode" AS "Code", rc."SortOrder"
                            FROM dbo."tblRewardCategory" rc
                            WHERE rc."IsDeleted" = false AND rc."IsPublished" = p_ispublished AND rc."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'CalendarVisibility' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cv."Id", cv."CalendarVisibilityName" AS "Name", cv."CalendarVisibilityCode" AS "Code", cv."SortOrder"
                            FROM dbo."tblCalendarVisibility" cv
                            WHERE cv."IsDeleted" = false AND cv."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR cv."CalendarVisibilityName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY cv."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cv."Id", cv."CalendarVisibilityName" AS "Name", cv."CalendarVisibilityCode" AS "Code", cv."SortOrder"
                            FROM dbo."tblCalendarVisibility" cv
                            WHERE cv."IsDeleted" = false AND cv."IsPublished" = p_ispublished AND cv."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'CalendarReminder' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cr."Id", cr."CalendarReminderName" AS "Name", cr."CalendarReminderCode" AS "Code", cr."SortOrder"
                            FROM dbo."tblCalendarReminder" cr
                            WHERE cr."IsDeleted" = false AND cr."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR cr."CalendarReminderName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY cr."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cr."Id", cr."CalendarReminderName" AS "Name", cr."CalendarReminderCode" AS "Code", cr."SortOrder"
                            FROM dbo."tblCalendarReminder" cr
                            WHERE cr."IsDeleted" = false AND cr."IsPublished" = p_ispublished AND cr."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'AdminFamilyStatus' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT afs."Id", afs."AdminFamilyStatusName" AS "Name", afs."AdminFamilyStatusCode" AS "Code", afs."SortOrder"
                            FROM dbo."tblAdminFamilyStatus" afs
                            WHERE afs."IsDeleted" = false AND afs."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR afs."AdminFamilyStatusName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY afs."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT afs."Id", afs."AdminFamilyStatusName" AS "Name", afs."AdminFamilyStatusCode" AS "Code", afs."SortOrder"
                            FROM dbo."tblAdminFamilyStatus" afs
                            WHERE afs."IsDeleted" = false AND afs."IsPublished" = p_ispublished AND afs."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'CampaignSchedule' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cs."Id", cs."CampaignScheduleName" AS "Name", cs."CampaignScheduleCode" AS "Code", cs."SortOrder"
                            FROM dbo."tblCampaignSchedule" cs
                            WHERE cs."IsDeleted" = false AND cs."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR cs."CampaignScheduleName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY cs."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cs."Id", cs."CampaignScheduleName" AS "Name", cs."CampaignScheduleCode" AS "Code", cs."SortOrder"
                            FROM dbo."tblCampaignSchedule" cs
                            WHERE cs."IsDeleted" = false AND cs."IsPublished" = p_ispublished AND cs."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    END IF;
END;
$function$;

COMMIT;
