using FamilyFirst.Application.DTOs.Admin;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;

namespace FamilyFirst.Application.Services.Interfaces;

public interface IFamilyAdminService
{
    Task<FamilyAdminPanelDto> GetPanelAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken);

    Task<IReadOnlyCollection<ModuleVisibilityDto>> GetModuleVisibilityAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken);

    Task<IReadOnlyCollection<ModuleVisibilityDto>> UpdateModuleVisibilityAsync(
        Guid currentUserId,
        Guid familyId,
        UpdateModuleVisibilityRequest request,
        CancellationToken cancellationToken);

    Task<IReadOnlyCollection<NotificationRuleDto>> GetNotificationRulesAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken);

    Task<NotificationRuleDto> UpdateNotificationRuleAsync(
        Guid currentUserId,
        Guid familyId,
        Guid ruleId,
        UpdateNotificationRuleRequest request,
        CancellationToken cancellationToken);

    Task<IReadOnlyCollection<CustomAttendanceStatusDto>> GetAttendanceStatusesAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken);

    Task<CustomAttendanceStatusDto> CreateAttendanceStatusAsync(
        Guid currentUserId,
        Guid familyId,
        CreateCustomAttendanceStatusRequest request,
        CancellationToken cancellationToken);

    Task<bool> DeleteAttendanceStatusAsync(
        Guid currentUserId,
        Guid familyId,
        Guid statusId,
        CancellationToken cancellationToken);

    // ── Advanced Admin Config ─────────────────────────────────────────

    Task<StorageConfigDto> GetStorageConfigAsync(
        Guid currentUserId, Guid familyId, CancellationToken cancellationToken);

    Task<StorageConfigDto> UpdateStorageConfigAsync(
        Guid currentUserId, Guid familyId,
        UpdateStorageConfigRequest request, CancellationToken cancellationToken);

    // ── Level 2 config: Safe Zone rules (FF-050), Report automation (FF-051), Escalation (FF-052),
    //    Document categories (FF-049). Reads of safe-zone rules and document categories are open to Parent and
    //    FamilyAdmin (the zone editor and the vault use them); everything else is FamilyAdmin only. ──
    Task<SafeZoneRulesDto> GetSafeZoneRulesAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken);
    Task<SafeZoneRulesDto> UpdateSafeZoneRulesAsync(Guid currentUserId, Guid familyId, UpdateSafeZoneRulesRequest request, CancellationToken cancellationToken);
    Task<ReportAutomationDto> GetReportAutomationAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken);
    Task<ReportAutomationDto> UpdateReportAutomationAsync(Guid currentUserId, Guid familyId, UpdateReportAutomationRequest request, CancellationToken cancellationToken);
    Task<EscalationConfigDto> GetEscalationConfigAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken);
    Task<EscalationConfigDto> UpdateEscalationConfigAsync(Guid currentUserId, Guid familyId, UpdateEscalationConfigRequest request, CancellationToken cancellationToken);
    Task<IReadOnlyCollection<DocumentCategoryConfigDto>> GetDocumentCategoryConfigAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken);
    Task<IReadOnlyCollection<DocumentCategoryConfigDto>> UpdateDocumentCategoryConfigAsync(Guid currentUserId, Guid familyId, UpdateDocumentCategoryConfigRequest request, CancellationToken cancellationToken);

    Task<AlertThresholdsDto> GetAlertThresholdsAsync(
        Guid currentUserId, Guid familyId, CancellationToken cancellationToken);

    Task<AlertThresholdsDto> UpdateAlertThresholdsAsync(
        Guid currentUserId, Guid familyId,
        UpdateAlertThresholdsRequest request, CancellationToken cancellationToken);

    Task<EmergencyAccessRulesDto> GetEmergencyAccessRulesAsync(
        Guid currentUserId, Guid familyId, CancellationToken cancellationToken);

    Task<EmergencyAccessRulesDto> UpdateEmergencyAccessRulesAsync(
        Guid currentUserId, Guid familyId,
        UpdateEmergencyAccessRulesRequest request, CancellationToken cancellationToken);

    Task<FinancePrivacyConfigDto> GetFinancePrivacyConfigAsync(
        Guid currentUserId, Guid familyId, CancellationToken cancellationToken);

    Task<FinancePrivacyConfigDto> UpdateFinancePrivacyConfigAsync(
        Guid currentUserId, Guid familyId,
        UpdateFinancePrivacyConfigRequest request, CancellationToken cancellationToken);
}

public interface IFamilyAdminConfigRepository
{
    Task<Family?> GetFamilyByIdAsync(Guid familyId, CancellationToken cancellationToken);

    Task<FamilyMember?> GetActiveFamilyMemberAsync(Guid familyId, Guid userId, CancellationToken cancellationToken);

    Task<IReadOnlyCollection<FamilyMember>> ListActiveFamilyMembersAsync(Guid familyId, CancellationToken cancellationToken);

    Task<IReadOnlyCollection<ModuleVisibilityConfig>> ListModuleVisibilityConfigsAsync(
        Guid familyId,
        CancellationToken cancellationToken);

    Task<ModuleVisibilityConfig?> GetModuleVisibilityConfigAsync(
        Guid familyId,
        UserRole role,
        string moduleName,
        CancellationToken cancellationToken);

    Task AddModuleVisibilityConfigAsync(ModuleVisibilityConfig config, CancellationToken cancellationToken);

    Task UpdateModuleVisibilityConfigAsync(ModuleVisibilityConfig config, CancellationToken cancellationToken);

    Task<IReadOnlyCollection<NotificationRule>> ListNotificationRulesAsync(Guid familyId, CancellationToken cancellationToken);

    Task<NotificationRule?> GetNotificationRuleByIdAsync(Guid familyId, Guid ruleId, CancellationToken cancellationToken);

    Task<NotificationRule?> GetNotificationRuleByKeyAsync(Guid familyId, string ruleKey, CancellationToken cancellationToken);

    Task AddNotificationRuleAsync(NotificationRule rule, CancellationToken cancellationToken);

    Task UpdateNotificationRuleAsync(NotificationRule rule, CancellationToken cancellationToken);

    Task<IReadOnlyCollection<CustomAttendanceStatus>> ListCustomAttendanceStatusesAsync(
        Guid familyId,
        CancellationToken cancellationToken);

    Task<CustomAttendanceStatus?> GetCustomAttendanceStatusByIdAsync(
        Guid familyId,
        Guid statusId,
        CancellationToken cancellationToken);

    Task AddCustomAttendanceStatusAsync(CustomAttendanceStatus status, CancellationToken cancellationToken);

    Task DeleteCustomAttendanceStatusAsync(CustomAttendanceStatus status, CancellationToken cancellationToken);

    Task<FamilyAdminPanelStatsDto> GetFamilyAdminPanelStatsAsync(Guid familyId, DateTime weekStartUtc, DateTime weekEndUtc, CancellationToken cancellationToken);

    Task<IReadOnlyCollection<FamilyAdminPanelMemberDto>> GetFamilyAdminPanelMembersAsync(Guid familyId, DateTime weekStartUtc, DateTime weekEndUtc, CancellationToken cancellationToken);

    // ── Advanced Admin Config ───────────────────────────────────────────────────

    Task<VaultFamilySettings?> GetVaultFamilySettingsAsync(Guid familyId, CancellationToken cancellationToken);

    Task UpsertVaultFamilySettingsAsync(VaultFamilySettings settings, CancellationToken cancellationToken);

    Task UpsertVaultFamilySettingsAsync(VaultFamilySettings settings, AuditLog? auditLog, CancellationToken cancellationToken);
}
