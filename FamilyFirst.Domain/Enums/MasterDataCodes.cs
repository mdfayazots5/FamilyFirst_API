namespace FamilyFirst.Domain.Enums;

/// <summary>
/// Matches the MasterDataCode column values registered in tblMasterData.
/// Enum name must EXACTLY match the MasterDataCode string — used via .ToString()
/// when calling uspGetMasterDataByCode and uspGetMasterDataByCodeInternal.
/// </summary>
public enum MasterDataCodes
{
    // ── Table-backed entity lookups ──────────────────────────────────────────
    Family                  = 0,    // tblFamily — used for ResolveFamilyIdAsync
    Role                    = 1,
    Module                  = 2,
    Permission              = 3,
    Plan                    = 4,
    User                    = 5,
    FamilyMember            = 6,
    ChildProfile            = 7,
    TeacherProfile          = 8,
    CustomAttendanceStatus  = 9,
    Reward                  = 10,

    // ── Simple lookup tables (tbl* created in 092_CreateLookupTables.sql) ───
    TaskType                = 11,
    TaskStatus              = 12,
    AttendanceStatus        = 13,
    RewardType              = 14,
    CoinTransactionType     = 15,
    FeedbackRating          = 16,
    CalendarEventType       = 17,
    NotificationType        = 18,
    OTPType                 = 19,

    // ── Vault/Medical/Safety/Finance/Reports lookup tables (111_CreateLookupTables_Level2.sql) ───────────
    // Lookup <Entity>Code values equal the values persisted today by the Vault/Medical/Safety/Finance/Reports entities
    // (DocumentCategory enum names; HealthRecordEventType / SafeZoneType / FinanceCategory constants).
    DocumentCategory        = 20,
    HealthRecordType        = 21,
    SafeZoneType            = 22,
    FinanceCategory         = 23,

    // ── Task pillar and family relationship lookups (PostgreSql/128_LookupTables_FF165.sql, Scripts/128 + 129) ──
    // Codes equal TaskMetadata.AllowedPillarTags and LinkTypeValidator.AllowedLinkTypes.
    PillarTag               = 24,
    FamilyLinkType          = 25,

    // ── Sprint 2 lookups (PostgreSql/130_LookupTables_S2.sql, Scripts/130 + 131); codes equal the values the API accepts ──
    RewardCategory          = 26,
    CalendarVisibility      = 27,
    CalendarReminder        = 28,
    AdminFamilyStatus       = 29,
    CampaignSchedule        = 30,

    // ── Sprint 3 lookups (PostgreSql/132_LookupTables_S3.sql, Scripts/132 + 133) ──
    BloodGroup              = 31,
    AllergyCategory         = 32,
    ChronicCondition        = 33,
    SafetyAlertType         = 34
}
