SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-------------------------------------------------------------------------------------------------------------
-- Created By       : FamilyFirst Delivery (FF-080, FF-081, FF-083)
-- Date Created     : 23 Dec 2026
-- Description      : Sprint 2 lookups: tblRewardCategory, tblCalendarVisibility, tblCalendarReminder, tblAdminFamilyStatus,
--                    tblCampaignSchedule with seed rows and tblMasterData registry rows.
--                    SQL Server copy of PostgreSql/130_LookupTables_S2.sql (applied to live Supabase 2026-12-23).
--                    Idempotent. Restart the API afterwards (master data cache).
-------------------------------------------------------------------------------------------------------------

IF OBJECT_ID(N'dbo.tblRewardCategory', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblRewardCategory
    (
        RewardCategoryId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblRewardCategory_Id DEFAULT (NEWID()),
        RewardCategoryName    NVARCHAR(128) NOT NULL,
        RewardCategoryCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblRewardCategory_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblRewardCategory_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblRewardCategory_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblRewardCategory_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblRewardCategory_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblRewardCategory_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblRewardCategory_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblRewardCategory_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblRewardCategory_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblRewardCategory_RewardCategoryId PRIMARY KEY CLUSTERED (RewardCategoryId)
    );
END
GO

INSERT INTO dbo.tblRewardCategory (RewardCategoryName, RewardCategoryCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'Family activity', N'FamilyActivity', 1),
    (N'Food treat', N'FoodTreat', 2),
    (N'Outing', N'Outing', 3),
    (N'Purchase', N'Purchase', 4),
    (N'Screen time', N'ScreenTime', 5)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblRewardCategory t WHERE t.RewardCategoryCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblRewardCategory', N'RewardCategory', 0, 26, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'RewardCategory' AND m.IsDeleted = 0);
GO

IF OBJECT_ID(N'dbo.tblCalendarVisibility', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblCalendarVisibility
    (
        CalendarVisibilityId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblCalendarVisibility_Id DEFAULT (NEWID()),
        CalendarVisibilityName    NVARCHAR(128) NOT NULL,
        CalendarVisibilityCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblCalendarVisibility_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblCalendarVisibility_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblCalendarVisibility_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblCalendarVisibility_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblCalendarVisibility_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblCalendarVisibility_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblCalendarVisibility_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblCalendarVisibility_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblCalendarVisibility_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblCalendarVisibility_CalendarVisibilityId PRIMARY KEY CLUSTERED (CalendarVisibilityId)
    );
END
GO

INSERT INTO dbo.tblCalendarVisibility (CalendarVisibilityName, CalendarVisibilityCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'Family', N'Family', 1),
    (N'Parent', N'Parent', 2),
    (N'Child', N'Child', 3),
    (N'Elder', N'Elder', 4),
    (N'Caregiver', N'Caregiver', 5)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblCalendarVisibility t WHERE t.CalendarVisibilityCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblCalendarVisibility', N'CalendarVisibility', 0, 27, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'CalendarVisibility' AND m.IsDeleted = 0);
GO

IF OBJECT_ID(N'dbo.tblCalendarReminder', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblCalendarReminder
    (
        CalendarReminderId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblCalendarReminder_Id DEFAULT (NEWID()),
        CalendarReminderName    NVARCHAR(128) NOT NULL,
        CalendarReminderCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblCalendarReminder_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblCalendarReminder_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblCalendarReminder_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblCalendarReminder_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblCalendarReminder_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblCalendarReminder_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblCalendarReminder_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblCalendarReminder_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblCalendarReminder_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblCalendarReminder_CalendarReminderId PRIMARY KEY CLUSTERED (CalendarReminderId)
    );
END
GO

INSERT INTO dbo.tblCalendarReminder (CalendarReminderName, CalendarReminderCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'5 min', N'5', 1),
    (N'10 min', N'10', 2),
    (N'15 min', N'15', 3),
    (N'30 min', N'30', 4),
    (N'1 hour', N'60', 5),
    (N'2 hours', N'120', 6),
    (N'8 hours', N'480', 7),
    (N'1 day', N'1440', 8),
    (N'3 days', N'4320', 9)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblCalendarReminder t WHERE t.CalendarReminderCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblCalendarReminder', N'CalendarReminder', 0, 28, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'CalendarReminder' AND m.IsDeleted = 0);
GO

IF OBJECT_ID(N'dbo.tblAdminFamilyStatus', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblAdminFamilyStatus
    (
        AdminFamilyStatusId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblAdminFamilyStatus_Id DEFAULT (NEWID()),
        AdminFamilyStatusName    NVARCHAR(128) NOT NULL,
        AdminFamilyStatusCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblAdminFamilyStatus_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblAdminFamilyStatus_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblAdminFamilyStatus_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblAdminFamilyStatus_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblAdminFamilyStatus_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblAdminFamilyStatus_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblAdminFamilyStatus_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblAdminFamilyStatus_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblAdminFamilyStatus_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblAdminFamilyStatus_AdminFamilyStatusId PRIMARY KEY CLUSTERED (AdminFamilyStatusId)
    );
END
GO

INSERT INTO dbo.tblAdminFamilyStatus (AdminFamilyStatusName, AdminFamilyStatusCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'Active', N'Active', 1),
    (N'Flagged', N'Flagged', 2)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblAdminFamilyStatus t WHERE t.AdminFamilyStatusCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblAdminFamilyStatus', N'AdminFamilyStatus', 0, 29, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'AdminFamilyStatus' AND m.IsDeleted = 0);
GO

IF OBJECT_ID(N'dbo.tblCampaignSchedule', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblCampaignSchedule
    (
        CampaignScheduleId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblCampaignSchedule_Id DEFAULT (NEWID()),
        CampaignScheduleName    NVARCHAR(128) NOT NULL,
        CampaignScheduleCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblCampaignSchedule_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblCampaignSchedule_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblCampaignSchedule_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblCampaignSchedule_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblCampaignSchedule_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblCampaignSchedule_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblCampaignSchedule_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblCampaignSchedule_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblCampaignSchedule_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblCampaignSchedule_CampaignScheduleId PRIMARY KEY CLUSTERED (CampaignScheduleId)
    );
END
GO

INSERT INTO dbo.tblCampaignSchedule (CampaignScheduleName, CampaignScheduleCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'Immediately', N'0', 1),
    (N'In 1 hour', N'60', 2),
    (N'Tomorrow', N'1440', 3)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblCampaignSchedule t WHERE t.CampaignScheduleCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblCampaignSchedule', N'CampaignSchedule', 0, 30, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'CampaignSchedule' AND m.IsDeleted = 0);
GO

