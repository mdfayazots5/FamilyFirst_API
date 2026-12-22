SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-------------------------------------------------------------------------------------------------------------
-- Created By       : Claude Project AI Engineer
-- Date Created     : 01 Jun 2026
-- Description      : Returns master data values for a given MasterDataCode.
--                    UI sends MasterDataCode → SP routes to the dedicated table → returns rows.
--                    Returns GUID (Id) and display name only — NEVER the INT PK.
--
-- Every MasterDataCode routes to its own dedicated table (reference pattern).
-- No inline/fallback values. If the code is unrecognised → empty result.
-- BAL interprets empty result as error 23 (Invalid_MasterData).
--
-- For each code, two branches:
--   @Code IS NULL     → return all active rows / apply @SearchWord filter
--   @Code IS NOT NULL → return single row by GUID (current value display)
--
-- FamilyId-scoped codes (FamilyMember, ChildProfile, TeacherProfile,
--   CustomAttendanceStatus, Reward) filter by @FamilyId when non-zero.
--
-- NO hardcoded error messages or return codes — see Section 6B of New SQL Format.txt.
--
-- Usage : EXEC dbo.uspGetMasterDataByCode @MasterDataCode = 'TaskType'
--         EXEC dbo.uspGetMasterDataByCode @MasterDataCode = 'ChildProfile', @FamilyId = 42
--         EXEC dbo.uspGetMasterDataByCode @MasterDataCode = 'AttendanceStatus', @Code = 'A1B2...'
--         EXEC dbo.uspGetMasterDataByCode @MasterDataCode = 'Role', @SearchWord = 'Admin'
-------------------------------------------------------------------------------------------------------------
-- Version   Author                     Date           Remarks
-------------------------------------------------------------------------------------------------------------
-- 1.0       Claude Project AI Engineer 01 Jun 2026    Creation — all FamilyFirst core tables
-- 1.1       Claude Project AI Engineer 01 Jun 2026    All codes route to dedicated tables
-- 1.2       Claude Project AI Engineer 01 Jun 2026    Removed inline fallback — dedicated tables only
-- 1.3       Claude Project AI Engineer 21 Nov 2026    Added Vault/Medical/Safety/Finance/Reports codes DocumentCategory, HealthRecordType,
--                                                    SafeZoneType, FinanceCategory (script 114). core branches unchanged.
--                    Script 129 (23 Dec 2026, FF-075/FF-078): + PillarTag, FamilyLinkType.
--                    Script 131 (23 Dec 2026, FF-080/FF-081/FF-083): + RewardCategory, CalendarVisibility, CalendarReminder,
--                    AdminFamilyStatus, CampaignSchedule.
--                    Script 133 (23 Dec 2026, FF-086/FF-087): + BloodGroup, AllergyCategory, ChronicCondition, SafetyAlertType.
-------------------------------------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.uspGetMasterDataByCode
(
    @MasterDataCode     NVARCHAR(64)    = NULL,
    @Code               NVARCHAR(64)    = NULL,
    @SearchWord         NVARCHAR(256)   = NULL,
    @IsPublished        BIT             = 1,
    @LanguageId         INT             = 1,
    @FamilyId           BIGINT          = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ParsedCode UNIQUEIDENTIFIER = TRY_CAST(@Code AS UNIQUEIDENTIFIER);

    -- Code constants — each maps to a dedicated table
    DECLARE @FamilyCode                 NVARCHAR(64) = N'Family';
    DECLARE @RoleCode                   NVARCHAR(64) = N'Role';
    DECLARE @ModuleCode                 NVARCHAR(64) = N'Module';
    DECLARE @PermissionCode             NVARCHAR(64) = N'Permission';
    DECLARE @PlanCode                   NVARCHAR(64) = N'Plan';
    DECLARE @UserCode                   NVARCHAR(64) = N'User';
    DECLARE @FamilyMemberCode           NVARCHAR(64) = N'FamilyMember';
    DECLARE @ChildProfileCode           NVARCHAR(64) = N'ChildProfile';
    DECLARE @TeacherProfileCode         NVARCHAR(64) = N'TeacherProfile';
    DECLARE @CustomAttendanceStatusCode NVARCHAR(64) = N'CustomAttendanceStatus';
    DECLARE @RewardCode                 NVARCHAR(64) = N'Reward';
    DECLARE @TaskTypeCode               NVARCHAR(64) = N'TaskType';
    DECLARE @TaskStatusCode             NVARCHAR(64) = N'TaskStatus';
    DECLARE @AttendanceStatusCode       NVARCHAR(64) = N'AttendanceStatus';
    DECLARE @RewardTypeCode             NVARCHAR(64) = N'RewardType';
    DECLARE @CoinTransactionTypeCode    NVARCHAR(64) = N'CoinTransactionType';
    DECLARE @FeedbackRatingCode         NVARCHAR(64) = N'FeedbackRating';
    DECLARE @CalendarEventTypeCode      NVARCHAR(64) = N'CalendarEventType';
    DECLARE @NotificationTypeCode       NVARCHAR(64) = N'NotificationType';
    DECLARE @OTPTypeCode                NVARCHAR(64) = N'OTPType';
    DECLARE @DocumentCategoryCode       NVARCHAR(64) = N'DocumentCategory';
    DECLARE @HealthRecordTypeCode       NVARCHAR(64) = N'HealthRecordType';
    DECLARE @SafeZoneTypeCode           NVARCHAR(64) = N'SafeZoneType';
    DECLARE @FinanceCategoryCode        NVARCHAR(64) = N'FinanceCategory';
    DECLARE @PillarTagCode              NVARCHAR(64) = N'PillarTag';
    DECLARE @FamilyLinkTypeCode         NVARCHAR(64) = N'FamilyLinkType';
    DECLARE @RewardCategoryCode         NVARCHAR(64) = N'RewardCategory';
    DECLARE @CalendarVisibilityCode     NVARCHAR(64) = N'CalendarVisibility';
    DECLARE @CalendarReminderCode       NVARCHAR(64) = N'CalendarReminder';
    DECLARE @AdminFamilyStatusCode      NVARCHAR(64) = N'AdminFamilyStatus';
    DECLARE @CampaignScheduleCode       NVARCHAR(64) = N'CampaignSchedule';
    DECLARE @BloodGroupCode             NVARCHAR(64) = N'BloodGroup';
    DECLARE @AllergyCategoryCode        NVARCHAR(64) = N'AllergyCategory';
    DECLARE @ChronicConditionCode       NVARCHAR(64) = N'ChronicCondition';
    DECLARE @SafetyAlertTypeCode        NVARCHAR(64) = N'SafetyAlertType';

    -- ── Family → tblFamily ───────────────────────────────────────────────
    IF @MasterDataCode = @FamilyCode
    BEGIN
        IF @Code IS NULL
            SELECT f.Id, f.FamilyName AS [Name], f.JoinCode AS [Code], 0 AS SortOrder
            FROM dbo.tblFamily f WITH (NOLOCK)
            WHERE f.IsDeleted = 0 AND f.IsActive = 1
              AND (@SearchWord IS NULL OR f.FamilyName LIKE N'%' + @SearchWord + N'%')
            ORDER BY f.FamilyName;
        ELSE
            SELECT TOP 1 f.Id, f.FamilyName AS [Name], f.JoinCode AS [Code], 0 AS SortOrder
            FROM dbo.tblFamily f WITH (NOLOCK)
            WHERE f.IsDeleted = 0 AND f.IsActive = 1 AND f.Id = @ParsedCode;
    END

    -- ── Role → tblRole ────────────────────────────────────────────────────
    IF @MasterDataCode = @RoleCode
    BEGIN
        IF @Code IS NULL
            SELECT r.Id, r.RoleName AS [Name], r.RoleCode AS [Code], r.SortOrder
            FROM dbo.tblRole r WITH (NOLOCK)
            WHERE r.IsDeleted = 0 AND r.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR r.RoleName LIKE N'%' + @SearchWord + N'%')
            ORDER BY r.SortOrder;
        ELSE
            SELECT TOP 1 r.Id, r.RoleName AS [Name], r.RoleCode AS [Code], r.SortOrder
            FROM dbo.tblRole r WITH (NOLOCK)
            WHERE r.IsDeleted = 0 AND r.IsPublished = @IsPublished AND r.Id = @ParsedCode;
    END

    -- ── Module → tblModule ────────────────────────────────────────────────
    ELSE IF @MasterDataCode = @ModuleCode
    BEGIN
        IF @Code IS NULL
            SELECT m.Id, m.ModuleName AS [Name], m.ModuleCode AS [Code], m.SortOrder
            FROM dbo.tblModule m WITH (NOLOCK)
            WHERE m.IsDeleted = 0 AND m.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR m.ModuleName LIKE N'%' + @SearchWord + N'%')
            ORDER BY m.SortOrder;
        ELSE
            SELECT TOP 1 m.Id, m.ModuleName AS [Name], m.ModuleCode AS [Code], m.SortOrder
            FROM dbo.tblModule m WITH (NOLOCK)
            WHERE m.IsDeleted = 0 AND m.IsPublished = @IsPublished AND m.Id = @ParsedCode;
    END

    -- ── Permission → tblPermission ────────────────────────────────────────
    ELSE IF @MasterDataCode = @PermissionCode
    BEGIN
        IF @Code IS NULL
            SELECT p.Id, p.PermissionName AS [Name], p.PermissionCode AS [Code], p.SortOrder
            FROM dbo.tblPermission p WITH (NOLOCK)
            WHERE p.IsDeleted = 0 AND p.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR p.PermissionName LIKE N'%' + @SearchWord + N'%')
            ORDER BY p.SortOrder;
        ELSE
            SELECT TOP 1 p.Id, p.PermissionName AS [Name], p.PermissionCode AS [Code], p.SortOrder
            FROM dbo.tblPermission p WITH (NOLOCK)
            WHERE p.IsDeleted = 0 AND p.IsPublished = @IsPublished AND p.Id = @ParsedCode;
    END

    -- ── Plan → tblPlan ────────────────────────────────────────────────────
    ELSE IF @MasterDataCode = @PlanCode
    BEGIN
        IF @Code IS NULL
            SELECT pl.Id, pl.PlanName AS [Name], pl.PlanCode AS [Code], pl.SortOrder
            FROM dbo.tblPlan pl WITH (NOLOCK)
            WHERE pl.IsDeleted = 0 AND pl.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR pl.PlanName LIKE N'%' + @SearchWord + N'%')
            ORDER BY pl.SortOrder;
        ELSE
            SELECT TOP 1 pl.Id, pl.PlanName AS [Name], pl.PlanCode AS [Code], pl.SortOrder
            FROM dbo.tblPlan pl WITH (NOLOCK)
            WHERE pl.IsDeleted = 0 AND pl.IsPublished = @IsPublished AND pl.Id = @ParsedCode;
    END

    -- ── User → tblUser ────────────────────────────────────────────────────
    ELSE IF @MasterDataCode = @UserCode
    BEGIN
        IF @Code IS NULL
            SELECT u.Id, u.FullName AS [Name], u.PhoneNumber AS [Code], 0 AS SortOrder
            FROM dbo.tblUser u WITH (NOLOCK)
            WHERE u.IsDeleted = 0 AND u.IsActive = 1
              AND (@SearchWord IS NULL
                   OR u.FullName    LIKE N'%' + @SearchWord + N'%'
                   OR u.PhoneNumber LIKE N'%' + @SearchWord + N'%')
            ORDER BY u.FullName;
        ELSE
            SELECT TOP 1 u.Id, u.FullName AS [Name], u.PhoneNumber AS [Code], 0 AS SortOrder
            FROM dbo.tblUser u WITH (NOLOCK)
            WHERE u.IsDeleted = 0 AND u.IsActive = 1 AND u.Id = @ParsedCode;
    END

    -- ── FamilyMember → tblFamilyMember [FamilyId scoped] ─────────────────
    ELSE IF @MasterDataCode = @FamilyMemberCode
    BEGIN
        IF @Code IS NULL
            SELECT fm.Id,
                   ISNULL(fm.DisplayName, u.FullName)  AS [Name],
                   CAST(fm.Role AS NVARCHAR(8))         AS [Code],
                   0                                    AS SortOrder
            FROM dbo.tblFamilyMember fm WITH (NOLOCK)
            LEFT JOIN dbo.tblUser u WITH (NOLOCK) ON u.UserId = fm.UserId AND u.IsDeleted = 0
            WHERE fm.IsDeleted = 0 AND fm.IsActive = 1
              AND (@FamilyId = 0 OR fm.FamilyId = @FamilyId)
              AND (@SearchWord IS NULL
                   OR ISNULL(fm.DisplayName, u.FullName) LIKE N'%' + @SearchWord + N'%')
            ORDER BY ISNULL(fm.DisplayName, u.FullName);
        ELSE
            SELECT TOP 1
                   fm.Id,
                   ISNULL(fm.DisplayName, u.FullName)  AS [Name],
                   CAST(fm.Role AS NVARCHAR(8))         AS [Code],
                   0                                    AS SortOrder
            FROM dbo.tblFamilyMember fm WITH (NOLOCK)
            LEFT JOIN dbo.tblUser u WITH (NOLOCK) ON u.UserId = fm.UserId AND u.IsDeleted = 0
            WHERE fm.IsDeleted = 0 AND fm.IsActive = 1
              AND (@FamilyId = 0 OR fm.FamilyId = @FamilyId)
              AND fm.Id = @ParsedCode;
    END

    -- ── ChildProfile → tblChildProfile [FamilyId scoped] ─────────────────
    ELSE IF @MasterDataCode = @ChildProfileCode
    BEGIN
        IF @Code IS NULL
            SELECT cp.Id, u.FullName AS [Name], ISNULL(cp.GradeLevel, N'') AS [Code], 0 AS SortOrder
            FROM dbo.tblChildProfile cp WITH (NOLOCK)
            JOIN dbo.tblUser u WITH (NOLOCK) ON u.UserId = cp.UserId AND u.IsDeleted = 0
            WHERE cp.IsDeleted = 0
              AND (@FamilyId = 0 OR cp.FamilyId = @FamilyId)
              AND (@SearchWord IS NULL
                   OR u.FullName      LIKE N'%' + @SearchWord + N'%'
                   OR cp.GradeLevel  LIKE N'%' + @SearchWord + N'%'
                   OR cp.SchoolName  LIKE N'%' + @SearchWord + N'%')
            ORDER BY u.FullName;
        ELSE
            SELECT TOP 1 cp.Id, u.FullName AS [Name], ISNULL(cp.GradeLevel, N'') AS [Code], 0 AS SortOrder
            FROM dbo.tblChildProfile cp WITH (NOLOCK)
            JOIN dbo.tblUser u WITH (NOLOCK) ON u.UserId = cp.UserId AND u.IsDeleted = 0
            WHERE cp.IsDeleted = 0
              AND (@FamilyId = 0 OR cp.FamilyId = @FamilyId)
              AND cp.Id = @ParsedCode;
    END

    -- ── TeacherProfile → tblTeacherProfile [FamilyId scoped] ─────────────
    ELSE IF @MasterDataCode = @TeacherProfileCode
    BEGIN
        IF @Code IS NULL
            SELECT tp.Id, u.FullName AS [Name], tp.SubjectName AS [Code], 0 AS SortOrder
            FROM dbo.tblTeacherProfile tp WITH (NOLOCK)
            JOIN dbo.tblUser u WITH (NOLOCK) ON u.UserId = tp.UserId AND u.IsDeleted = 0
            WHERE tp.IsDeleted = 0 AND tp.IsActive = 1
              AND (@FamilyId = 0 OR tp.FamilyId = @FamilyId)
              AND (@SearchWord IS NULL
                   OR u.FullName      LIKE N'%' + @SearchWord + N'%'
                   OR tp.SubjectName LIKE N'%' + @SearchWord + N'%')
            ORDER BY u.FullName;
        ELSE
            SELECT TOP 1 tp.Id, u.FullName AS [Name], tp.SubjectName AS [Code], 0 AS SortOrder
            FROM dbo.tblTeacherProfile tp WITH (NOLOCK)
            JOIN dbo.tblUser u WITH (NOLOCK) ON u.UserId = tp.UserId AND u.IsDeleted = 0
            WHERE tp.IsDeleted = 0 AND tp.IsActive = 1
              AND (@FamilyId = 0 OR tp.FamilyId = @FamilyId)
              AND tp.Id = @ParsedCode;
    END

    -- ── CustomAttendanceStatus → tblCustomAttendanceStatuses [FamilyId] ───
    ELSE IF @MasterDataCode = @CustomAttendanceStatusCode
    BEGIN
        IF @Code IS NULL
            SELECT cas.Id, cas.StatusName AS [Name], cas.ColorHex AS [Code], cas.SortOrder
            FROM dbo.tblCustomAttendanceStatuses cas WITH (NOLOCK)
            WHERE cas.IsDeleted = 0
              AND (@FamilyId = 0 OR cas.FamilyId = @FamilyId)
              AND (@SearchWord IS NULL OR cas.StatusName LIKE N'%' + @SearchWord + N'%')
            ORDER BY cas.SortOrder, cas.StatusName;
        ELSE
            SELECT TOP 1 cas.Id, cas.StatusName AS [Name], cas.ColorHex AS [Code], cas.SortOrder
            FROM dbo.tblCustomAttendanceStatuses cas WITH (NOLOCK)
            WHERE cas.IsDeleted = 0
              AND (@FamilyId = 0 OR cas.FamilyId = @FamilyId)
              AND cas.Id = @ParsedCode;
    END

    -- ── Reward → tblReward [FamilyId scoped + system rewards] ─────────────
    ELSE IF @MasterDataCode = @RewardCode
    BEGIN
        IF @Code IS NULL
            SELECT r.Id, r.RewardName AS [Name], CAST(r.CoinCost AS NVARCHAR(16)) AS [Code], r.SortOrder
            FROM dbo.tblReward r WITH (NOLOCK)
            WHERE r.IsDeleted = 0 AND r.IsPublished = @IsPublished
              AND (@FamilyId = 0 OR r.FamilyId = @FamilyId OR r.FamilyId IS NULL)
              AND (@SearchWord IS NULL OR r.RewardName LIKE N'%' + @SearchWord + N'%')
            ORDER BY r.SortOrder, r.RewardName;
        ELSE
            SELECT TOP 1 r.Id, r.RewardName AS [Name], CAST(r.CoinCost AS NVARCHAR(16)) AS [Code], r.SortOrder
            FROM dbo.tblReward r WITH (NOLOCK)
            WHERE r.IsDeleted = 0 AND r.IsPublished = @IsPublished
              AND (@FamilyId = 0 OR r.FamilyId = @FamilyId OR r.FamilyId IS NULL)
              AND r.Id = @ParsedCode;
    END

    -- ── TaskType → tblTaskType ────────────────────────────────────────────
    ELSE IF @MasterDataCode = @TaskTypeCode
    BEGIN
        IF @Code IS NULL
            SELECT tt.Id, tt.TaskTypeName AS [Name], tt.TaskTypeCode AS [Code], tt.SortOrder
            FROM dbo.tblTaskType tt WITH (NOLOCK)
            WHERE tt.IsDeleted = 0 AND tt.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR tt.TaskTypeName LIKE N'%' + @SearchWord + N'%')
            ORDER BY tt.SortOrder;
        ELSE
            SELECT TOP 1 tt.Id, tt.TaskTypeName AS [Name], tt.TaskTypeCode AS [Code], tt.SortOrder
            FROM dbo.tblTaskType tt WITH (NOLOCK)
            WHERE tt.IsDeleted = 0 AND tt.IsPublished = @IsPublished AND tt.Id = @ParsedCode;
    END

    -- ── TaskStatus → tblTaskStatus ────────────────────────────────────────
    ELSE IF @MasterDataCode = @TaskStatusCode
    BEGIN
        IF @Code IS NULL
            SELECT ts.Id, ts.TaskStatusName AS [Name], ts.TaskStatusCode AS [Code], ts.SortOrder
            FROM dbo.tblTaskStatus ts WITH (NOLOCK)
            WHERE ts.IsDeleted = 0 AND ts.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR ts.TaskStatusName LIKE N'%' + @SearchWord + N'%')
            ORDER BY ts.SortOrder;
        ELSE
            SELECT TOP 1 ts.Id, ts.TaskStatusName AS [Name], ts.TaskStatusCode AS [Code], ts.SortOrder
            FROM dbo.tblTaskStatus ts WITH (NOLOCK)
            WHERE ts.IsDeleted = 0 AND ts.IsPublished = @IsPublished AND ts.Id = @ParsedCode;
    END

    -- ── AttendanceStatus → tblAttendanceStatus ────────────────────────────
    ELSE IF @MasterDataCode = @AttendanceStatusCode
    BEGIN
        IF @Code IS NULL
            SELECT ast.Id, ast.AttendanceStatusName AS [Name], ast.AttendanceStatusCode AS [Code], ast.SortOrder
            FROM dbo.tblAttendanceStatus ast WITH (NOLOCK)
            WHERE ast.IsDeleted = 0 AND ast.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR ast.AttendanceStatusName LIKE N'%' + @SearchWord + N'%')
            ORDER BY ast.SortOrder;
        ELSE
            SELECT TOP 1 ast.Id, ast.AttendanceStatusName AS [Name], ast.AttendanceStatusCode AS [Code], ast.SortOrder
            FROM dbo.tblAttendanceStatus ast WITH (NOLOCK)
            WHERE ast.IsDeleted = 0 AND ast.IsPublished = @IsPublished AND ast.Id = @ParsedCode;
    END

    -- ── RewardType → tblRewardType ────────────────────────────────────────
    ELSE IF @MasterDataCode = @RewardTypeCode
    BEGIN
        IF @Code IS NULL
            SELECT rt.Id, rt.RewardTypeName AS [Name], rt.RewardTypeCode AS [Code], rt.SortOrder
            FROM dbo.tblRewardType rt WITH (NOLOCK)
            WHERE rt.IsDeleted = 0 AND rt.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR rt.RewardTypeName LIKE N'%' + @SearchWord + N'%')
            ORDER BY rt.SortOrder;
        ELSE
            SELECT TOP 1 rt.Id, rt.RewardTypeName AS [Name], rt.RewardTypeCode AS [Code], rt.SortOrder
            FROM dbo.tblRewardType rt WITH (NOLOCK)
            WHERE rt.IsDeleted = 0 AND rt.IsPublished = @IsPublished AND rt.Id = @ParsedCode;
    END

    -- ── CoinTransactionType → tblCoinTransactionType ──────────────────────
    ELSE IF @MasterDataCode = @CoinTransactionTypeCode
    BEGIN
        IF @Code IS NULL
            SELECT ct.Id, ct.CoinTransactionTypeName AS [Name], ct.CoinTransactionTypeCode AS [Code], ct.SortOrder
            FROM dbo.tblCoinTransactionType ct WITH (NOLOCK)
            WHERE ct.IsDeleted = 0 AND ct.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR ct.CoinTransactionTypeName LIKE N'%' + @SearchWord + N'%')
            ORDER BY ct.SortOrder;
        ELSE
            SELECT TOP 1 ct.Id, ct.CoinTransactionTypeName AS [Name], ct.CoinTransactionTypeCode AS [Code], ct.SortOrder
            FROM dbo.tblCoinTransactionType ct WITH (NOLOCK)
            WHERE ct.IsDeleted = 0 AND ct.IsPublished = @IsPublished AND ct.Id = @ParsedCode;
    END

    -- ── FeedbackRating → tblFeedbackRating ───────────────────────────────
    ELSE IF @MasterDataCode = @FeedbackRatingCode
    BEGIN
        IF @Code IS NULL
            SELECT fr.Id, fr.FeedbackRatingName AS [Name], fr.FeedbackRatingCode AS [Code], fr.SortOrder
            FROM dbo.tblFeedbackRating fr WITH (NOLOCK)
            WHERE fr.IsDeleted = 0 AND fr.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR fr.FeedbackRatingName LIKE N'%' + @SearchWord + N'%')
            ORDER BY fr.SortOrder;
        ELSE
            SELECT TOP 1 fr.Id, fr.FeedbackRatingName AS [Name], fr.FeedbackRatingCode AS [Code], fr.SortOrder
            FROM dbo.tblFeedbackRating fr WITH (NOLOCK)
            WHERE fr.IsDeleted = 0 AND fr.IsPublished = @IsPublished AND fr.Id = @ParsedCode;
    END

    -- ── CalendarEventType → tblCalendarEventType ──────────────────────────
    ELSE IF @MasterDataCode = @CalendarEventTypeCode
    BEGIN
        IF @Code IS NULL
            SELECT cet.Id, cet.CalendarEventTypeName AS [Name], cet.CalendarEventTypeCode AS [Code], cet.SortOrder
            FROM dbo.tblCalendarEventType cet WITH (NOLOCK)
            WHERE cet.IsDeleted = 0 AND cet.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR cet.CalendarEventTypeName LIKE N'%' + @SearchWord + N'%')
            ORDER BY cet.SortOrder;
        ELSE
            SELECT TOP 1 cet.Id, cet.CalendarEventTypeName AS [Name], cet.CalendarEventTypeCode AS [Code], cet.SortOrder
            FROM dbo.tblCalendarEventType cet WITH (NOLOCK)
            WHERE cet.IsDeleted = 0 AND cet.IsPublished = @IsPublished AND cet.Id = @ParsedCode;
    END

    -- ── NotificationType → tblNotificationType ────────────────────────────
    ELSE IF @MasterDataCode = @NotificationTypeCode
    BEGIN
        IF @Code IS NULL
            SELECT nt.Id, nt.NotificationTypeName AS [Name], nt.NotificationTypeCode AS [Code], nt.SortOrder
            FROM dbo.tblNotificationType nt WITH (NOLOCK)
            WHERE nt.IsDeleted = 0 AND nt.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR nt.NotificationTypeName LIKE N'%' + @SearchWord + N'%')
            ORDER BY nt.SortOrder;
        ELSE
            SELECT TOP 1 nt.Id, nt.NotificationTypeName AS [Name], nt.NotificationTypeCode AS [Code], nt.SortOrder
            FROM dbo.tblNotificationType nt WITH (NOLOCK)
            WHERE nt.IsDeleted = 0 AND nt.IsPublished = @IsPublished AND nt.Id = @ParsedCode;
    END

    -- ── OTPType → tblOTPType ──────────────────────────────────────────────
    ELSE IF @MasterDataCode = @OTPTypeCode
    BEGIN
        IF @Code IS NULL
            SELECT ot.Id, ot.OTPTypeName AS [Name], ot.OTPTypeCode AS [Code], ot.SortOrder
            FROM dbo.tblOTPType ot WITH (NOLOCK)
            WHERE ot.IsDeleted = 0 AND ot.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR ot.OTPTypeName LIKE N'%' + @SearchWord + N'%')
            ORDER BY ot.SortOrder;
        ELSE
            SELECT TOP 1 ot.Id, ot.OTPTypeName AS [Name], ot.OTPTypeCode AS [Code], ot.SortOrder
            FROM dbo.tblOTPType ot WITH (NOLOCK)
            WHERE ot.IsDeleted = 0 AND ot.IsPublished = @IsPublished AND ot.Id = @ParsedCode;
    END

    -- DocumentCategory -> tblDocumentCategory
    ELSE IF @MasterDataCode = @DocumentCategoryCode
    BEGIN
        IF @Code IS NULL
            SELECT dc.Id, dc.DocumentCategoryName AS [Name], dc.DocumentCategoryCode AS [Code], dc.SortOrder
            FROM dbo.tblDocumentCategory dc WITH (NOLOCK)
            WHERE dc.IsDeleted = 0 AND dc.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR dc.DocumentCategoryName LIKE N'%' + @SearchWord + N'%')
            ORDER BY dc.SortOrder;
        ELSE
            SELECT TOP 1 dc.Id, dc.DocumentCategoryName AS [Name], dc.DocumentCategoryCode AS [Code], dc.SortOrder
            FROM dbo.tblDocumentCategory dc WITH (NOLOCK)
            WHERE dc.IsDeleted = 0 AND dc.IsPublished = @IsPublished AND dc.Id = @ParsedCode;
    END

    -- HealthRecordType -> tblHealthRecordType
    ELSE IF @MasterDataCode = @HealthRecordTypeCode
    BEGIN
        IF @Code IS NULL
            SELECT hrt.Id, hrt.HealthRecordTypeName AS [Name], hrt.HealthRecordTypeCode AS [Code], hrt.SortOrder
            FROM dbo.tblHealthRecordType hrt WITH (NOLOCK)
            WHERE hrt.IsDeleted = 0 AND hrt.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR hrt.HealthRecordTypeName LIKE N'%' + @SearchWord + N'%')
            ORDER BY hrt.SortOrder;
        ELSE
            SELECT TOP 1 hrt.Id, hrt.HealthRecordTypeName AS [Name], hrt.HealthRecordTypeCode AS [Code], hrt.SortOrder
            FROM dbo.tblHealthRecordType hrt WITH (NOLOCK)
            WHERE hrt.IsDeleted = 0 AND hrt.IsPublished = @IsPublished AND hrt.Id = @ParsedCode;
    END

    -- SafeZoneType -> tblSafeZoneType
    ELSE IF @MasterDataCode = @SafeZoneTypeCode
    BEGIN
        IF @Code IS NULL
            SELECT szt.Id, szt.SafeZoneTypeName AS [Name], szt.SafeZoneTypeCode AS [Code], szt.SortOrder
            FROM dbo.tblSafeZoneType szt WITH (NOLOCK)
            WHERE szt.IsDeleted = 0 AND szt.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR szt.SafeZoneTypeName LIKE N'%' + @SearchWord + N'%')
            ORDER BY szt.SortOrder;
        ELSE
            SELECT TOP 1 szt.Id, szt.SafeZoneTypeName AS [Name], szt.SafeZoneTypeCode AS [Code], szt.SortOrder
            FROM dbo.tblSafeZoneType szt WITH (NOLOCK)
            WHERE szt.IsDeleted = 0 AND szt.IsPublished = @IsPublished AND szt.Id = @ParsedCode;
    END

    -- FinanceCategory -> tblFinanceCategory
    ELSE IF @MasterDataCode = @FinanceCategoryCode
    BEGIN
        IF @Code IS NULL
            SELECT fc.Id, fc.FinanceCategoryName AS [Name], fc.FinanceCategoryCode AS [Code], fc.SortOrder
            FROM dbo.tblFinanceCategory fc WITH (NOLOCK)
            WHERE fc.IsDeleted = 0 AND fc.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR fc.FinanceCategoryName LIKE N'%' + @SearchWord + N'%')
            ORDER BY fc.SortOrder;
        ELSE
            SELECT TOP 1 fc.Id, fc.FinanceCategoryName AS [Name], fc.FinanceCategoryCode AS [Code], fc.SortOrder
            FROM dbo.tblFinanceCategory fc WITH (NOLOCK)
            WHERE fc.IsDeleted = 0 AND fc.IsPublished = @IsPublished AND fc.Id = @ParsedCode;
    END

    -- PillarTag -> tblPillarTag (script 129)
    ELSE IF @MasterDataCode = @PillarTagCode
    BEGIN
        IF @Code IS NULL
            SELECT pt.Id, pt.PillarTagName AS [Name], pt.PillarTagCode AS [Code], pt.SortOrder
            FROM dbo.tblPillarTag pt WITH (NOLOCK)
            WHERE pt.IsDeleted = 0 AND pt.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR pt.PillarTagName LIKE N'%' + @SearchWord + N'%')
            ORDER BY pt.SortOrder;
        ELSE
            SELECT TOP 1 pt.Id, pt.PillarTagName AS [Name], pt.PillarTagCode AS [Code], pt.SortOrder
            FROM dbo.tblPillarTag pt WITH (NOLOCK)
            WHERE pt.IsDeleted = 0 AND pt.IsPublished = @IsPublished AND pt.Id = @ParsedCode;
    END

    -- FamilyLinkType -> tblFamilyLinkType (script 129)
    ELSE IF @MasterDataCode = @FamilyLinkTypeCode
    BEGIN
        IF @Code IS NULL
            SELECT flt.Id, flt.FamilyLinkTypeName AS [Name], flt.FamilyLinkTypeCode AS [Code], flt.SortOrder
            FROM dbo.tblFamilyLinkType flt WITH (NOLOCK)
            WHERE flt.IsDeleted = 0 AND flt.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR flt.FamilyLinkTypeName LIKE N'%' + @SearchWord + N'%')
            ORDER BY flt.SortOrder;
        ELSE
            SELECT TOP 1 flt.Id, flt.FamilyLinkTypeName AS [Name], flt.FamilyLinkTypeCode AS [Code], flt.SortOrder
            FROM dbo.tblFamilyLinkType flt WITH (NOLOCK)
            WHERE flt.IsDeleted = 0 AND flt.IsPublished = @IsPublished AND flt.Id = @ParsedCode;
    END

    -- RewardCategory -> tblRewardCategory (script 131)
    ELSE IF @MasterDataCode = @RewardCategoryCode
    BEGIN
        IF @Code IS NULL
            SELECT rc.Id, rc.RewardCategoryName AS [Name], rc.RewardCategoryCode AS [Code], rc.SortOrder
            FROM dbo.tblRewardCategory rc WITH (NOLOCK)
            WHERE rc.IsDeleted = 0 AND rc.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR rc.RewardCategoryName LIKE N'%' + @SearchWord + N'%')
            ORDER BY rc.SortOrder;
        ELSE
            SELECT TOP 1 rc.Id, rc.RewardCategoryName AS [Name], rc.RewardCategoryCode AS [Code], rc.SortOrder
            FROM dbo.tblRewardCategory rc WITH (NOLOCK)
            WHERE rc.IsDeleted = 0 AND rc.IsPublished = @IsPublished AND rc.Id = @ParsedCode;
    END

    -- CalendarVisibility -> tblCalendarVisibility (script 131)
    ELSE IF @MasterDataCode = @CalendarVisibilityCode
    BEGIN
        IF @Code IS NULL
            SELECT cv.Id, cv.CalendarVisibilityName AS [Name], cv.CalendarVisibilityCode AS [Code], cv.SortOrder
            FROM dbo.tblCalendarVisibility cv WITH (NOLOCK)
            WHERE cv.IsDeleted = 0 AND cv.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR cv.CalendarVisibilityName LIKE N'%' + @SearchWord + N'%')
            ORDER BY cv.SortOrder;
        ELSE
            SELECT TOP 1 cv.Id, cv.CalendarVisibilityName AS [Name], cv.CalendarVisibilityCode AS [Code], cv.SortOrder
            FROM dbo.tblCalendarVisibility cv WITH (NOLOCK)
            WHERE cv.IsDeleted = 0 AND cv.IsPublished = @IsPublished AND cv.Id = @ParsedCode;
    END

    -- CalendarReminder -> tblCalendarReminder (script 131)
    ELSE IF @MasterDataCode = @CalendarReminderCode
    BEGIN
        IF @Code IS NULL
            SELECT cr.Id, cr.CalendarReminderName AS [Name], cr.CalendarReminderCode AS [Code], cr.SortOrder
            FROM dbo.tblCalendarReminder cr WITH (NOLOCK)
            WHERE cr.IsDeleted = 0 AND cr.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR cr.CalendarReminderName LIKE N'%' + @SearchWord + N'%')
            ORDER BY cr.SortOrder;
        ELSE
            SELECT TOP 1 cr.Id, cr.CalendarReminderName AS [Name], cr.CalendarReminderCode AS [Code], cr.SortOrder
            FROM dbo.tblCalendarReminder cr WITH (NOLOCK)
            WHERE cr.IsDeleted = 0 AND cr.IsPublished = @IsPublished AND cr.Id = @ParsedCode;
    END

    -- AdminFamilyStatus -> tblAdminFamilyStatus (script 131)
    ELSE IF @MasterDataCode = @AdminFamilyStatusCode
    BEGIN
        IF @Code IS NULL
            SELECT afs.Id, afs.AdminFamilyStatusName AS [Name], afs.AdminFamilyStatusCode AS [Code], afs.SortOrder
            FROM dbo.tblAdminFamilyStatus afs WITH (NOLOCK)
            WHERE afs.IsDeleted = 0 AND afs.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR afs.AdminFamilyStatusName LIKE N'%' + @SearchWord + N'%')
            ORDER BY afs.SortOrder;
        ELSE
            SELECT TOP 1 afs.Id, afs.AdminFamilyStatusName AS [Name], afs.AdminFamilyStatusCode AS [Code], afs.SortOrder
            FROM dbo.tblAdminFamilyStatus afs WITH (NOLOCK)
            WHERE afs.IsDeleted = 0 AND afs.IsPublished = @IsPublished AND afs.Id = @ParsedCode;
    END

    -- CampaignSchedule -> tblCampaignSchedule (script 131)
    ELSE IF @MasterDataCode = @CampaignScheduleCode
    BEGIN
        IF @Code IS NULL
            SELECT cs.Id, cs.CampaignScheduleName AS [Name], cs.CampaignScheduleCode AS [Code], cs.SortOrder
            FROM dbo.tblCampaignSchedule cs WITH (NOLOCK)
            WHERE cs.IsDeleted = 0 AND cs.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR cs.CampaignScheduleName LIKE N'%' + @SearchWord + N'%')
            ORDER BY cs.SortOrder;
        ELSE
            SELECT TOP 1 cs.Id, cs.CampaignScheduleName AS [Name], cs.CampaignScheduleCode AS [Code], cs.SortOrder
            FROM dbo.tblCampaignSchedule cs WITH (NOLOCK)
            WHERE cs.IsDeleted = 0 AND cs.IsPublished = @IsPublished AND cs.Id = @ParsedCode;
    END

    -- BloodGroup -> tblBloodGroup (script 133)
    ELSE IF @MasterDataCode = @BloodGroupCode
    BEGIN
        IF @Code IS NULL
            SELECT bg.Id, bg.BloodGroupName AS [Name], bg.BloodGroupCode AS [Code], bg.SortOrder
            FROM dbo.tblBloodGroup bg WITH (NOLOCK)
            WHERE bg.IsDeleted = 0 AND bg.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR bg.BloodGroupName LIKE N'%' + @SearchWord + N'%')
            ORDER BY bg.SortOrder;
        ELSE
            SELECT TOP 1 bg.Id, bg.BloodGroupName AS [Name], bg.BloodGroupCode AS [Code], bg.SortOrder
            FROM dbo.tblBloodGroup bg WITH (NOLOCK)
            WHERE bg.IsDeleted = 0 AND bg.IsPublished = @IsPublished AND bg.Id = @ParsedCode;
    END

    -- AllergyCategory -> tblAllergyCategory (script 133)
    ELSE IF @MasterDataCode = @AllergyCategoryCode
    BEGIN
        IF @Code IS NULL
            SELECT ac.Id, ac.AllergyCategoryName AS [Name], ac.AllergyCategoryCode AS [Code], ac.SortOrder
            FROM dbo.tblAllergyCategory ac WITH (NOLOCK)
            WHERE ac.IsDeleted = 0 AND ac.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR ac.AllergyCategoryName LIKE N'%' + @SearchWord + N'%')
            ORDER BY ac.SortOrder;
        ELSE
            SELECT TOP 1 ac.Id, ac.AllergyCategoryName AS [Name], ac.AllergyCategoryCode AS [Code], ac.SortOrder
            FROM dbo.tblAllergyCategory ac WITH (NOLOCK)
            WHERE ac.IsDeleted = 0 AND ac.IsPublished = @IsPublished AND ac.Id = @ParsedCode;
    END

    -- ChronicCondition -> tblChronicCondition (script 133)
    ELSE IF @MasterDataCode = @ChronicConditionCode
    BEGIN
        IF @Code IS NULL
            SELECT cc.Id, cc.ChronicConditionName AS [Name], cc.ChronicConditionCode AS [Code], cc.SortOrder
            FROM dbo.tblChronicCondition cc WITH (NOLOCK)
            WHERE cc.IsDeleted = 0 AND cc.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR cc.ChronicConditionName LIKE N'%' + @SearchWord + N'%')
            ORDER BY cc.SortOrder;
        ELSE
            SELECT TOP 1 cc.Id, cc.ChronicConditionName AS [Name], cc.ChronicConditionCode AS [Code], cc.SortOrder
            FROM dbo.tblChronicCondition cc WITH (NOLOCK)
            WHERE cc.IsDeleted = 0 AND cc.IsPublished = @IsPublished AND cc.Id = @ParsedCode;
    END

    -- SafetyAlertType -> tblSafetyAlertType (script 133)
    ELSE IF @MasterDataCode = @SafetyAlertTypeCode
    BEGIN
        IF @Code IS NULL
            SELECT sat.Id, sat.SafetyAlertTypeName AS [Name], sat.SafetyAlertTypeCode AS [Code], sat.SortOrder
            FROM dbo.tblSafetyAlertType sat WITH (NOLOCK)
            WHERE sat.IsDeleted = 0 AND sat.IsPublished = @IsPublished
              AND (@SearchWord IS NULL OR sat.SafetyAlertTypeName LIKE N'%' + @SearchWord + N'%')
            ORDER BY sat.SortOrder;
        ELSE
            SELECT TOP 1 sat.Id, sat.SafetyAlertTypeName AS [Name], sat.SafetyAlertTypeCode AS [Code], sat.SortOrder
            FROM dbo.tblSafetyAlertType sat WITH (NOLOCK)
            WHERE sat.IsDeleted = 0 AND sat.IsPublished = @IsPublished AND sat.Id = @ParsedCode;
    END

    -- Unrecognised MasterDataCode → no rows returned.
    -- BAL must check @@ROWCOUNT after calling this SP.
END
GO
