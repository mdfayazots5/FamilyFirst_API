namespace FamilyFirst.Application.DTOs.Admin;

// Level 2 Advanced Admin Configuration (Product Document §13), stored as JSON on tblVaultFamilySettings.

// ── AC-05 Safe Zone Rules (FF-050) ────────────────────────────────────────────

/// <param name="DefaultRadiusMetres">Default radius per SafeZoneType code (50–500 m), used when a zone is created.</param>
/// <param name="DefaultLateAlertTime">Default late-arrival alert time (HH:mm), or null for none.</param>
/// <param name="DefaultTrackedMemberIds">Family members tracked by default (FamilyMember ids); empty = every member.</param>
public sealed record SafeZoneRulesDto(
    IReadOnlyDictionary<string, int> DefaultRadiusMetres,
    string? DefaultLateAlertTime,
    IReadOnlyCollection<Guid> DefaultTrackedMemberIds);

public sealed record UpdateSafeZoneRulesRequest(
    IReadOnlyDictionary<string, int>? DefaultRadiusMetres,
    string? DefaultLateAlertTime,
    IReadOnlyCollection<Guid>? DefaultTrackedMemberIds);

// ── AC-07 Report Automation (FF-051) ──────────────────────────────────────────

/// <param name="WeeklyDigestDay">Day the weekly digest is prepared (Monday … Sunday).</param>
/// <param name="WeeklyDigestTime">Local time HH:mm.</param>
/// <param name="MonthlyCutoffDay">Day of month (1–28) the monthly report closes.</param>
/// <param name="DigestModules">Modules included in the digest (Attendance, Tasks, Feedback, Rewards, Calendar, Health, Finance).</param>
/// <param name="AutoShareWhatsApp">Opt-in: offer the digest for sharing to the family WhatsApp group.</param>
public sealed record ReportAutomationDto(
    string WeeklyDigestDay,
    string WeeklyDigestTime,
    int MonthlyCutoffDay,
    IReadOnlyCollection<string> DigestModules,
    bool AutoShareWhatsApp);

public sealed record UpdateReportAutomationRequest(
    string? WeeklyDigestDay,
    string? WeeklyDigestTime,
    int? MonthlyCutoffDay,
    IReadOnlyCollection<string>? DigestModules,
    bool? AutoShareWhatsApp);

// ── Escalation Settings (FF-052) ──────────────────────────────────────────────

/// <param name="WaitMinutes">How long the primary contact has to respond to an urgent alert (5–60) before escalation.</param>
/// <param name="EscalateToMemberIds">Family members (FamilyMember ids) who receive the escalation.</param>
/// <param name="BackupContactPhone">Backup contact outside the app, +91 10-digit mobile.</param>
public sealed record EscalationConfigDto(
    bool Enabled,
    int WaitMinutes,
    IReadOnlyCollection<Guid> EscalateToMemberIds,
    string? BackupContactName,
    string? BackupContactPhone);

public sealed record UpdateEscalationConfigRequest(
    bool? Enabled,
    int? WaitMinutes,
    IReadOnlyCollection<Guid>? EscalateToMemberIds,
    string? BackupContactName,
    string? BackupContactPhone);

// ── AC-03 Document Category Config (FF-049) ───────────────────────────────────

/// <param name="Code">DocumentCategory code (Medical, Identity, School, Financial, Insurance, Legal, Certificates, Other).</param>
/// <param name="DefaultVisibility">DocumentVisibility name used as the default for new documents in this category.</param>
public sealed record DocumentCategoryConfigDto(
    string Code,
    string DisplayName,
    int SortOrder,
    bool IsEnabled,
    bool TrackExpiry,
    int ExpiryLeadDays,
    string DefaultVisibility);

public sealed record UpdateDocumentCategoryConfigRequest(IReadOnlyCollection<DocumentCategoryConfigDto> Categories);
