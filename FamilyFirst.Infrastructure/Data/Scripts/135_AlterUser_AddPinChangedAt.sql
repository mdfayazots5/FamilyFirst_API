SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-------------------------------------------------------------------------------------------------------------
-- Created By       : FamilyFirst Delivery (FF-174)
-- Date Created     : 23 Dec 2026
-- Description      : tblUser.PinChangedAt (when the user last changed their own PIN; drives the once-per-24-hours
--                    rule) and the sign-in PIN regex rules (SetPin, VerifyPin) from 4 to 6 digits.
--                    SQL Server copy of PostgreSql/135_UserPinChangedAt.sql. Idempotent. The vault emergency PIN
--                    (UpdateVaultSettings / EmergencyPin) stays 4 digits.
-------------------------------------------------------------------------------------------------------------
IF COL_LENGTH(N'dbo.tblUser', N'PinChangedAt') IS NULL
    ALTER TABLE dbo.tblUser ADD PinChangedAt DATETIME2 NULL;
GO

UPDATE expression
SET RegexPattern = N'\A\d{6}\z'
FROM dbo.tblRegularExpression AS expression
INNER JOIN dbo.tblAPIMethod AS method ON method.APIMethodId = expression.APIMethodId
WHERE method.MethodName IN (N'SetPin', N'VerifyPin')
  AND expression.FieldName = N'Pin'
  AND expression.IsDeleted = 0
  AND expression.RegexPattern <> N'\A\d{6}\z';
GO

UPDATE dbo.tblAPIMethod SET APIURL = N'/api/auth/login' WHERE MethodName = N'VerifyPin' AND IsDeleted = 0;
GO
