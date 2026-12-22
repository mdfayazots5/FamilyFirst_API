SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-------------------------------------------------------------------------------------------------------------
-- Created By       : FamilyFirst Delivery (FF-086, FF-087)
-- Date Created     : 23 Dec 2026
-- Description      : Sprint 3 lookups: tblBloodGroup, tblAllergyCategory, tblChronicCondition, tblSafetyAlertType with seed
--                    rows and tblMasterData registry rows.
--                    SQL Server copy of PostgreSql/132_LookupTables_S3.sql (applied to live Supabase 2026-12-23).
--                    Idempotent. Restart the API afterwards (master data cache).
-------------------------------------------------------------------------------------------------------------

IF OBJECT_ID(N'dbo.tblBloodGroup', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblBloodGroup
    (
        BloodGroupId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblBloodGroup_Id DEFAULT (NEWID()),
        BloodGroupName    NVARCHAR(128) NOT NULL,
        BloodGroupCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblBloodGroup_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblBloodGroup_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblBloodGroup_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblBloodGroup_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblBloodGroup_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblBloodGroup_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblBloodGroup_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblBloodGroup_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblBloodGroup_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblBloodGroup_BloodGroupId PRIMARY KEY CLUSTERED (BloodGroupId)
    );
END
GO

INSERT INTO dbo.tblBloodGroup (BloodGroupName, BloodGroupCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'A+', N'A+', 1),
    (N'A-', N'A-', 2),
    (N'B+', N'B+', 3),
    (N'B-', N'B-', 4),
    (N'AB+', N'AB+', 5),
    (N'AB-', N'AB-', 6),
    (N'O+', N'O+', 7),
    (N'O-', N'O-', 8)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblBloodGroup t WHERE t.BloodGroupCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblBloodGroup', N'BloodGroup', 0, 31, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'BloodGroup' AND m.IsDeleted = 0);
GO

IF OBJECT_ID(N'dbo.tblAllergyCategory', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblAllergyCategory
    (
        AllergyCategoryId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblAllergyCategory_Id DEFAULT (NEWID()),
        AllergyCategoryName    NVARCHAR(128) NOT NULL,
        AllergyCategoryCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblAllergyCategory_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblAllergyCategory_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblAllergyCategory_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblAllergyCategory_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblAllergyCategory_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblAllergyCategory_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblAllergyCategory_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblAllergyCategory_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblAllergyCategory_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblAllergyCategory_AllergyCategoryId PRIMARY KEY CLUSTERED (AllergyCategoryId)
    );
END
GO

INSERT INTO dbo.tblAllergyCategory (AllergyCategoryName, AllergyCategoryCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'Food', N'Food', 1),
    (N'Medication', N'Medication', 2),
    (N'Environmental', N'Environmental', 3)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblAllergyCategory t WHERE t.AllergyCategoryCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblAllergyCategory', N'AllergyCategory', 0, 32, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'AllergyCategory' AND m.IsDeleted = 0);
GO

IF OBJECT_ID(N'dbo.tblChronicCondition', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblChronicCondition
    (
        ChronicConditionId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblChronicCondition_Id DEFAULT (NEWID()),
        ChronicConditionName    NVARCHAR(128) NOT NULL,
        ChronicConditionCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblChronicCondition_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblChronicCondition_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblChronicCondition_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblChronicCondition_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblChronicCondition_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblChronicCondition_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblChronicCondition_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblChronicCondition_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblChronicCondition_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblChronicCondition_ChronicConditionId PRIMARY KEY CLUSTERED (ChronicConditionId)
    );
END
GO

INSERT INTO dbo.tblChronicCondition (ChronicConditionName, ChronicConditionCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'Asthma', N'Asthma', 1),
    (N'Diabetes', N'Diabetes', 2),
    (N'Epilepsy', N'Epilepsy', 3),
    (N'Heart condition', N'Heart condition', 4),
    (N'Other', N'Other', 5)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblChronicCondition t WHERE t.ChronicConditionCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblChronicCondition', N'ChronicCondition', 0, 33, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'ChronicCondition' AND m.IsDeleted = 0);
GO

IF OBJECT_ID(N'dbo.tblSafetyAlertType', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblSafetyAlertType
    (
        SafetyAlertTypeId      BIGINT IDENTITY(1,1) NOT NULL,
        Id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_tblSafetyAlertType_Id DEFAULT (NEWID()),
        SafetyAlertTypeName    NVARCHAR(128) NOT NULL,
        SafetyAlertTypeCode    NVARCHAR(64) NOT NULL,
        CompanyId       INT NOT NULL CONSTRAINT DF_tblSafetyAlertType_CompanyId DEFAULT (1),
        SiteId          INT NOT NULL CONSTRAINT DF_tblSafetyAlertType_SiteId DEFAULT (1),
        DepartmentId    INT NULL,
        Tag             NVARCHAR(64) NULL,
        Comments        NVARCHAR(256) NULL,
        DisplayOnWeb    BIT NOT NULL CONSTRAINT DF_tblSafetyAlertType_DisplayOnWeb DEFAULT (1),
        IsPublished     BIT NOT NULL CONSTRAINT DF_tblSafetyAlertType_IsPublished DEFAULT (1),
        DatePublished   DATETIME2 NULL,
        PublishedBy     NVARCHAR(128) NULL,
        SortOrder       INT NOT NULL CONSTRAINT DF_tblSafetyAlertType_SortOrder DEFAULT (0),
        IPAddress       NVARCHAR(64) NOT NULL CONSTRAINT DF_tblSafetyAlertType_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy       NVARCHAR(128) NOT NULL CONSTRAINT DF_tblSafetyAlertType_CreatedBy DEFAULT (N'Admin'),
        DateCreated     DATETIME2 NOT NULL CONSTRAINT DF_tblSafetyAlertType_DateCreated DEFAULT (GETDATE()),
        UpdatedBy       NVARCHAR(128) NULL,
        LastUpdated     DATETIME2 NULL,
        DeletedBy       NVARCHAR(128) NULL,
        DateDeleted     DATETIME2 NULL,
        IsDeleted       BIT NOT NULL CONSTRAINT DF_tblSafetyAlertType_IsDeleted DEFAULT (0),
        CONSTRAINT PK_tblSafetyAlertType_SafetyAlertTypeId PRIMARY KEY CLUSTERED (SafetyAlertTypeId)
    );
END
GO

INSERT INTO dbo.tblSafetyAlertType (SafetyAlertTypeName, SafetyAlertTypeCode, SortOrder, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT s.N, s.C, s.O, 1, 1, 0, GETDATE(), N'System'
FROM (VALUES
    (N'Zone arrival', N'ZoneArrival', 1),
    (N'Zone departure', N'ZoneDeparture', 2),
    (N'Late arrival', N'LateAlert', 3),
    (N'SOS', N'SOS', 4),
    (N'Low battery', N'BatteryWarning', 5),
    (N'Location outdated', N'LocationStale', 6),
    (N'Sharing paused', N'LocationSharingPaused', 7)
) AS s (N, C, O)
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblSafetyAlertType t WHERE t.SafetyAlertTypeCode = s.C AND t.IsDeleted = 0);
GO

INSERT INTO dbo.tblMasterData (MasterDataName, MasterDataCode, IsMasterData, SortOrder, CreatedBy)
SELECT N'tblSafetyAlertType', N'SafetyAlertType', 0, 34, N'System'
WHERE NOT EXISTS (SELECT 1 FROM dbo.tblMasterData m WHERE m.MasterDataCode = N'SafetyAlertType' AND m.IsDeleted = 0);
GO

