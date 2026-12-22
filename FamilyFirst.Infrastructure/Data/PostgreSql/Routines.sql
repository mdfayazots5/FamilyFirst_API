-- PostgreSQL 17 and 18 equivalents for the 40 routines in FamilyFirstDB.
-- Use SELECT for result-set functions. Routine names are lowercase for Npgsql.
-- Deploy after importing the dbo schema. The startup procedure returns five cursors.
-- Search predicates use ILIKE with a deterministic ICU collation for PostgreSQL 17 compatibility.

CREATE OR REPLACE FUNCTION dbo.parse_uuid(value text)
RETURNS uuid
LANGUAGE sql IMMUTABLE STRICT
AS $parse$
    SELECT CASE
        WHEN value COLLATE "C" ~ '^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}'
            THEN left(value, 36)::uuid
        WHEN value COLLATE "C" ~ '^[{][0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}[}]'
            THEN left(value, 38)::uuid
    END;
$parse$;

CREATE OR REPLACE FUNCTION dbo.uspcheckrolepermission(
    p_roleid bigint DEFAULT 0,
    p_moduleid bigint DEFAULT 0,
    p_permissionid bigint DEFAULT 0
)
RETURNS TABLE ("IsAuthorized" boolean)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::boolean
FROM (
    SELECT
            CASE
                WHEN EXISTS (
                    SELECT 1
                    FROM dbo."tblRolePermission" rp
                    WHERE rp."RoleId"       = p_roleid
                      AND rp."ModuleId"     = p_moduleid
                      AND rp."PermissionId" = p_permissionid
                      AND rp."IsDeleted" = false
                      AND rp."IsPublished" = true
                )
                THEN true
                ELSE false
            END AS IsAuthorized
) AS result(c1);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspdeleteotprequestbyage(
    p_cutoffutc timestamptz DEFAULT NULL,
    p_batchsize integer DEFAULT 0
)
RETURNS TABLE ("DeletedCount" integer)
LANGUAGE sql VOLATILE
AS $routine$
WITH batch AS (
    SELECT r."OtpRequestId"
    FROM dbo."tblOtpRequest" AS r
    WHERE p_cutoffutc IS NOT NULL AND r."DateCreated" < p_cutoffutc
    ORDER BY r."DateCreated", r."OtpRequestId"
    LIMIT greatest(coalesce(p_batchsize, 0), 0)
    FOR UPDATE SKIP LOCKED
), deleted AS (
    DELETE FROM dbo."tblOtpRequest" AS r USING batch
    WHERE r."OtpRequestId" = batch."OtpRequestId"
    RETURNING r."OtpRequestId"
)
SELECT count(*)::integer FROM deleted;
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetattendancerecordbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "SessionGuid" uuid, "SessionName" text, "ScheduledDate" timestamptz, "ChildProfileGuid" uuid, "ChildName" text, "Status" integer, "TeacherComment" text, "CommentTemplateId" bigint, "MarkedAt" timestamptz, "EditedAt" timestamptz, "LastUpdated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::uuid, result.c3::text, result.c4::timestamptz, result.c5::uuid, result.c6::text, result.c7::integer, result.c8::text, result.c9::bigint, result.c10::timestamptz, result.c11::timestamptz, result.c12::timestamptz
FROM (
    SELECT
            ar."Id",
            s."Id"            AS SessionGuid,
            s."SessionName",
            s."ScheduledDate",
            cp."Id"           AS ChildProfileGuid,
            u."FullName"      AS ChildName,
            ar."Status",
            ar."TeacherComment",
            ar."CommentTemplateId",
            ar."MarkedAt",
            ar."EditedAt",
            ar."LastUpdated"
        FROM dbo."tblAttendanceRecord" ar
        JOIN dbo."tblAttendanceSession" s ON s."AttendanceSessionId" = ar."AttendanceSessionId" AND s."IsDeleted" = false
        JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = ar."ChildProfileId" AND cp."IsDeleted" = false
        JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE ar."IsDeleted" = false
          AND (p_familyid = 0 OR ar."FamilyId" = p_familyid)
          AND ar."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetattendancerecordbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "SessionGuid" uuid, "SessionName" text, "ScheduledDate" timestamptz, "ChildProfileGuid" uuid, "ChildName" text, "Status" integer, "TeacherComment" text, "MarkedAt" timestamptz, "EditedAt" timestamptz, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::uuid, result.c3::text, result.c4::timestamptz, result.c5::uuid, result.c6::text, result.c7::integer, result.c8::text, result.c9::timestamptz, result.c10::timestamptz, result.c11::integer
FROM (
    SELECT
            ar."Id",
            s."Id"            AS SessionGuid,
            s."SessionName",
            s."ScheduledDate",
            cp."Id"           AS ChildProfileGuid,
            u."FullName"      AS ChildName,
            ar."Status",
            ar."TeacherComment",
            ar."MarkedAt",
            ar."EditedAt",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblAttendanceRecord" ar
        JOIN dbo."tblAttendanceSession" s ON s."AttendanceSessionId" = ar."AttendanceSessionId" AND s."IsDeleted" = false
        JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = ar."ChildProfileId" AND cp."IsDeleted" = false
        JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE ar."IsDeleted" = false
          AND (p_familyid = 0 OR ar."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR u."FullName"    ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR s."SessionName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR s."ScheduledDate" >= p_fromdate)
          AND (p_todate   IS NULL OR s."ScheduledDate" <= p_todate)
        ORDER BY s."ScheduledDate" DESC NULLS LAST, u."FullName" NULLS FIRST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetattendancesessionbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "SessionName" text, "SubjectName" text, "BatchName" text, "ScheduledDate" timestamptz, "StartTime" timestamptz, "EndTime" timestamptz, "IsSubmitted" boolean, "SubmittedAt" timestamptz, "IsRecurring" boolean, "RecurringDays" text, "TeacherProfileGuid" uuid, "TeacherName" text, "DateCreated" timestamptz, "LastUpdated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::text, result.c5::timestamptz, result.c6::timestamptz, result.c7::timestamptz, result.c8::boolean, result.c9::timestamptz, result.c10::boolean, result.c11::text, result.c12::uuid, result.c13::text, result.c14::timestamptz, result.c15::timestamptz
FROM (
    SELECT
            s."Id",
            s."SessionName",
            s."SubjectName",
            s."BatchName",
            s."ScheduledDate",
            s."StartTime",
            s."EndTime",
            s."IsSubmitted",
            s."SubmittedAt",
            s."IsRecurring",
            s."RecurringDays",
            tp."Id"       AS TeacherProfileGuid,
            u."FullName"  AS TeacherName,
            s."DateCreated",
            s."LastUpdated"
        FROM dbo."tblAttendanceSession" s
        JOIN dbo."tblTeacherProfile" tp ON tp."TeacherProfileId" = s."TeacherProfileId" AND tp."IsDeleted" = false
        JOIN dbo."tblUser" u ON u."UserId" = tp."UserId" AND u."IsDeleted" = false
        WHERE s."IsDeleted" = false
          AND (p_familyid = 0 OR s."FamilyId" = p_familyid)
          AND s."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14, c15);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetattendancesessionbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "SessionName" text, "SubjectName" text, "BatchName" text, "ScheduledDate" timestamptz, "StartTime" timestamptz, "EndTime" timestamptz, "IsSubmitted" boolean, "SubmittedAt" timestamptz, "IsRecurring" boolean, "TeacherProfileGuid" uuid, "TeacherName" text, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::text, result.c5::timestamptz, result.c6::timestamptz, result.c7::timestamptz, result.c8::boolean, result.c9::timestamptz, result.c10::boolean, result.c11::uuid, result.c12::text, result.c13::integer
FROM (
    SELECT
            s."Id",
            s."SessionName",
            s."SubjectName",
            s."BatchName",
            s."ScheduledDate",
            s."StartTime",
            s."EndTime",
            s."IsSubmitted",
            s."SubmittedAt",
            s."IsRecurring",
            tp."Id"           AS TeacherProfileGuid,
            u."FullName"      AS TeacherName,
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblAttendanceSession" s
        JOIN dbo."tblTeacherProfile" tp ON tp."TeacherProfileId" = s."TeacherProfileId" AND tp."IsDeleted" = false
        JOIN dbo."tblUser" u ON u."UserId" = tp."UserId" AND u."IsDeleted" = false
        WHERE s."IsDeleted" = false
          AND s."IsActive" = true
          AND (p_familyid = 0 OR s."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR s."SessionName"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR s."SubjectName"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR u."FullName"     ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR s."ScheduledDate" >= p_fromdate)
          AND (p_todate   IS NULL OR s."ScheduledDate" <= p_todate)
        ORDER BY s."ScheduledDate" DESC NULLS LAST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetcalendareventbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "EventTitle" text, "EventType" integer, "Description" text, "StartDateTime" timestamptz, "EndDateTime" timestamptz, "IsAllDay" boolean, "Location" text, "ColorHex" text, "IsRecurring" boolean, "RecurrenceRule" text, "VisibilityScope" text, "DateCreated" timestamptz, "LastUpdated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::integer, result.c4::text, result.c5::timestamptz, result.c6::timestamptz, result.c7::boolean, result.c8::text, result.c9::text, result.c10::boolean, result.c11::text, result.c12::text, result.c13::timestamptz, result.c14::timestamptz
FROM (
    SELECT
            ce."Id",
            ce."EventTitle",
            ce."EventType",
            ce."Description",
            ce."StartDateTime",
            ce."EndDateTime",
            ce."IsAllDay",
            ce."Location",
            ce."ColorHex",
            ce."IsRecurring",
            ce."RecurrenceRule",
            ce."VisibilityScope",
            ce."DateCreated",
            ce."LastUpdated"
        FROM dbo."tblCalendarEvent" ce
        WHERE ce."IsDeleted" = false
          AND (p_familyid = 0 OR ce."FamilyId" = p_familyid)
          AND ce."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetcalendareventbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "EventTitle" text, "EventType" integer, "StartDateTime" timestamptz, "EndDateTime" timestamptz, "IsAllDay" boolean, "Location" text, "ColorHex" text, "IsRecurring" boolean, "VisibilityScope" text, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::integer, result.c4::timestamptz, result.c5::timestamptz, result.c6::boolean, result.c7::text, result.c8::text, result.c9::boolean, result.c10::text, result.c11::integer
FROM (
    SELECT
            ce."Id",
            ce."EventTitle",
            ce."EventType",
            ce."StartDateTime",
            ce."EndDateTime",
            ce."IsAllDay",
            ce."Location",
            ce."ColorHex",
            ce."IsRecurring",
            ce."VisibilityScope",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblCalendarEvent" ce
        WHERE ce."IsDeleted" = false
          AND ce."IsPublished" = true
          AND (p_familyid = 0 OR ce."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR ce."EventTitle"   ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR ce."Description"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR ce."Location"     ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR ce."StartDateTime" >= p_fromdate)
          AND (p_todate   IS NULL OR ce."StartDateTime" <= p_todate)
        ORDER BY ce."StartDateTime" ASC NULLS FIRST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetchildprofilebyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "UserGuid" uuid, "ChildName" text, "DateOfBirth" timestamptz, "GradeLevel" text, "SchoolName" text, "AvatarCode" text, "CoinBalance" integer, "TotalCoinsEarned" integer, "CurrentStreakDays" integer, "BestStreakDays" integer, "LevelCode" integer, "StudyScore" integer, "DateCreated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::uuid, result.c3::text, result.c4::timestamptz, result.c5::text, result.c6::text, result.c7::text, result.c8::integer, result.c9::integer, result.c10::integer, result.c11::integer, result.c12::integer, result.c13::integer, result.c14::timestamptz
FROM (
    SELECT
            cp."Id",
            u."Id"            AS UserGuid,
            u."FullName"      AS ChildName,
            cp."DateOfBirth",
            cp."GradeLevel",
            cp."SchoolName",
            cp."AvatarCode",
            cp."CoinBalance",
            cp."TotalCoinsEarned",
            cp."CurrentStreakDays",
            cp."BestStreakDays",
            cp."LevelCode",
            cp."StudyScore",
            cp."DateCreated"
        FROM dbo."tblChildProfile" cp
        JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE cp."IsDeleted" = false
          AND (p_familyid = 0 OR cp."FamilyId" = p_familyid)
          AND cp."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetchildprofilebysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "ChildName" text, "GradeLevel" text, "SchoolName" text, "AvatarCode" text, "CoinBalance" integer, "CurrentStreakDays" integer, "LevelCode" integer, "DateCreated" timestamptz, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::text, result.c5::text, result.c6::integer, result.c7::integer, result.c8::integer, result.c9::timestamptz, result.c10::integer
FROM (
    SELECT
            cp."Id",
            u."FullName"          AS ChildName,
            cp."GradeLevel",
            cp."SchoolName",
            cp."AvatarCode",
            cp."CoinBalance",
            cp."CurrentStreakDays",
            cp."LevelCode",
            cp."DateCreated",
            COUNT(1) OVER()     AS TotalCount
        FROM dbo."tblChildProfile" cp
        JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE cp."IsDeleted" = false
          AND (p_familyid = 0 OR cp."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR u."FullName"    ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR cp."SchoolName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
        ORDER BY u."FullName" NULLS FIRST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetcointransactionbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "ChildProfileGuid" uuid, "ChildName" text, "TransactionType" text, "Amount" integer, "BalanceAfter" integer, "ReferenceType" text, "ReferenceId" bigint, "Note" text, "DateCreated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::uuid, result.c3::text, result.c4::text, result.c5::integer, result.c6::integer, result.c7::text, result.c8::bigint, result.c9::text, result.c10::timestamptz
FROM (
    SELECT
            ct."Id",
            cp."Id"           AS ChildProfileGuid,
            u."FullName"      AS ChildName,
            ct."TransactionType",
            ct."Amount",
            ct."BalanceAfter",
            ct."ReferenceType",
            ct."ReferenceId",
            ct."Note",
            ct."DateCreated"
        FROM dbo."tblCoinTransaction" ct
        JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = ct."ChildProfileId" AND cp."IsDeleted" = false
        JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE (p_familyid = 0 OR ct."FamilyId" = p_familyid)
          AND ct."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetcointransactionbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "ChildProfileGuid" uuid, "ChildName" text, "TransactionType" text, "Amount" integer, "BalanceAfter" integer, "ReferenceType" text, "Note" text, "DateCreated" timestamptz, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::uuid, result.c3::text, result.c4::text, result.c5::integer, result.c6::integer, result.c7::text, result.c8::text, result.c9::timestamptz, result.c10::integer
FROM (
    SELECT
            ct."Id",
            cp."Id"           AS ChildProfileGuid,
            u."FullName"      AS ChildName,
            ct."TransactionType",
            ct."Amount",
            ct."BalanceAfter",
            ct."ReferenceType",
            ct."Note",
            ct."DateCreated",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblCoinTransaction" ct
        JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = ct."ChildProfileId" AND cp."IsDeleted" = false
        JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE (p_familyid = 0 OR ct."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR u."FullName"          ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR ct."TransactionType"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR ct."ReferenceType"    ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR ct."DateCreated" >= p_fromdate)
          AND (p_todate   IS NULL OR ct."DateCreated" <= p_todate)
        ORDER BY ct."DateCreated" DESC NULLS LAST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgeterrorcodebyid(
    p_errorcode integer DEFAULT 0,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("ErrorCode" integer, "ReturnCode" integer, "ReturnMessage" text)
LANGUAGE sql STABLE
AS $routine$
WITH matches AS (
    SELECT ec."ErrorCode", ec."ReturnCode", ec."ReturnMessage"::text
    FROM dbo."tblErrorCode" AS ec
    WHERE ec."ErrorCode" = p_errorcode AND ec."LanguageId" = p_languageid
      AND NOT ec."IsDeleted" AND ec."IsPublished"
)
SELECT * FROM matches
UNION ALL
SELECT p_errorcode, p_errorcode, 'A technical error occurred. Code: ' || p_errorcode::text
WHERE NOT EXISTS (SELECT FROM matches);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetfamilybyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "FamilyName" text, "JoinCode" text, "City" text, "IsActive" boolean, "FamilyScore" integer, "CurrentStreakDays" integer, "BestStreakDays" integer, "TimezoneId" text, "FamilyAdminUserId" bigint, "DateCreated" timestamptz, "LastUpdated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::text, result.c5::boolean, result.c6::integer, result.c7::integer, result.c8::integer, result.c9::text, result.c10::bigint, result.c11::timestamptz, result.c12::timestamptz
FROM (
    SELECT
            f."Id",
            f."FamilyName",
            f."JoinCode",
            f."City",
            f."IsActive",
            f."FamilyScore",
            f."CurrentStreakDays",
            f."BestStreakDays",
            f."TimezoneId",
            f."FamilyAdminUserId",
            f."DateCreated",
            f."LastUpdated"
        FROM dbo."tblFamily" f
        WHERE f."IsDeleted" = false
          AND (p_familyid = 0 OR f."FamilyId" = p_familyid)
          AND f."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetfamilybysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "FamilyName" text, "JoinCode" text, "City" text, "IsActive" boolean, "FamilyScore" integer, "CurrentStreakDays" integer, "DateCreated" timestamptz, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::text, result.c5::boolean, result.c6::integer, result.c7::integer, result.c8::timestamptz, result.c9::integer
FROM (
    SELECT
            f."Id",
            f."FamilyName",
            f."JoinCode",
            f."City",
            f."IsActive",
            f."FamilyScore",
            f."CurrentStreakDays",
            f."DateCreated",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblFamily" f
        WHERE f."IsDeleted" = false
          AND (p_familyid = 0 OR f."FamilyId" = p_familyid)
          AND (p_searchword IS NULL OR f."FamilyName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR f."DateCreated" >= p_fromdate)
          AND (p_todate   IS NULL OR f."DateCreated" <= p_todate)
        ORDER BY f."DateCreated" DESC NULLS LAST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetfamilymemberbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "MemberName" text, "UserGuid" uuid, "FullName" text, "PhoneNumber" text, "Email" text, "ProfilePhotoUrl" text, "Role" integer, "LinkType" text, "IsActive" boolean, "JoinedAt" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::uuid, result.c4::text, result.c5::text, result.c6::text, result.c7::text, result.c8::integer, result.c9::text, result.c10::boolean, result.c11::timestamptz
FROM (
    SELECT
            fm."Id",
            coalesce(fm."DisplayName", u."FullName") AS MemberName,
            u."Id"                               AS UserGuid,
            u."FullName",
            u."PhoneNumber",
            u."Email",
            u."ProfilePhotoUrl",
            fm."Role",
            fm."LinkType",
            fm."IsActive",
            fm."JoinedAt"
        FROM dbo."tblFamilyMember" fm
        LEFT JOIN dbo."tblUser" u ON u."UserId" = fm."UserId" AND u."IsDeleted" = false
        WHERE fm."IsDeleted" = false
          AND (p_familyid = 0 OR fm."FamilyId" = p_familyid)
          AND fm."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetfamilymemberbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "MemberName" text, "PhoneNumber" text, "Role" integer, "LinkType" text, "IsActive" boolean, "JoinedAt" timestamptz, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer, result.c5::text, result.c6::boolean, result.c7::timestamptz, result.c8::integer
FROM (
    SELECT
            fm."Id",
            coalesce(fm."DisplayName", u."FullName") AS MemberName,
            u."PhoneNumber",
            fm."Role",
            fm."LinkType",
            fm."IsActive",
            fm."JoinedAt",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblFamilyMember" fm
        LEFT JOIN dbo."tblUser" u ON u."UserId" = fm."UserId" AND u."IsDeleted" = false
        WHERE fm."IsDeleted" = false
          AND (p_familyid = 0 OR fm."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR coalesce(fm."DisplayName", u."FullName") ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR u."PhoneNumber" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR fm."JoinedAt" >= p_fromdate)
          AND (p_todate   IS NULL OR fm."JoinedAt" <= p_todate)
        ORDER BY fm."JoinedAt" DESC NULLS LAST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetfeatureflagbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "FlagKey" text, "FlagValue" text, "Description" text, "IsPublished" boolean, "DateCreated" timestamptz, "LastUpdated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::text, result.c5::boolean, result.c6::timestamptz, result.c7::timestamptz
FROM (
    SELECT
            ff."Id",
            ff."FlagKey",
            ff."FlagValue",
            ff."Description",
            ff."IsPublished",
            ff."DateCreated",
            ff."LastUpdated"
        FROM dbo."tblFeatureFlag" ff
        WHERE ff."IsDeleted" = false
          AND ff."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetfeatureflagbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "FlagKey" text, "FlagValue" text, "Description" text, "IsPublished" boolean, "DateCreated" timestamptz, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::text, result.c5::boolean, result.c6::timestamptz, result.c7::integer
FROM (
    SELECT
            ff."Id",
            ff."FlagKey",
            ff."FlagValue",
            ff."Description",
            ff."IsPublished",
            ff."DateCreated",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblFeatureFlag" ff
        WHERE ff."IsDeleted" = false
          AND (p_searchword IS NULL
               OR ff."FlagKey"     ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR ff."Description" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR ff."DateCreated" >= p_fromdate)
          AND (p_todate   IS NULL OR ff."DateCreated" <= p_todate)
        ORDER BY ff."FlagKey" NULLS FIRST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetmasterdatabycode(
    p_masterdatacode text DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_ispublished boolean DEFAULT true,
    p_languageid integer DEFAULT 1,
    p_familyid bigint DEFAULT 0
)
RETURNS TABLE ("Id" uuid, "Name" text, "Code" text, "SortOrder" integer)
LANGUAGE plpgsql STABLE
AS $routine$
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
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'BloodGroup' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT bg."Id", bg."BloodGroupName" AS "Name", bg."BloodGroupCode" AS "Code", bg."SortOrder"
                            FROM dbo."tblBloodGroup" bg
                            WHERE bg."IsDeleted" = false AND bg."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR bg."BloodGroupName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY bg."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT bg."Id", bg."BloodGroupName" AS "Name", bg."BloodGroupCode" AS "Code", bg."SortOrder"
                            FROM dbo."tblBloodGroup" bg
                            WHERE bg."IsDeleted" = false AND bg."IsPublished" = p_ispublished AND bg."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'AllergyCategory' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT ac."Id", ac."AllergyCategoryName" AS "Name", ac."AllergyCategoryCode" AS "Code", ac."SortOrder"
                            FROM dbo."tblAllergyCategory" ac
                            WHERE ac."IsDeleted" = false AND ac."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR ac."AllergyCategoryName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY ac."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT ac."Id", ac."AllergyCategoryName" AS "Name", ac."AllergyCategoryCode" AS "Code", ac."SortOrder"
                            FROM dbo."tblAllergyCategory" ac
                            WHERE ac."IsDeleted" = false AND ac."IsPublished" = p_ispublished AND ac."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'ChronicCondition' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cc."Id", cc."ChronicConditionName" AS "Name", cc."ChronicConditionCode" AS "Code", cc."SortOrder"
                            FROM dbo."tblChronicCondition" cc
                            WHERE cc."IsDeleted" = false AND cc."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR cc."ChronicConditionName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY cc."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT cc."Id", cc."ChronicConditionName" AS "Name", cc."ChronicConditionCode" AS "Code", cc."SortOrder"
                            FROM dbo."tblChronicCondition" cc
                            WHERE cc."IsDeleted" = false AND cc."IsPublished" = p_ispublished AND cc."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'SafetyAlertType' THEN
        IF p_code IS NULL THEN
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT sat."Id", sat."SafetyAlertTypeName" AS "Name", sat."SafetyAlertTypeCode" AS "Code", sat."SortOrder"
                            FROM dbo."tblSafetyAlertType" sat
                            WHERE sat."IsDeleted" = false AND sat."IsPublished" = p_ispublished
                              AND (p_searchword IS NULL OR sat."SafetyAlertTypeName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
                            ORDER BY sat."SortOrder" NULLS FIRST
            ) AS result(c1, c2, c3, c4);
        ELSE
            RETURN QUERY
            SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer
            FROM (
                SELECT sat."Id", sat."SafetyAlertTypeName" AS "Name", sat."SafetyAlertTypeCode" AS "Code", sat."SortOrder"
                            FROM dbo."tblSafetyAlertType" sat
                            WHERE sat."IsDeleted" = false AND sat."IsPublished" = p_ispublished AND sat."Id" = p_parsedcode
                LIMIT 1
            ) AS result(c1, c2, c3, c4);
        END IF;
    END IF;
END;
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetmasterdatabycodeinternal(
    p_masterdatacode text DEFAULT NULL,
    p_guidvalue text DEFAULT NULL,
    p_languageid integer DEFAULT 1,
    p_familyid bigint DEFAULT 0
)
RETURNS TABLE ("MasterDataId" bigint)
LANGUAGE plpgsql STABLE
AS $routine$
DECLARE
    p_parsedguid uuid := dbo.parse_uuid(p_guidvalue);
BEGIN
    IF p_parsedguid IS NULL THEN RETURN; END IF;
    IF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Family' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT f."FamilyId" AS "MasterDataId"
                    FROM dbo."tblFamily" f
                    WHERE f."IsDeleted" = false AND f."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Role' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT r."RoleId" AS "MasterDataId"
                    FROM dbo."tblRole" r
                    WHERE r."IsDeleted" = false AND r."IsPublished" = true AND r."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Module' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT m."ModuleId" AS "MasterDataId"
                    FROM dbo."tblModule" m
                    WHERE m."IsDeleted" = false AND m."IsPublished" = true AND m."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Permission' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT p."PermissionId" AS "MasterDataId"
                    FROM dbo."tblPermission" p
                    WHERE p."IsDeleted" = false AND p."IsPublished" = true AND p."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Plan' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT pl."PlanId" AS "MasterDataId"
                    FROM dbo."tblPlan" pl
                    WHERE pl."IsDeleted" = false AND pl."IsPublished" = true AND pl."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'User' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT u."UserId" AS "MasterDataId"
                    FROM dbo."tblUser" u
                    WHERE u."IsDeleted" = false AND u."IsActive" = true AND u."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'FamilyMember' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT fm."FamilyMemberId" AS "MasterDataId"
                    FROM dbo."tblFamilyMember" fm
                    WHERE fm."IsDeleted" = false AND fm."IsActive" = true
                      AND fm."Id" = p_parsedguid
                      AND (p_familyid = 0 OR fm."FamilyId" = p_familyid)
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'ChildProfile' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT cp."ChildProfileId" AS "MasterDataId"
                    FROM dbo."tblChildProfile" cp
                    WHERE cp."IsDeleted" = false
                      AND cp."Id" = p_parsedguid
                      AND (p_familyid = 0 OR cp."FamilyId" = p_familyid)
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'TeacherProfile' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT tp."TeacherProfileId" AS "MasterDataId"
                    FROM dbo."tblTeacherProfile" tp
                    WHERE tp."IsDeleted" = false AND tp."IsActive" = true
                      AND tp."Id" = p_parsedguid
                      AND (p_familyid = 0 OR tp."FamilyId" = p_familyid)
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'CustomAttendanceStatus' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT cas."CustomAttendanceStatusId" AS "MasterDataId"
                    FROM dbo."tblCustomAttendanceStatus" cas
                    WHERE cas."IsDeleted" = false
                      AND cas."Id" = p_parsedguid
                      AND (p_familyid = 0 OR cas."FamilyId" = p_familyid)
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'Reward' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT r."RewardId" AS "MasterDataId"
                    FROM dbo."tblReward" r
                    WHERE r."IsDeleted" = false AND r."IsPublished" = true
                      AND r."Id" = p_parsedguid
                      AND (p_familyid = 0 OR r."FamilyId" = p_familyid OR r."FamilyId" IS NULL)
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'TaskType' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT tt."TaskTypeId" AS "MasterDataId"
                    FROM dbo."tblTaskType" tt
                    WHERE tt."IsDeleted" = false AND tt."IsPublished" = true AND tt."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'TaskStatus' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT ts."TaskStatusId" AS "MasterDataId"
                    FROM dbo."tblTaskStatus" ts
                    WHERE ts."IsDeleted" = false AND ts."IsPublished" = true AND ts."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'AttendanceStatus' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT ast."AttendanceStatusId" AS "MasterDataId"
                    FROM dbo."tblAttendanceStatus" ast
                    WHERE ast."IsDeleted" = false AND ast."IsPublished" = true AND ast."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'RewardType' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT rt."RewardTypeId" AS "MasterDataId"
                    FROM dbo."tblRewardType" rt
                    WHERE rt."IsDeleted" = false AND rt."IsPublished" = true AND rt."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'CoinTransactionType' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT ct."CoinTransactionTypeId" AS "MasterDataId"
                    FROM dbo."tblCoinTransactionType" ct
                    WHERE ct."IsDeleted" = false AND ct."IsPublished" = true AND ct."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'FeedbackRating' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT fr."FeedbackRatingId" AS "MasterDataId"
                    FROM dbo."tblFeedbackRating" fr
                    WHERE fr."IsDeleted" = false AND fr."IsPublished" = true AND fr."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'CalendarEventType' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT cet."CalendarEventTypeId" AS "MasterDataId"
                    FROM dbo."tblCalendarEventType" cet
                    WHERE cet."IsDeleted" = false AND cet."IsPublished" = true AND cet."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'NotificationType' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT nt."NotificationTypeId" AS "MasterDataId"
                    FROM dbo."tblNotificationType" nt
                    WHERE nt."IsDeleted" = false AND nt."IsPublished" = true AND nt."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'OTPType' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT ot."OTPTypeId" AS "MasterDataId"
                    FROM dbo."tblOTPType" ot
                    WHERE ot."IsDeleted" = false AND ot."IsPublished" = true AND ot."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'DocumentCategory' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT dc."DocumentCategoryId" AS "MasterDataId"
                    FROM dbo."tblDocumentCategory" dc
                    WHERE dc."IsDeleted" = false AND dc."IsPublished" = true AND dc."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'HealthRecordType' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT hrt."HealthRecordTypeId" AS "MasterDataId"
                    FROM dbo."tblHealthRecordType" hrt
                    WHERE hrt."IsDeleted" = false AND hrt."IsPublished" = true AND hrt."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'SafeZoneType' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT szt."SafeZoneTypeId" AS "MasterDataId"
                    FROM dbo."tblSafeZoneType" szt
                    WHERE szt."IsDeleted" = false AND szt."IsPublished" = true AND szt."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    ELSIF rtrim(p_masterdatacode) COLLATE dbo.case_insensitive = 'FinanceCategory' THEN
        RETURN QUERY
        SELECT result.c1::bigint
        FROM (
            SELECT fc."FinanceCategoryId" AS "MasterDataId"
                    FROM dbo."tblFinanceCategory" fc
                    WHERE fc."IsDeleted" = false AND fc."IsPublished" = true AND fc."Id" = p_parsedguid
            LIMIT 1
        ) AS result(c1);
    END IF;
END;
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetnotificationbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "Title" text, "Body" text, "Priority" integer, "Channel" integer, "ReferenceType" text, "ReferenceId" bigint, "DeepLinkPath" text, "IsRead" boolean, "ReadAt" timestamptz, "IsSent" boolean, "SentAt" timestamptz, "FcmMessageId" text, "DateCreated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer, result.c5::integer, result.c6::text, result.c7::bigint, result.c8::text, result.c9::boolean, result.c10::timestamptz, result.c11::boolean, result.c12::timestamptz, result.c13::text, result.c14::timestamptz
FROM (
    SELECT
            n."Id",
            n."Title",
            n."Body",
            n."Priority",
            n."Channel",
            n."ReferenceType",
            n."ReferenceId",
            n."DeepLinkPath",
            n."IsRead",
            n."ReadAt",
            n."IsSent",
            n."SentAt",
            n."FcmMessageId",
            n."DateCreated"
        FROM dbo."tblNotification" n
        WHERE n."IsDeleted" = false
          AND (p_familyid = 0 OR n."FamilyId" = p_familyid)
          AND n."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetnotificationbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "Title" text, "Body" text, "Priority" integer, "Channel" integer, "ReferenceType" text, "IsRead" boolean, "ReadAt" timestamptz, "IsSent" boolean, "SentAt" timestamptz, "DateCreated" timestamptz, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer, result.c5::integer, result.c6::text, result.c7::boolean, result.c8::timestamptz, result.c9::boolean, result.c10::timestamptz, result.c11::timestamptz, result.c12::integer
FROM (
    SELECT
            n."Id",
            n."Title",
            n."Body",
            n."Priority",
            n."Channel",
            n."ReferenceType",
            n."IsRead",
            n."ReadAt",
            n."IsSent",
            n."SentAt",
            n."DateCreated",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblNotification" n
        WHERE n."IsDeleted" = false
          AND (p_familyid = 0 OR n."FamilyId" = p_familyid)
          AND (p_userid   = 0 OR n."RecipientUserId" = p_userid)
          AND (p_searchword IS NULL
               OR n."Title" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR n."Body"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR n."DateCreated" >= p_fromdate)
          AND (p_todate   IS NULL OR n."DateCreated" <= p_todate)
        ORDER BY n."DateCreated" DESC NULLS LAST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetrewardbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "RewardName" text, "IconCode" text, "CoinCost" integer, "IsEnabled" boolean, "SortOrder" integer, "DateCreated" timestamptz, "LastUpdated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer, result.c5::boolean, result.c6::integer, result.c7::timestamptz, result.c8::timestamptz
FROM (
    SELECT
            r."Id",
            r."RewardName",
            r."IconCode",
            r."CoinCost",
            r."IsEnabled",
            r."SortOrder",
            r."DateCreated",
            r."LastUpdated"
        FROM dbo."tblReward" r
        WHERE r."IsDeleted" = false
          AND (p_familyid = 0 OR r."FamilyId" = p_familyid OR r."FamilyId" IS NULL)
          AND r."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetrewardbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "RewardName" text, "IconCode" text, "CoinCost" integer, "IsEnabled" boolean, "DateCreated" timestamptz, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer, result.c5::boolean, result.c6::timestamptz, result.c7::integer
FROM (
    SELECT
            r."Id",
            r."RewardName",
            r."IconCode",
            r."CoinCost",
            r."IsEnabled",
            r."DateCreated",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblReward" r
        WHERE r."IsDeleted" = false
          AND r."IsPublished" = true
          AND (p_familyid = 0 OR r."FamilyId" = p_familyid OR r."FamilyId" IS NULL)
          AND (p_searchword IS NULL OR r."RewardName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR r."DateCreated" >= p_fromdate)
          AND (p_todate   IS NULL OR r."DateCreated" <= p_todate)
        ORDER BY r."SortOrder" NULLS FIRST, r."RewardName" NULLS FIRST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetrewardredemptionbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "RewardGuid" uuid, "RewardName" text, "ChildProfileGuid" uuid, "ChildName" text, "CoinsSpent" integer, "Status" integer, "RequestedAt" timestamptz, "ReviewedAt" timestamptz, "ParentNote" text)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::uuid, result.c3::text, result.c4::uuid, result.c5::text, result.c6::integer, result.c7::integer, result.c8::timestamptz, result.c9::timestamptz, result.c10::text
FROM (
    SELECT
            rr."Id",
            r."Id"            AS RewardGuid,
            r."RewardName",
            cp."Id"           AS ChildProfileGuid,
            u."FullName"      AS ChildName,
            rr."CoinsSpent",
            rr."Status",
            rr."RequestedAt",
            rr."ReviewedAt",
            rr."ParentNote"
        FROM dbo."tblRewardRedemption" rr
        JOIN dbo."tblReward" r ON r."RewardId" = rr."RewardId" AND r."IsDeleted" = false
        JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = rr."ChildProfileId" AND cp."IsDeleted" = false
        JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE rr."IsDeleted" = false
          AND (p_familyid = 0 OR rr."FamilyId" = p_familyid)
          AND rr."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetrewardredemptionbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "RewardGuid" uuid, "RewardName" text, "ChildProfileGuid" uuid, "ChildName" text, "CoinsSpent" integer, "Status" integer, "RequestedAt" timestamptz, "ReviewedAt" timestamptz, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::uuid, result.c3::text, result.c4::uuid, result.c5::text, result.c6::integer, result.c7::integer, result.c8::timestamptz, result.c9::timestamptz, result.c10::integer
FROM (
    SELECT
            rr."Id",
            r."Id"            AS RewardGuid,
            r."RewardName",
            cp."Id"           AS ChildProfileGuid,
            u."FullName"      AS ChildName,
            rr."CoinsSpent",
            rr."Status",
            rr."RequestedAt",
            rr."ReviewedAt",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblRewardRedemption" rr
        JOIN dbo."tblReward" r ON r."RewardId" = rr."RewardId" AND r."IsDeleted" = false
        JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = rr."ChildProfileId" AND cp."IsDeleted" = false
        JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE rr."IsDeleted" = false
          AND (p_familyid = 0 OR rr."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR r."RewardName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR u."FullName"   ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR rr."RequestedAt" >= p_fromdate)
          AND (p_todate   IS NULL OR rr."RequestedAt" <= p_todate)
        ORDER BY rr."RequestedAt" DESC NULLS LAST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10);
$routine$;

-- Call in a transaction and fetch the five cursors in this order.
CREATE OR REPLACE PROCEDURE dbo.uspgetstartupcachedata(
    INOUT error_codes refcursor DEFAULT 'error_codes',
    INOUT role_permissions refcursor DEFAULT 'role_permissions',
    INOUT api_methods refcursor DEFAULT 'api_methods',
    INOUT regular_expressions refcursor DEFAULT 'regular_expressions',
    INOUT master_data_codes refcursor DEFAULT 'master_data_codes'
)
LANGUAGE plpgsql
AS $routine$
BEGIN
    OPEN error_codes FOR
        SELECT "ErrorCode", "LanguageId", "ReturnCode", "ReturnMessage"
        FROM dbo."tblErrorCode"
        WHERE "IsDeleted" = false AND "IsPublished" = true;
    OPEN role_permissions FOR
        SELECT "RoleId", "ModuleId", "PermissionId"
        FROM dbo."tblRolePermission"
        WHERE "IsDeleted" = false AND "IsPublished" = true;
    OPEN api_methods FOR
        SELECT "APIMethodId", "MethodName"
        FROM dbo."tblAPIMethod"
        WHERE "IsDeleted" = false AND "IsPublished" = true;
    OPEN regular_expressions FOR
        SELECT expression."APIMethodId", expression."FieldName", expression."RegexPattern"
        FROM dbo."tblRegularExpression" AS expression
        INNER JOIN dbo."tblAPIMethod" AS method ON method."APIMethodId" = expression."APIMethodId"
        WHERE expression."IsDeleted" = false AND expression."IsPublished" = true
        AND method."IsDeleted" = false AND method."IsPublished" = true
        ORDER BY expression."RegularExpressionId" NULLS FIRST;
    OPEN master_data_codes FOR
        SELECT "MasterDataCode"
        FROM dbo."tblMasterData"
        WHERE "IsDeleted" = false AND "IsPublished" = true
        ORDER BY "SortOrder" NULLS FIRST, "MasterDataCode" NULLS FIRST;
END;
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetstaticapitemplatebymodulecode(
    p_modulecode text DEFAULT NULL,
    p_methodname text DEFAULT NULL
)
RETURNS TABLE ("StoredProcedureName" text, "StaticAPIMode" text, "ArrayListitem" text, "TemplateGuid" uuid)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::text, result.c2::text, result.c3::text, result.c4::uuid
FROM (
    SELECT
            sat."StoredProcedureName",
            sat."StaticAPIMode",
            sat."APIRequestParametersExplain" AS ArrayListitem,
            sat."Id"          AS TemplateGuid
        FROM dbo."tblStaticAPITemplate" sat
        LEFT JOIN dbo."tblModule" m
            ON m."ModuleId"   = sat."ModuleId"
           AND m."IsDeleted" = false
        WHERE sat."IsDeleted" = false
          AND sat."IsPublished" = true
          AND sat."StaticAPIMethodName" = p_methodname
          AND (
                (m."ModuleCode" = p_modulecode AND p_modulecode IS NOT NULL)
                OR
                (sat."ModuleId" IS NULL AND p_modulecode IS NULL)
              )
    LIMIT 1
) AS result(c1, c2, c3, c4);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgettaskcompletionbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "TaskItemGuid" uuid, "TaskName" text, "ChildProfileGuid" uuid, "ChildName" text, "ScheduledDate" timestamptz, "Status" integer, "PhotoUrl" text, "SubmittedAt" timestamptz, "ReviewedAt" timestamptz, "ReviewNote" text, "CoinsAwarded" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::uuid, result.c3::text, result.c4::uuid, result.c5::text, result.c6::timestamptz, result.c7::integer, result.c8::text, result.c9::timestamptz, result.c10::timestamptz, result.c11::text, result.c12::integer
FROM (
    SELECT
            tc."Id",
            ti."Id"           AS TaskItemGuid,
            ti."TaskName",
            cp."Id"           AS ChildProfileGuid,
            u."FullName"      AS ChildName,
            tc."ScheduledDate",
            tc."Status",
            tc."PhotoUrl",
            tc."SubmittedAt",
            tc."ReviewedAt",
            tc."ReviewNote",
            tc."CoinsAwarded"
        FROM dbo."tblTaskCompletion" tc
        JOIN dbo."tblTaskItem" ti ON ti."TaskItemId" = tc."TaskItemId" AND ti."IsDeleted" = false
        JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = tc."ChildProfileId" AND cp."IsDeleted" = false
        JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE tc."IsDeleted" = false
          AND (p_familyid = 0 OR tc."FamilyId" = p_familyid)
          AND tc."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgettaskcompletionbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "TaskItemGuid" uuid, "TaskName" text, "ChildProfileGuid" uuid, "ChildName" text, "ScheduledDate" timestamptz, "Status" integer, "PhotoUrl" text, "SubmittedAt" timestamptz, "ReviewedAt" timestamptz, "CoinsAwarded" integer, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::uuid, result.c3::text, result.c4::uuid, result.c5::text, result.c6::timestamptz, result.c7::integer, result.c8::text, result.c9::timestamptz, result.c10::timestamptz, result.c11::integer, result.c12::integer
FROM (
    SELECT
            tc."Id",
            ti."Id"           AS TaskItemGuid,
            ti."TaskName",
            cp."Id"           AS ChildProfileGuid,
            u."FullName"      AS ChildName,
            tc."ScheduledDate",
            tc."Status",
            tc."PhotoUrl",
            tc."SubmittedAt",
            tc."ReviewedAt",
            tc."CoinsAwarded",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblTaskCompletion" tc
        JOIN dbo."tblTaskItem" ti ON ti."TaskItemId" = tc."TaskItemId" AND ti."IsDeleted" = false
        JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = tc."ChildProfileId" AND cp."IsDeleted" = false
        JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE tc."IsDeleted" = false
          AND (p_familyid = 0 OR tc."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR ti."TaskName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR u."FullName"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR tc."ScheduledDate" >= p_fromdate)
          AND (p_todate   IS NULL OR tc."ScheduledDate" <= p_todate)
        ORDER BY tc."ScheduledDate" DESC NULLS LAST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgettaskitembyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "TaskName" text, "Instructions" text, "IconCode" text, "TimeBlock" integer, "DurationMinutes" integer, "CoinValue" integer, "IsPhotoRequired" boolean, "PillarTag" text, "IsRecurring" boolean, "RecurringDays" text, "ActiveFromDate" timestamptz, "ChildProfileGuid" uuid, "ChildName" text, "DateCreated" timestamptz, "LastUpdated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::text, result.c5::integer, result.c6::integer, result.c7::integer, result.c8::boolean, result.c9::text, result.c10::boolean, result.c11::text, result.c12::timestamptz, result.c13::uuid, result.c14::text, result.c15::timestamptz, result.c16::timestamptz
FROM (
    SELECT
            ti."Id",
            ti."TaskName",
            ti."Instructions",
            ti."IconCode",
            ti."TimeBlock",
            ti."DurationMinutes",
            ti."CoinValue",
            ti."IsPhotoRequired",
            ti."PillarTag",
            ti."IsRecurring",
            ti."RecurringDays",
            ti."ActiveFromDate",
            cp."Id"           AS ChildProfileGuid,
            u."FullName"      AS ChildName,
            ti."DateCreated",
            ti."LastUpdated"
        FROM dbo."tblTaskItem" ti
        LEFT JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = ti."ChildProfileId" AND cp."IsDeleted" = false
        LEFT JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE ti."IsDeleted" = false
          AND (p_familyid = 0 OR ti."FamilyId" = p_familyid)
          AND ti."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14, c15, c16);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgettaskitembysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "TaskName" text, "IconCode" text, "TimeBlock" integer, "DurationMinutes" integer, "CoinValue" integer, "IsPhotoRequired" boolean, "PillarTag" text, "IsRecurring" boolean, "ActiveFromDate" timestamptz, "ChildProfileGuid" uuid, "ChildName" text, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::integer, result.c5::integer, result.c6::integer, result.c7::boolean, result.c8::text, result.c9::boolean, result.c10::timestamptz, result.c11::uuid, result.c12::text, result.c13::integer
FROM (
    SELECT
            ti."Id",
            ti."TaskName",
            ti."IconCode",
            ti."TimeBlock",
            ti."DurationMinutes",
            ti."CoinValue",
            ti."IsPhotoRequired",
            ti."PillarTag",
            ti."IsRecurring",
            ti."ActiveFromDate",
            cp."Id"           AS ChildProfileGuid,
            u."FullName"      AS ChildName,
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblTaskItem" ti
        LEFT JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = ti."ChildProfileId" AND cp."IsDeleted" = false
        LEFT JOIN dbo."tblUser" u ON u."UserId" = cp."UserId" AND u."IsDeleted" = false
        WHERE ti."IsDeleted" = false
          AND ti."IsPublished" = true
          AND (p_familyid = 0 OR ti."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR ti."TaskName"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR ti."PillarTag" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR u."FullName"   ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR ti."ActiveFromDate" >= p_fromdate)
          AND (p_todate   IS NULL OR ti."ActiveFromDate" <= p_todate)
        ORDER BY ti."DateCreated" DESC NULLS LAST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetteacherfeedbackbyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "FeedbackType" integer, "Severity" integer, "Subject" text, "Message" text, "WeeklySummaryJson" text, "IsAcknowledged" boolean, "AcknowledgedAt" timestamptz, "ParentResponseText" text, "DateCreated" timestamptz, "LastUpdated" timestamptz, "ChildProfileGuid" uuid, "ChildName" text, "TeacherProfileGuid" uuid, "TeacherName" text)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::integer, result.c3::integer, result.c4::text, result.c5::text, result.c6::text, result.c7::boolean, result.c8::timestamptz, result.c9::text, result.c10::timestamptz, result.c11::timestamptz, result.c12::uuid, result.c13::text, result.c14::uuid, result.c15::text
FROM (
    SELECT
            fb."Id",
            fb."FeedbackType",
            fb."Severity",
            fb."Subject",
            fb."Message",
            fb."WeeklySummaryJson",
            fb."IsAcknowledged",
            fb."AcknowledgedAt",
            fb."ParentResponseText",
            fb."DateCreated",
            fb."LastUpdated",
            cp."Id"       AS ChildProfileGuid,
            uc."FullName" AS ChildName,
            tp."Id"       AS TeacherProfileGuid,
            ut."FullName" AS TeacherName
        FROM dbo."tblTeacherFeedback" fb
        JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = fb."ChildProfileId" AND cp."IsDeleted" = false
        JOIN dbo."tblUser" uc ON uc."UserId" = cp."UserId" AND uc."IsDeleted" = false
        JOIN dbo."tblTeacherProfile" tp ON tp."TeacherProfileId" = fb."TeacherProfileId" AND tp."IsDeleted" = false
        JOIN dbo."tblUser" ut ON ut."UserId" = tp."UserId" AND ut."IsDeleted" = false
        WHERE fb."IsDeleted" = false
          AND (p_familyid = 0 OR fb."FamilyId" = p_familyid)
          AND fb."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14, c15);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetteacherfeedbackbysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "FeedbackType" integer, "Severity" integer, "Subject" text, "IsAcknowledged" boolean, "DateCreated" timestamptz, "ChildProfileGuid" uuid, "ChildName" text, "TeacherProfileGuid" uuid, "TeacherName" text, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::integer, result.c3::integer, result.c4::text, result.c5::boolean, result.c6::timestamptz, result.c7::uuid, result.c8::text, result.c9::uuid, result.c10::text, result.c11::integer
FROM (
    SELECT
            fb."Id",
            fb."FeedbackType",
            fb."Severity",
            fb."Subject",
            fb."IsAcknowledged",
            fb."DateCreated",
            cp."Id"           AS ChildProfileGuid,
            uc."FullName"     AS ChildName,
            tp."Id"           AS TeacherProfileGuid,
            ut."FullName"     AS TeacherName,
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblTeacherFeedback" fb
        JOIN dbo."tblChildProfile" cp ON cp."ChildProfileId" = fb."ChildProfileId" AND cp."IsDeleted" = false
        JOIN dbo."tblUser" uc ON uc."UserId" = cp."UserId" AND uc."IsDeleted" = false
        JOIN dbo."tblTeacherProfile" tp ON tp."TeacherProfileId" = fb."TeacherProfileId" AND tp."IsDeleted" = false
        JOIN dbo."tblUser" ut ON ut."UserId" = tp."UserId" AND ut."IsDeleted" = false
        WHERE fb."IsDeleted" = false
          AND (p_familyid = 0 OR fb."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR fb."Subject"   ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR uc."FullName"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR ut."FullName"  ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
          AND (p_fromdate IS NULL OR fb."DateCreated" >= p_fromdate)
          AND (p_todate   IS NULL OR fb."DateCreated" <= p_todate)
        ORDER BY fb."DateCreated" DESC NULLS LAST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetteacherprofilebyid(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "UserGuid" uuid, "TeacherName" text, "PhoneNumber" text, "ProfilePhotoUrl" text, "SubjectName" text, "TeacherType" text, "IsActive" boolean, "DateCreated" timestamptz)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::uuid, result.c3::text, result.c4::text, result.c5::text, result.c6::text, result.c7::text, result.c8::boolean, result.c9::timestamptz
FROM (
    SELECT
            tp."Id",
            u."Id"            AS UserGuid,
            u."FullName"      AS TeacherName,
            u."PhoneNumber",
            u."ProfilePhotoUrl",
            tp."SubjectName",
            tp."TeacherType",
            tp."IsActive",
            tp."DateCreated"
        FROM dbo."tblTeacherProfile" tp
        JOIN dbo."tblUser" u ON u."UserId" = tp."UserId" AND u."IsDeleted" = false
        WHERE tp."IsDeleted" = false
          AND (p_familyid = 0 OR tp."FamilyId" = p_familyid)
          AND tp."Id" = dbo.parse_uuid(p_id)
    LIMIT 1
) AS result(c1, c2, c3, c4, c5, c6, c7, c8, c9);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspgetteacherprofilebysearch(
    p_familyid bigint DEFAULT 0,
    p_userid bigint DEFAULT 0,
    p_roleid integer DEFAULT 0,
    p_id text DEFAULT NULL,
    p_searchword text DEFAULT NULL,
    p_fromdate timestamptz DEFAULT NULL,
    p_todate timestamptz DEFAULT NULL,
    p_pagenumber integer DEFAULT 1,
    p_pagesize integer DEFAULT 10,
    p_languageid integer DEFAULT 1
)
RETURNS TABLE ("Id" uuid, "TeacherName" text, "SubjectName" text, "TeacherType" text, "IsActive" boolean, "DateCreated" timestamptz, "TotalCount" integer)
LANGUAGE sql STABLE
AS $routine$
SELECT result.c1::uuid, result.c2::text, result.c3::text, result.c4::text, result.c5::boolean, result.c6::timestamptz, result.c7::integer
FROM (
    SELECT
            tp."Id",
            u."FullName"      AS TeacherName,
            tp."SubjectName",
            tp."TeacherType",
            tp."IsActive",
            tp."DateCreated",
            COUNT(1) OVER() AS TotalCount
        FROM dbo."tblTeacherProfile" tp
        JOIN dbo."tblUser" u ON u."UserId" = tp."UserId" AND u."IsDeleted" = false
        WHERE tp."IsDeleted" = false
          AND tp."IsActive" = true
          AND (p_familyid = 0 OR tp."FamilyId" = p_familyid)
          AND (p_searchword IS NULL
               OR u."FullName"     ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE ''
               OR tp."SubjectName" ILIKE ('%' || p_searchword || '%') COLLATE pg_catalog."und-x-icu" ESCAPE '')
        ORDER BY u."FullName" NULLS FIRST
        LIMIT p_pagesize OFFSET (p_pagenumber - 1) * p_pagesize
) AS result(c1, c2, c3, c4, c5, c6, c7);
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspinsertapilog(
    p_apimethodid bigint DEFAULT 0,
    p_methodname text DEFAULT NULL,
    p_requestjson text DEFAULT NULL,
    p_responsejson text DEFAULT NULL,
    p_token text DEFAULT NULL,
    p_createdbyuserid bigint DEFAULT 0,
    p_ipaddress text DEFAULT NULL,
    p_createdby text DEFAULT NULL
)
RETURNS TABLE ("Id" uuid)
LANGUAGE sql VOLATILE
AS $routine$
INSERT INTO dbo."tblAPILog" (
    "APIMethodId", "MethodName", "RequestJSON", "ResponseJSON", "Token",
    "CreatedByUserId", "IPAddress", "CreatedBy", "DateCreated", "CompanyId", "SiteId"
)
VALUES (
    NULLIF(p_apimethodid, 0), p_methodname, p_requestjson, p_responsejson, p_token,
    NULLIF(p_createdbyuserid, 0), coalesce(p_ipaddress, '127.0.0.1'),
    coalesce(p_createdby, 'System'), statement_timestamp(), 1, 1
)
RETURNING "Id";
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspinsertotprequest(
    p_phonenumberhash bytea,
    p_tokenhash bytea,
    p_otphash bytea,
    p_windowminutes integer,
    p_requestlimit integer,
    p_lifetimeminutes integer
)
RETURNS TABLE ("Id" uuid)
LANGUAGE plpgsql VOLATILE
AS $routine$
DECLARE
    utc_now timestamptz;
BEGIN
    IF octet_length(p_phonenumberhash) IS DISTINCT FROM 32
       OR octet_length(p_tokenhash) IS DISTINCT FROM 32
       OR octet_length(p_otphash) IS DISTINCT FROM 32 THEN
        RAISE EXCEPTION 'OTP digests must contain exactly 32 bytes';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('OtpRequest:' || encode(p_phonenumberhash, 'hex'), 0));
    utc_now := clock_timestamp();

    IF (
        SELECT count(*) FROM dbo."tblOtpRequest" AS r
        WHERE r."PhoneNumberHash" = p_phonenumberhash
          AND r."DateCreated" >= utc_now - make_interval(mins => p_windowminutes)
          AND NOT r."IsDeleted"
    ) >= p_requestlimit THEN
        RETURN;
    END IF;

    RETURN QUERY
    INSERT INTO dbo."tblOtpRequest" AS r (
        "PhoneNumberHash", "TokenHash", "OtpHash", "ExpiresAt", "DateCreated", "IsDeleted"
    )
    VALUES (p_phonenumberhash, p_tokenhash, p_otphash,
            utc_now + make_interval(mins => p_lifetimeminutes), utc_now, false)
    RETURNING r."Id";
END;
$routine$;

CREATE OR REPLACE FUNCTION dbo.uspupdateotprequestbytokenhash(
    p_phonenumberhash bytea,
    p_tokenhash bytea,
    p_otphash bytea,
    p_attemptlimit integer
)
RETURNS TABLE ("Id" uuid)
LANGUAGE sql VOLATILE
AS $routine$
WITH updated AS (
    UPDATE dbo."tblOtpRequest" AS r
    SET "AttemptCount" = r."AttemptCount" + CASE WHEN r."OtpHash" = p_otphash THEN 0 ELSE 1 END,
        "IsConsumed" = (r."OtpHash" = p_otphash),
        "LastUpdated" = statement_timestamp(),
        "UpdatedBy" = 'System'
    WHERE r."TokenHash" = p_tokenhash AND r."PhoneNumberHash" = p_phonenumberhash
      AND r."ExpiresAt" > statement_timestamp() AND NOT r."IsConsumed"
      AND r."AttemptCount" < p_attemptlimit AND NOT r."IsDeleted"
    RETURNING r."Id", r."IsConsumed"
)
SELECT u."Id" FROM updated AS u WHERE u."IsConsumed";
$routine$;
