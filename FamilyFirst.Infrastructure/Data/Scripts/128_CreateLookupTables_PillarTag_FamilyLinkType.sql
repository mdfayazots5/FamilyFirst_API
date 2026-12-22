SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-------------------------------------------------------------------------------------------------------------
-- Created By       : FamilyFirst Delivery (FF-165, FF-075, FF-078)
-- Date Created     : 23 Dec 2026
-- Description      : FF-165 status lookups follow the API enums; new lookup tables tblPillarTag and tblFamilyLinkType with seed rows and tblMasterData registry rows.
--                    SQL Server copy of PostgreSql/128_LookupTables_FF165.sql (applied to live Supabase 2026-12-23).
--                    Idempotent. Restart the API afterwards (master data cache).
-------------------------------------------------------------------------------------------------------------

-- FF-165: lookups follow the API enums.
UPDATE dbo.tblTaskStatus SET TaskStatusName = N'In progress', UpdatedBy = N'FF-165', LastUpdated = GETDATE() WHERE TaskStatusCode = N'INPROGRESS' AND IsDeleted = 0;
UPDATE dbo.tblTaskStatus SET TaskStatusName = N'Submitted for review', TaskStatusCode = N'SUBMITTEDFORREVIEW', SortOrder = 3, UpdatedBy = N'FF-165', LastUpdated = GETDATE() WHERE TaskStatusCode = N'COMPLETED' AND IsDeleted = 0;
UPDATE dbo.tblTaskStatus SET TaskStatusName = N'Flagged', TaskStatusCode = N'FLAGGED', SortOrder = 5, UpdatedBy = N'FF-165', LastUpdated = GETDATE() WHERE TaskStatusCode = N'REJECTED' AND IsDeleted = 0;
INSERT INTO dbo.tblTaskStatus (TaskStatusName, TaskStatusCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT N'Missed', N'MISSED', 6, 1, 1, 0, GETDATE(), N'FF-165' WHERE NOT EXISTS (SELECT 1 FROM dbo.tblTaskStatus WHERE TaskStatusCode = N'MISSED' AND IsDeleted = 0);
UPDATE dbo.tblAttendanceStatus SET AttendanceStatusName = N'Left early', AttendanceStatusCode = N'LEFTEARLY', SortOrder = 4, UpdatedBy = N'FF-165', LastUpdated = GETDATE() WHERE AttendanceStatusCode = N'HALFDAY' AND IsDeleted = 0;
GO

IF OBJECT_ID(N'dbo.tblPillarTag', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblPillarTag
    (
        PillarTagId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblPillarTag_Id DEFAULT (NEWID()),
        PillarTagName    NVARCHAR(128) NOT NULL,
        PillarTagCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblPillarTag_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblPillarTag_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblPillarTag_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblPillarTag_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblPillarTag_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblPillarTag_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblPillarTag_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblPillarTag_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblPillarTag_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblPillarTag_PillarTagId PRIMARY KEY CLUSTERED (PillarTagId)
    );
END
GO

INSERT INTO dbo.tblPillarTag (PillarTagName, PillarTagCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'Study', N'Study', 1),
    (N'Cleanliness', N'Cleanliness', 2),
    (N'Discipline', N'Discipline', 3),
    (N'Screen control', N'ScreenControl', 4),
    (N'Responsibility', N'Responsibility', 5)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblPillarTag t WHERE t.PillarTagCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblPillarTag', N'PillarTag', 0, 24, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'PillarTag' AND m.IsDeleted = 0);
GO

IF OBJECT_ID(N'dbo.tblFamilyLinkType', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblFamilyLinkType
    (
        FamilyLinkTypeId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblFamilyLinkType_Id DEFAULT (NEWID()),
        FamilyLinkTypeName    NVARCHAR(128) NOT NULL,
        FamilyLinkTypeCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblFamilyLinkType_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblFamilyLinkType_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblFamilyLinkType_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblFamilyLinkType_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblFamilyLinkType_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblFamilyLinkType_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblFamilyLinkType_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblFamilyLinkType_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblFamilyLinkType_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblFamilyLinkType_FamilyLinkTypeId PRIMARY KEY CLUSTERED (FamilyLinkTypeId)
    );
END
GO

INSERT INTO dbo.tblFamilyLinkType (FamilyLinkTypeName, FamilyLinkTypeCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'Father', N'Father', 1),
    (N'Mother', N'Mother', 2),
    (N'Son', N'Son', 3),
    (N'Daughter', N'Daughter', 4),
    (N'Grandfather', N'Grandfather', 5),
    (N'Grandmother', N'Grandmother', 6),
    (N'Tutor', N'Tutor', 7),
    (N'Arabic teacher', N'ArabicTeacher', 8),
    (N'Music teacher', N'MusicTeacher', 9),
    (N'Driver', N'Driver', 10),
    (N'Caregiver', N'Caregiver', 11),
    (N'Uncle', N'Uncle', 12),
    (N'Aunt', N'Aunt', 13)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblFamilyLinkType t WHERE t.FamilyLinkTypeCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblFamilyLinkType', N'FamilyLinkType', 0, 25, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'FamilyLinkType' AND m.IsDeleted = 0);
GO
