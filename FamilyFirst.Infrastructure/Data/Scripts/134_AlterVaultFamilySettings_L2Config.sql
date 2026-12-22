SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-------------------------------------------------------------------------------------------------------------
-- Created By       : FamilyFirst Delivery (FF-049, FF-050, FF-051, FF-052)
-- Date Created     : 23 Dec 2026
-- Description      : Level 2 admin config JSON columns on tblVaultFamilySettings (Safe Zone rules, Report
--                    automation, Escalation, Document category config). SQL Server copy of
--                    PostgreSql/134_VaultFamilySettings_L2Config.sql (applied to live Supabase). Idempotent.
-------------------------------------------------------------------------------------------------------------
IF COL_LENGTH(N'dbo.tblVaultFamilySettings', N'SafeZoneRulesJson') IS NULL
    ALTER TABLE dbo.tblVaultFamilySettings ADD SafeZoneRulesJson NVARCHAR(2000) NULL;
IF COL_LENGTH(N'dbo.tblVaultFamilySettings', N'ReportAutomationJson') IS NULL
    ALTER TABLE dbo.tblVaultFamilySettings ADD ReportAutomationJson NVARCHAR(1000) NULL;
IF COL_LENGTH(N'dbo.tblVaultFamilySettings', N'EscalationJson') IS NULL
    ALTER TABLE dbo.tblVaultFamilySettings ADD EscalationJson NVARCHAR(1000) NULL;
IF COL_LENGTH(N'dbo.tblVaultFamilySettings', N'DocumentCategoryConfigJson') IS NULL
    ALTER TABLE dbo.tblVaultFamilySettings ADD DocumentCategoryConfigJson NVARCHAR(4000) NULL;
GO
