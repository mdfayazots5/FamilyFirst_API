SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-------------------------------------------------------------------------------------------------------------
-- Created By       : FamilyFirst Delivery (FF-175)
-- Date Created     : 23 Dec 2026
-- Description      : tblVoiceCall — family voice call log (who called whom, when, how it ended). No audio stored.
--                    SQL Server copy of PostgreSql/136_VoiceCall.sql. Idempotent.
-------------------------------------------------------------------------------------------------------------
IF OBJECT_ID(N'dbo.tblVoiceCall', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.tblVoiceCall
    (
        VoiceCallId         BIGINT IDENTITY(1,1) NOT NULL,
        Id                  UNIQUEIDENTIFIER NOT NULL
                                CONSTRAINT DF_tblVoiceCall_Id DEFAULT (NEWID()),
        CompanyId           INT NOT NULL
                                CONSTRAINT DF_tblVoiceCall_CompanyId DEFAULT (1),
        SiteId              INT NOT NULL
                                CONSTRAINT DF_tblVoiceCall_SiteId DEFAULT (1),
        DepartmentId        INT NULL,

        -- Business columns
        FamilyId            BIGINT NOT NULL,
        CallerUserId        BIGINT NOT NULL,
        CalleeUserId        BIGINT NOT NULL,
        Status              NVARCHAR(16) NOT NULL,
        StartedAt           DATETIME2 NOT NULL,
        AnsweredAt          DATETIME2 NULL,
        EndedAt             DATETIME2 NULL,
        EndReason           NVARCHAR(32) NULL,

        -- Audit columns
        Tag                 NVARCHAR(64) NULL,
        Comments            NVARCHAR(256) NULL,
        DisplayOnWeb        BIT NOT NULL
                                CONSTRAINT DF_tblVoiceCall_DisplayOnWeb DEFAULT (1),
        IsPublished         BIT NOT NULL
                                CONSTRAINT DF_tblVoiceCall_IsPublished DEFAULT (1),
        DatePublished       DATETIME2 NULL,
        PublishedBy         NVARCHAR(128) NULL,
        SortOrder           INT NOT NULL
                                CONSTRAINT DF_tblVoiceCall_SortOrder DEFAULT (0),
        IPAddress           NVARCHAR(64) NOT NULL
                                CONSTRAINT DF_tblVoiceCall_IPAddress DEFAULT (N'127.0.0.1'),
        CreatedBy           NVARCHAR(128) NOT NULL
                                CONSTRAINT DF_tblVoiceCall_CreatedBy DEFAULT (N'Admin'),
        DateCreated         DATETIME2 NOT NULL
                                CONSTRAINT DF_tblVoiceCall_DateCreated DEFAULT (GETDATE()),
        UpdatedBy           NVARCHAR(128) NULL,
        LastUpdated         DATETIME2 NULL,
        DeletedBy           NVARCHAR(128) NULL,
        DateDeleted         DATETIME2 NULL,
        IsDeleted           BIT NOT NULL
                                CONSTRAINT DF_tblVoiceCall_IsDeleted DEFAULT (0),

        CONSTRAINT PK_tblVoiceCall_VoiceCallId PRIMARY KEY (VoiceCallId),
        CONSTRAINT FK_tblVoiceCall_FamilyId_tblFamily_FamilyId
            FOREIGN KEY (FamilyId) REFERENCES dbo.tblFamily (FamilyId),
        CONSTRAINT FK_tblVoiceCall_CallerUserId_tblUser_UserId
            FOREIGN KEY (CallerUserId) REFERENCES dbo.tblUser (UserId),
        CONSTRAINT FK_tblVoiceCall_CalleeUserId_tblUser_UserId
            FOREIGN KEY (CalleeUserId) REFERENCES dbo.tblUser (UserId)
    );

    CREATE UNIQUE INDEX UK_tblVoiceCall_Id ON dbo.tblVoiceCall (Id);
    CREATE INDEX IDX_tblVoiceCall_FamilyId_StartedAt ON dbo.tblVoiceCall (FamilyId, StartedAt) WHERE IsDeleted = 0;
    CREATE INDEX IDX_tblVoiceCall_CalleeUserId_StartedAt ON dbo.tblVoiceCall (CalleeUserId, StartedAt) WHERE IsDeleted = 0;
END;
GO
