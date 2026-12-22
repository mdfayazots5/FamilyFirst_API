SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-------------------------------------------------------------------------------------------------------------
-- Created By       : FamilyFirst Delivery (FF-134 / MOB-014 Teacher calendar save returned 403)
-- Date Created     : 22 Dec 2026
-- Description      : Grants Teacher (5) · Calendar (8) · View (1), CreateUpdate (2), Delete (3).
--                    CalendarService.CreateEventAsync allows Parent, FamilyAdmin and Teacher, and the
--                    ProjectOverview role matrix lists Teacher for "Calendar - create event" and
--                    "update / delete event (creator only)", but 082 never granted Teacher any Calendar
--                    permission, so EnsurePermissionAsync returned 403. Creator-only edit/delete stays
--                    enforced in CalendarService.EnsureCanEditAsync. Idempotent.
--                    IPermissionService caches role permissions — restart the API after running.
-- Usage            : sqlcmd -I -b -i 127_SeedTeacherCalendarPermissions.sql
--                    Live (Supabase PostgreSQL), run once in the SQL editor:
--                      INSERT INTO dbo."tblRolePermission"
--                        ("RoleId","ModuleId","PermissionId","IsPublished","DisplayOnWeb","IsDeleted","DateCreated","CreatedBy")
--                      SELECT 5, 8, p, true, true, false, now(), 'System'
--                      FROM unnest(ARRAY[1,2,3]) AS p
--                      WHERE NOT EXISTS (SELECT 1 FROM dbo."tblRolePermission" t
--                                        WHERE t."RoleId" = 5 AND t."ModuleId" = 8 AND t."PermissionId" = p
--                                          AND t."IsDeleted" = false);
-- Input Parameters : NA
-- Output Parameters: NA
-------------------------------------------------------------------------------------------------------------
-- Version   Author           Date           Remarks
-------------------------------------------------------------------------------------------------------------
-- 1.0       FamilyFirst      22 Dec 2026    Creation
-------------------------------------------------------------------------------------------------------------

INSERT INTO dbo.tblRolePermission
    (RoleId, ModuleId, PermissionId, IsPublished, DisplayOnWeb, IsDeleted, DateCreated, CreatedBy)
SELECT 5, 8, source.PermissionId, 1, 1, 0, GETUTCDATE(), N'System'
FROM (VALUES (1), (2), (3)) AS source (PermissionId)
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.tblRolePermission WITH (UPDLOCK, HOLDLOCK)
    WHERE RoleId = 5
      AND ModuleId = 8
      AND PermissionId = source.PermissionId
      AND IsDeleted = 0
);
GO
