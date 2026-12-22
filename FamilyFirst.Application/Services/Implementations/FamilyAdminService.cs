using System.Text.Json;
using FamilyFirst.Application.Common.Exceptions;
using FamilyFirst.Application.DTOs.Admin;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;

namespace FamilyFirst.Application.Services.Implementations;

public sealed class FamilyAdminService : IFamilyAdminService
{
    private static readonly JsonSerializerOptions AuditJsonOptions = new(JsonSerializerDefaults.Web);

    private static readonly IReadOnlyDictionary<UserRole, int> RoleLevels = new Dictionary<UserRole, int>
    {
        [UserRole.Elder] = 1,
        [UserRole.Child] = 2,
        [UserRole.Parent] = 3,
        [UserRole.Teacher] = 3,
        [UserRole.FamilyAdmin] = 4,
        [UserRole.SuperAdmin] = 5
    };

    // internal: AdminService uses it for campaign targeting by module (FF-053).
    internal static readonly IReadOnlyCollection<(UserRole Role, string ModuleName, bool IsVisible)> DefaultModuleVisibility =
    [
        (UserRole.FamilyAdmin, "Family", true),
        (UserRole.FamilyAdmin, "Children", true),
        (UserRole.FamilyAdmin, "Attendance", true),
        (UserRole.FamilyAdmin, "Tasks", true),
        (UserRole.FamilyAdmin, "Rewards", true),
        (UserRole.FamilyAdmin, "Feedback", true),
        (UserRole.FamilyAdmin, "Calendar", true),
        (UserRole.FamilyAdmin, "Reports", true),
        (UserRole.FamilyAdmin, "Notifications", true),
        (UserRole.FamilyAdmin, "FamilyAdmin", true),
        (UserRole.Parent, "Family", true),
        (UserRole.Parent, "Children", true),
        (UserRole.Parent, "Attendance", true),
        (UserRole.Parent, "Tasks", true),
        (UserRole.Parent, "Rewards", true),
        (UserRole.Parent, "Feedback", true),
        (UserRole.Parent, "Calendar", true),
        (UserRole.Parent, "Reports", true),
        (UserRole.Parent, "Notifications", true),
        (UserRole.Child, "Children", true),
        (UserRole.Child, "Attendance", true),
        (UserRole.Child, "Tasks", true),
        (UserRole.Child, "Rewards", true),
        (UserRole.Child, "Calendar", true),
        (UserRole.Teacher, "Attendance", true),
        (UserRole.Teacher, "Feedback", true),
        (UserRole.Teacher, "Calendar", true),
        (UserRole.Teacher, "Notifications", true),
        (UserRole.Elder, "Family", true),
        (UserRole.Elder, "Calendar", true),
        (UserRole.Elder, "Notifications", true)
    ];

    private static readonly IReadOnlyCollection<(string RuleKey, bool IsEnabled)> DefaultNotificationRules =
    [
        ("Attendance", true),
        ("Feedback", true),
        ("Task", true),
        ("Reward", true),
        ("Calendar", true),
        ("WeeklyDigest", true)
    ];

    private static readonly IReadOnlyCollection<CustomAttendanceStatusDto> DefaultAttendanceStatuses =
    [
        new CustomAttendanceStatusDto(Guid.Empty, null, AttendanceStatus.Present.ToString(), "#16A34A", 1, true, DateTime.MinValue),
        new CustomAttendanceStatusDto(Guid.Empty, null, AttendanceStatus.Absent.ToString(), "#DC2626", 2, true, DateTime.MinValue),
        new CustomAttendanceStatusDto(Guid.Empty, null, AttendanceStatus.Late.ToString(), "#D97706", 3, true, DateTime.MinValue),
        new CustomAttendanceStatusDto(Guid.Empty, null, AttendanceStatus.LeftEarly.ToString(), "#2563EB", 4, true, DateTime.MinValue)
    ];

    private readonly IAuditLogRepository _auditLogRepository;
    private readonly IFamilyAdminConfigRepository _familyAdminConfigRepository;
    private readonly IApiLogService _apiLogService;
    private readonly IPermissionService _permissionService;
    private readonly IErrorCodeService _errorCodeService;
    private readonly IMasterDataResolver _masterDataResolver;

    public FamilyAdminService(
        IFamilyAdminConfigRepository familyAdminConfigRepository,
        IAuditLogRepository auditLogRepository,
        IApiLogService apiLogService,
        IPermissionService permissionService,
        IErrorCodeService errorCodeService,
        IMasterDataResolver masterDataResolver)
    {
        _familyAdminConfigRepository = familyAdminConfigRepository;
        _auditLogRepository = auditLogRepository;
        _apiLogService = apiLogService;
        _permissionService = permissionService;
        _errorCodeService = errorCodeService;
        _masterDataResolver = masterDataResolver;
    }

    public async Task<FamilyAdminPanelDto> GetPanelAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken)
    {
        _ = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        var family = await _familyAdminConfigRepository.GetFamilyByIdAsync(familyId, cancellationToken)
            ?? throw new NotFoundException(await GetMessageAsync(FamilyFirstErrorCode.Family_Not_Found, cancellationToken));
        var (weekStartUtc, weekEndUtc) = ResolveCurrentWeekRangeUtc();
        var members = await _familyAdminConfigRepository.GetFamilyAdminPanelMembersAsync(
            familyId,
            weekStartUtc,
            weekEndUtc,
            cancellationToken);
        var stats = await _familyAdminConfigRepository.GetFamilyAdminPanelStatsAsync(
            familyId,
            weekStartUtc,
            weekEndUtc,
            cancellationToken);

        var response = new FamilyAdminPanelDto(family.Id, family.FamilyName, members, stats);
        LogApiCall(nameof(GetPanelAsync), new { currentUserId, familyId }, new { response.FamilyId, MemberCount = response.Members.Count });
        return response;
    }

    public async Task<IReadOnlyCollection<ModuleVisibilityDto>> GetModuleVisibilityAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken)
    {
        await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        var configs = await _familyAdminConfigRepository.ListModuleVisibilityConfigsAsync(familyId, cancellationToken);
        var response = BuildEffectiveModuleVisibility(configs);
        LogApiCall(nameof(GetModuleVisibilityAsync), new { currentUserId, familyId }, new { Count = response.Count });
        return response;
    }

    public async Task<IReadOnlyCollection<ModuleVisibilityDto>> UpdateModuleVisibilityAsync(
        Guid currentUserId,
        Guid familyId,
        UpdateModuleVisibilityRequest request,
        CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        await EnsurePermissionAsync(adminMember.Role, FamilyFirstPermission.CreateUpdate, cancellationToken);

        foreach (var item in request.Items)
        {
            if (item.Role == UserRole.SuperAdmin || RoleLevels[item.Role] > RoleLevels[UserRole.FamilyAdmin])
            {
                throw new ForbiddenAccessException(await GetMessageAsync(FamilyFirstErrorCode.Permission_Denied, cancellationToken));
            }

            var existingConfig = await _familyAdminConfigRepository.GetModuleVisibilityConfigAsync(
                familyId,
                item.Role,
                item.ModuleName,
                cancellationToken);

            if (existingConfig is null)
            {
                var familyMember = await _familyAdminConfigRepository.GetActiveFamilyMemberAsync(familyId, currentUserId, cancellationToken);
                existingConfig = new ModuleVisibilityConfig
                {
                    FamilyId = familyMember?.FamilyId,
                    RoleId = (int)item.Role,
                    ModuleName = item.ModuleName.Trim(),
                    IsVisible = item.IsVisible,
                    LastUpdated = DateTime.UtcNow
                };

                await _familyAdminConfigRepository.AddModuleVisibilityConfigAsync(existingConfig, cancellationToken);
            }
            else
            {
                var oldValues = JsonSerializer.Serialize(existingConfig, AuditJsonOptions);
                existingConfig.IsVisible = item.IsVisible;
                existingConfig.LastUpdated = DateTime.UtcNow;
                await _familyAdminConfigRepository.UpdateModuleVisibilityConfigAsync(existingConfig, cancellationToken);
                await WriteAuditLogAsync(
                    currentUserId,
                    familyId,
                    "ModuleVisibilityUpdated",
                    nameof(ModuleVisibilityConfig),
                    existingConfig.InternalId.ToString(),
                    oldValues,
                    JsonSerializer.Serialize(existingConfig, AuditJsonOptions),
                    cancellationToken);
            }
        }

        var response = await GetModuleVisibilityAsync(currentUserId, familyId, cancellationToken);
        LogApiCall(nameof(UpdateModuleVisibilityAsync), new { currentUserId, familyId, Count = request.Items.Count }, new { Count = response.Count });
        return response;
    }

    public async Task<IReadOnlyCollection<NotificationRuleDto>> GetNotificationRulesAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken)
    {
        await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        var rules = (await _familyAdminConfigRepository.ListNotificationRulesAsync(familyId, cancellationToken)).ToList();

        foreach (var defaultRule in DefaultNotificationRules.Where(defaultRule =>
                     rules.All(rule => !string.Equals(rule.RuleKey, defaultRule.RuleKey, StringComparison.OrdinalIgnoreCase))))
        {
            var familyMemberForRule = await _familyAdminConfigRepository.GetActiveFamilyMemberAsync(familyId, currentUserId, cancellationToken);
            var rule = new NotificationRule
            {
                FamilyId = familyMemberForRule?.FamilyId ?? 0L,
                RuleKey = defaultRule.RuleKey,
                IsEnabled = defaultRule.IsEnabled
            };

            await _familyAdminConfigRepository.AddNotificationRuleAsync(rule, cancellationToken);
            rules.Add(rule);
        }

        var response = BuildEffectiveNotificationRules(familyId, rules);
        LogApiCall(nameof(GetNotificationRulesAsync), new { currentUserId, familyId }, new { Count = response.Count });
        return response;
    }

    public async Task<NotificationRuleDto> UpdateNotificationRuleAsync(
        Guid currentUserId,
        Guid familyId,
        Guid ruleId,
        UpdateNotificationRuleRequest request,
        CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        await EnsurePermissionAsync(adminMember.Role, FamilyFirstPermission.CreateUpdate, cancellationToken);
        var rule = await _familyAdminConfigRepository.GetNotificationRuleByIdAsync(familyId, ruleId, cancellationToken)
            ?? throw new NotFoundException(await GetMessageAsync(FamilyFirstErrorCode.Not_Found, cancellationToken));
        var oldValues = JsonSerializer.Serialize(rule, AuditJsonOptions);
        rule.IsEnabled = request.IsEnabled;
        rule.PriorityOverride = request.PriorityOverride;
        rule.DeliveryDelayMinutes = request.DeliveryDelayMinutes;
        rule.LastUpdated = DateTime.UtcNow;
        await _familyAdminConfigRepository.UpdateNotificationRuleAsync(rule, cancellationToken);
        await WriteAuditLogAsync(
            currentUserId,
            familyId,
            "NotificationRuleUpdated",
            nameof(NotificationRule),
            rule.InternalId.ToString(),
            oldValues,
            JsonSerializer.Serialize(rule, AuditJsonOptions),
            cancellationToken);

        var response = ToNotificationRuleDto(rule);
        LogApiCall(nameof(UpdateNotificationRuleAsync), new { currentUserId, familyId, ruleId }, new { response.RuleId, response.IsEnabled });
        return response;
    }

    public async Task<IReadOnlyCollection<CustomAttendanceStatusDto>> GetAttendanceStatusesAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken)
    {
        await EnsureFamilyMemberAsync(currentUserId, familyId, cancellationToken);
        var customStatuses = await _familyAdminConfigRepository.ListCustomAttendanceStatusesAsync(familyId, cancellationToken);

        var response = DefaultAttendanceStatuses
            .Concat(customStatuses.Select(status => new CustomAttendanceStatusDto(
                status.Id,
                status.Family?.Id,
                status.StatusName,
                status.ColorHex,
                0, // SortOrder removed from entity — use 0 as placeholder
                false,
                status.DateCreated)))
            .OrderBy(status => status.SortOrder)
            .ToArray();
        LogApiCall(nameof(GetAttendanceStatusesAsync), new { currentUserId, familyId }, new { Count = response.Length });
        return response;
    }

    public async Task<CustomAttendanceStatusDto> CreateAttendanceStatusAsync(
        Guid currentUserId,
        Guid familyId,
        CreateCustomAttendanceStatusRequest request,
        CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        await EnsurePermissionAsync(adminMember.Role, FamilyFirstPermission.CreateUpdate, cancellationToken);
        var existingStatuses = await _familyAdminConfigRepository.ListCustomAttendanceStatusesAsync(familyId, cancellationToken);

        if (existingStatuses.Count >= 5)
        {
            throw new ValidationException(
                new Dictionary<string, string[]>
                {
                    ["AttendanceStatuses"] = ["A family can have at most 5 custom attendance statuses."]
                });
        }

        var familyMemberForStatus = await _familyAdminConfigRepository.GetActiveFamilyMemberAsync(familyId, currentUserId, cancellationToken);
        var status = new CustomAttendanceStatus
        {
            FamilyId = familyMemberForStatus?.FamilyId ?? 0L,
            StatusName = request.StatusName.Trim(),
            ColorHex = request.ColorHex.Trim()
        };
        await _familyAdminConfigRepository.AddCustomAttendanceStatusAsync(status, cancellationToken);
        await WriteAuditLogAsync(
            currentUserId,
            familyId,
            "AttendanceStatusCreated",
            nameof(CustomAttendanceStatus),
            status.Id.ToString(),
            null,
            JsonSerializer.Serialize(status, AuditJsonOptions),
            cancellationToken);

        var response = new CustomAttendanceStatusDto(
            status.Id,
            status.Family?.Id,
            status.StatusName,
            status.ColorHex,
            0, // SortOrder removed from entity
            false,
            status.DateCreated);
        LogApiCall(nameof(CreateAttendanceStatusAsync), new { currentUserId, familyId, request.StatusName }, new { response.StatusId });
        return response;
    }

    public async Task<bool> DeleteAttendanceStatusAsync(
        Guid currentUserId,
        Guid familyId,
        Guid statusId,
        CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        await EnsurePermissionAsync(adminMember.Role, FamilyFirstPermission.Delete, cancellationToken);
        var status = await _familyAdminConfigRepository.GetCustomAttendanceStatusByIdAsync(familyId, statusId, cancellationToken)
            ?? throw new NotFoundException(await GetMessageAsync(FamilyFirstErrorCode.Not_Found, cancellationToken));
        var oldValues = JsonSerializer.Serialize(status, AuditJsonOptions);
        await _familyAdminConfigRepository.DeleteCustomAttendanceStatusAsync(status, cancellationToken);
        await WriteAuditLogAsync(
            currentUserId,
            familyId,
            "AttendanceStatusDeleted",
            nameof(CustomAttendanceStatus),
            status.Id.ToString(),
            oldValues,
            null,
            cancellationToken);

        LogApiCall(nameof(DeleteAttendanceStatusAsync), new { currentUserId, familyId, statusId }, new { Success = true });
        return true;
    }

    private async Task<FamilyMember> EnsureFamilyAdminAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken)
    {
        if (currentUserId == Guid.Empty)
        {
            throw new UnauthorizedAccessException(await GetMessageAsync(FamilyFirstErrorCode.Invalid_Token, cancellationToken));
        }

        await EnsureFamilyGuidValidAsync(familyId, cancellationToken);

        var member = await _familyAdminConfigRepository.GetActiveFamilyMemberAsync(familyId, currentUserId, cancellationToken)
            ?? throw new ForbiddenAccessException(await GetMessageAsync(FamilyFirstErrorCode.Permission_Denied, cancellationToken));

        if (member.Role != UserRole.FamilyAdmin)
        {
            throw new ForbiddenAccessException(await GetMessageAsync(FamilyFirstErrorCode.Permission_Denied, cancellationToken));
        }

        return member;
    }

    private async Task EnsureFamilyMemberAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken)
    {
        if (currentUserId == Guid.Empty)
        {
            throw new UnauthorizedAccessException(await GetMessageAsync(FamilyFirstErrorCode.Invalid_Token, cancellationToken));
        }

        await EnsureFamilyGuidValidAsync(familyId, cancellationToken);

        _ = await _familyAdminConfigRepository.GetActiveFamilyMemberAsync(familyId, currentUserId, cancellationToken)
            ?? throw new ForbiddenAccessException(await GetMessageAsync(FamilyFirstErrorCode.Permission_Denied, cancellationToken));
    }

    private static IReadOnlyCollection<ModuleVisibilityDto> BuildEffectiveModuleVisibility(
        IReadOnlyCollection<ModuleVisibilityConfig> configs)
    {
        var familyConfigs = configs
            .Where(config => config.FamilyId.HasValue)
            .ToDictionary(
                config => $"{config.RoleId}:{config.ModuleName}",
                config => config,
                StringComparer.OrdinalIgnoreCase);
        var defaultConfigs = configs
            .Where(config => !config.FamilyId.HasValue)
            .ToDictionary(
                config => $"{config.RoleId}:{config.ModuleName}",
                config => config,
                StringComparer.OrdinalIgnoreCase);

        return DefaultModuleVisibility
            .Select(defaultItem =>
            {
                var key = $"{(int)defaultItem.Role}:{defaultItem.ModuleName}";

                if (familyConfigs.TryGetValue(key, out var familyConfig))
                {
                    return new ModuleVisibilityDto(
                        familyConfig.Id,
                        defaultItem.Role,
                        familyConfig.ModuleName,
                        familyConfig.IsVisible,
                        false,
                        familyConfig.LastUpdated ?? DateTime.MinValue);
                }

                if (defaultConfigs.TryGetValue(key, out var defaultConfig))
                {
                    return new ModuleVisibilityDto(
                        defaultConfig.Id,
                        defaultItem.Role,
                        defaultConfig.ModuleName,
                        defaultConfig.IsVisible,
                        true,
                        defaultConfig.LastUpdated ?? DateTime.MinValue);
                }

                return new ModuleVisibilityDto(
                    null,
                    defaultItem.Role,
                    defaultItem.ModuleName,
                    defaultItem.IsVisible,
                    true,
                    DateTime.MinValue);
            })
            .OrderBy(item => item.Role)
            .ThenBy(item => item.ModuleName)
            .ToArray();
    }

    private static IReadOnlyCollection<NotificationRuleDto> BuildEffectiveNotificationRules(
        Guid familyId,
        IReadOnlyCollection<NotificationRule> rules)
    {
        var ruleLookup = rules.ToDictionary(rule => rule.RuleKey, StringComparer.OrdinalIgnoreCase);

        return DefaultNotificationRules
            .Select(defaultRule =>
            {
                if (ruleLookup.TryGetValue(defaultRule.RuleKey, out var rule))
                {
                    return ToNotificationRuleDto(rule);
                }

                return new NotificationRuleDto(Guid.Empty, familyId, defaultRule.RuleKey, defaultRule.IsEnabled, null, null, DateTime.MinValue);
            })
            .ToArray();
    }

    private static NotificationRuleDto ToNotificationRuleDto(NotificationRule rule)
    {
        return new NotificationRuleDto(
            rule.Id,
            rule.Family?.Id ?? Guid.Empty,
            rule.RuleKey,
            rule.IsEnabled,
            rule.PriorityOverride,
            rule.DeliveryDelayMinutes,
            rule.LastUpdated ?? DateTime.MinValue);
    }

    private static (DateTime WeekStartUtc, DateTime WeekEndUtc) ResolveCurrentWeekRangeUtc()
    {
        var utcNow = DateTime.UtcNow;
        var offset = ((int)utcNow.DayOfWeek + 6) % 7;
        var weekStart = utcNow.Date.AddDays(-offset);

        return (weekStart, weekStart.AddDays(7));
    }

    // ── Advanced Admin Config ──────────────────────────────────────────────────

    public async Task<StorageConfigDto> GetStorageConfigAsync(
        Guid currentUserId, Guid familyId, CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        var settings = await GetVaultSettingsOrDefaultsAsync(familyId, adminMember.FamilyId, cancellationToken);

        var routing = DeserializeHybridRouting(settings.HybridRoutingJson);

        return new StorageConfigDto(
            settings.StorageMode,
            false,                      // GoogleDriveConnected — OAuth state not persisted in MVP
            null, null,
            settings.StorageQuotaAlertThresholdPct,
            settings.OfflineCacheSizeMb,
            0L, ResolveQuotaBytes(familyId),
            routing);
    }

    public async Task<StorageConfigDto> UpdateStorageConfigAsync(
        Guid currentUserId, Guid familyId,
        UpdateStorageConfigRequest request, CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        await EnsurePermissionAsync(adminMember.Role, FamilyFirstPermission.CreateUpdate, cancellationToken);

        if (!new[] { "AppManaged", "GoogleDrive", "Hybrid" }.Contains(request.StorageMode))
            throw new ValidationException(new Dictionary<string, string[]>
                { ["StorageMode"] = ["StorageMode must be AppManaged, GoogleDrive, or Hybrid."] });

        var settings = await GetVaultSettingsOrDefaultsAsync(familyId, adminMember.FamilyId, cancellationToken);
        var oldValues = SerializeStorageSettings(settings);
        settings.StorageMode = request.StorageMode;
        if (request.StorageQuotaAlertThresholdPct.HasValue) settings.StorageQuotaAlertThresholdPct = request.StorageQuotaAlertThresholdPct.Value;
        if (request.OfflineCacheSizeMb.HasValue)            settings.OfflineCacheSizeMb = request.OfflineCacheSizeMb.Value;
        if (request.HybridRouting is { Count: > 0 })
            settings.HybridRoutingJson = JsonSerializer.Serialize(request.HybridRouting);

        var auditLog = new AuditLog
        {
            UserId = adminMember.UserId,
            FamilyId = adminMember.FamilyId,
            Action = "StorageConfigUpdated",
            EntityType = nameof(VaultFamilySettings),
            EntityId = familyId.ToString(),
            OldValues = oldValues,
            NewValues = SerializeStorageSettings(settings),
        };
        await _familyAdminConfigRepository.UpsertVaultFamilySettingsAsync(settings, auditLog, cancellationToken);

        return await GetStorageConfigAsync(currentUserId, familyId, cancellationToken);
    }

    public async Task<AlertThresholdsDto> GetAlertThresholdsAsync(
        Guid currentUserId, Guid familyId, CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, adminMember.FamilyId, cancellationToken);

        return new AlertThresholdsDto(
            s.FinanceLargeTransactionThreshold,
            s.DocExpiryLeadDaysDefault,
            s.DocExpiryLeadDaysIdentity,
            s.DocExpiryLeadDaysMedical,
            s.DocExpiryLeadDaysInsurance,
            s.LateArrivalToleranceMinutes,
            s.LocationStaleThresholdMinutes);
    }

    public async Task<AlertThresholdsDto> UpdateAlertThresholdsAsync(
        Guid currentUserId, Guid familyId,
        UpdateAlertThresholdsRequest request, CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        await EnsurePermissionAsync(adminMember.Role, FamilyFirstPermission.CreateUpdate, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, adminMember.FamilyId, cancellationToken);

        if (request.FinanceLargeTransactionThreshold.HasValue)  s.FinanceLargeTransactionThreshold = request.FinanceLargeTransactionThreshold.Value;
        if (request.DocumentExpiryLeadDaysDefault.HasValue)     s.DocExpiryLeadDaysDefault = request.DocumentExpiryLeadDaysDefault.Value;
        if (request.DocumentExpiryLeadDaysIdentity.HasValue)    s.DocExpiryLeadDaysIdentity = request.DocumentExpiryLeadDaysIdentity.Value;
        if (request.DocumentExpiryLeadDaysMedical.HasValue)     s.DocExpiryLeadDaysMedical = request.DocumentExpiryLeadDaysMedical.Value;
        if (request.DocumentExpiryLeadDaysInsurance.HasValue)   s.DocExpiryLeadDaysInsurance = request.DocumentExpiryLeadDaysInsurance.Value;
        if (request.LateArrivalToleranceMinutes.HasValue)       s.LateArrivalToleranceMinutes = request.LateArrivalToleranceMinutes.Value;
        if (request.LocationStaleThresholdMinutes.HasValue)     s.LocationStaleThresholdMinutes = request.LocationStaleThresholdMinutes.Value;

        await _familyAdminConfigRepository.UpsertVaultFamilySettingsAsync(s, cancellationToken);
        await WriteAuditLogAsync(currentUserId, familyId, "AlertThresholdsUpdated", "VaultFamilySettings",
            familyId.ToString(), null, null, cancellationToken);

        return await GetAlertThresholdsAsync(currentUserId, familyId, cancellationToken);
    }

    public async Task<EmergencyAccessRulesDto> GetEmergencyAccessRulesAsync(
        Guid currentUserId, Guid familyId, CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, adminMember.FamilyId, cancellationToken);
        var contacts = DeserializeContacts(s.EmergencyContactsJson);

        return new EmergencyAccessRulesDto(
            s.EmergencyAccessMode.ToString(),
            s.EmergencyLinkExpiryHours,
            contacts);
    }

    public async Task<EmergencyAccessRulesDto> UpdateEmergencyAccessRulesAsync(
        Guid currentUserId, Guid familyId,
        UpdateEmergencyAccessRulesRequest request, CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        await EnsurePermissionAsync(adminMember.Role, FamilyFirstPermission.CreateUpdate, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, adminMember.FamilyId, cancellationToken);

        if (request.AccessMode is not null &&
            Enum.TryParse<EmergencyAccessMode>(request.AccessMode, out var mode))
            s.EmergencyAccessMode = mode;

        if (request.EmergencyLinkExpiryHours.HasValue)
        {
            var expiry = request.EmergencyLinkExpiryHours.Value;
            if (expiry is < 1 or > 168)
                throw new ValidationException(new Dictionary<string, string[]>
                    { ["EmergencyLinkExpiryHours"] = ["Must be between 1 and 168 hours (7 days)."] });
            s.EmergencyLinkExpiryHours = expiry;
        }

        if (request.EmergencyContacts is not null)
        {
            if (request.EmergencyContacts.Count > 3)
                throw new ValidationException(new Dictionary<string, string[]>
                    { ["EmergencyContacts"] = ["Maximum 3 emergency contacts allowed."] });
            s.EmergencyContactsJson = JsonSerializer.Serialize(request.EmergencyContacts);
        }

        await _familyAdminConfigRepository.UpsertVaultFamilySettingsAsync(s, cancellationToken);
        await WriteAuditLogAsync(currentUserId, familyId, "EmergencyConfigUpdated", "VaultFamilySettings",
            familyId.ToString(), null, null, cancellationToken);

        return await GetEmergencyAccessRulesAsync(currentUserId, familyId, cancellationToken);
    }

    public async Task<FinancePrivacyConfigDto> GetFinancePrivacyConfigAsync(
        Guid currentUserId, Guid familyId, CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, adminMember.FamilyId, cancellationToken);

        return new FinancePrivacyConfigDto(
            s.DefaultAdultEarningMemberTier,
            s.DefaultIndependentMemberTier,
            s.ConsentReminderIntervalDays,
            s.AutoExcludeSalaryCredits);
    }

    public async Task<FinancePrivacyConfigDto> UpdateFinancePrivacyConfigAsync(
        Guid currentUserId, Guid familyId,
        UpdateFinancePrivacyConfigRequest request, CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        await EnsurePermissionAsync(adminMember.Role, FamilyFirstPermission.CreateUpdate, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, adminMember.FamilyId, cancellationToken);

        if (request.DefaultAdultEarningMemberTier.HasValue)
        {
            if (request.DefaultAdultEarningMemberTier.Value is < 1 or > 3)
                throw new ValidationException(new Dictionary<string, string[]>
                    { ["DefaultAdultEarningMemberTier"] = ["PrivacyTier must be 1, 2, or 3."] });
            s.DefaultAdultEarningMemberTier = request.DefaultAdultEarningMemberTier.Value;
        }
        if (request.DefaultIndependentMemberTier.HasValue)
        {
            if (request.DefaultIndependentMemberTier.Value is < 1 or > 3)
                throw new ValidationException(new Dictionary<string, string[]>
                    { ["DefaultIndependentMemberTier"] = ["PrivacyTier must be 1, 2, or 3."] });
            s.DefaultIndependentMemberTier = request.DefaultIndependentMemberTier.Value;
        }
        if (request.ConsentReminderIntervalDays.HasValue) s.ConsentReminderIntervalDays = request.ConsentReminderIntervalDays.Value;
        if (request.AutoExcludeSalaryCredits.HasValue)    s.AutoExcludeSalaryCredits = request.AutoExcludeSalaryCredits.Value;

        await _familyAdminConfigRepository.UpsertVaultFamilySettingsAsync(s, cancellationToken);
        await WriteAuditLogAsync(currentUserId, familyId, "FinancePrivacyConfigUpdated", "VaultFamilySettings",
            familyId.ToString(), null, null, cancellationToken);

        return await GetFinancePrivacyConfigAsync(currentUserId, familyId, cancellationToken);
    }

    // ── Level 2 config (FF-049 / FF-050 / FF-051 / FF-052) ───────────────────────────────────────────────────────

    private static readonly string[] WeekDays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];
    private static readonly string[] DigestModuleCodes = ["Attendance", "Tasks", "Feedback", "Rewards", "Calendar", "Health", "Finance"];
    private static readonly System.Text.RegularExpressions.Regex TimeOfDay = new(@"\A([01]\d|2[0-3]):[0-5]\d\z");
    private static readonly System.Text.RegularExpressions.Regex IndianMobile = new(@"\A\+91[6-9]\d{9}\z");

    private static SafeZoneRulesDto DefaultSafeZoneRules() => new(
        SafeZoneType.All.ToDictionary(type => type, type => type is SafeZoneType.School or SafeZoneType.Workplace ? 200 : type == SafeZoneType.Tuition ? 100 : 150),
        null, Array.Empty<Guid>());

    private static ReportAutomationDto DefaultReportAutomation() =>
        new("Sunday", "18:00", 1, ["Attendance", "Tasks", "Feedback", "Rewards", "Calendar"], false);

    private static EscalationConfigDto DefaultEscalation() => new(false, 10, Array.Empty<Guid>(), null, null);

    private static IReadOnlyCollection<DocumentCategoryConfigDto> DefaultDocumentCategories(VaultFamilySettings s) =>
        Enum.GetValues<DocumentCategory>().Select(category => new DocumentCategoryConfigDto(
            category.ToString(), category.ToString(), (int)category, true,
            category is DocumentCategory.Identity or DocumentCategory.Medical or DocumentCategory.Insurance or DocumentCategory.Financial or DocumentCategory.Legal,
            category switch
            {
                DocumentCategory.Identity => s.DocExpiryLeadDaysIdentity,
                DocumentCategory.Medical => s.DocExpiryLeadDaysMedical,
                DocumentCategory.Insurance => s.DocExpiryLeadDaysInsurance,
                _ => s.DocExpiryLeadDaysDefault,
            },
            DocumentVisibility.ParentsOnly.ToString())).ToArray();

    private static T ReadJson<T>(string? json, T fallback)
    {
        if (string.IsNullOrWhiteSpace(json)) return fallback;
        try { return JsonSerializer.Deserialize<T>(json) ?? fallback; }
        catch (JsonException) { return fallback; }
    }

    private static ValidationException Invalid(string field, string message) =>
        new(new Dictionary<string, string[]> { [field] = [message] });

    /// <summary>Parent or FamilyAdmin of the family (read access to rules the zone editor and vault use).</summary>
    private async Task<FamilyMember> EnsureGuardianAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken)
    {
        var member = await _familyAdminConfigRepository.GetActiveFamilyMemberAsync(familyId, currentUserId, cancellationToken)
            ?? throw new ForbiddenAccessException(await GetMessageAsync(FamilyFirstErrorCode.Permission_Denied, cancellationToken));
        if (member.Role is not UserRole.Parent and not UserRole.FamilyAdmin)
            throw new ForbiddenAccessException(await GetMessageAsync(FamilyFirstErrorCode.Permission_Denied, cancellationToken));
        return member;
    }

    private async Task EnsureMembersInFamilyAsync(Guid familyId, IReadOnlyCollection<Guid> memberIds, string field, CancellationToken cancellationToken)
    {
        if (memberIds.Count == 0) return;
        var members = (await _familyAdminConfigRepository.ListActiveFamilyMembersAsync(familyId, cancellationToken)).Select(m => m.Id).ToHashSet();
        if (memberIds.Any(id => !members.Contains(id))) throw Invalid(field, "Every member must be an active member of this family.");
    }

    private async Task<VaultFamilySettings> SaveConfigAsync(Guid currentUserId, Guid familyId, string action, Action<VaultFamilySettings> apply, CancellationToken cancellationToken)
    {
        var adminMember = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        await EnsurePermissionAsync(adminMember.Role, FamilyFirstPermission.CreateUpdate, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, adminMember.FamilyId, cancellationToken);
        apply(s);
        await _familyAdminConfigRepository.UpsertVaultFamilySettingsAsync(s, cancellationToken);
        await WriteAuditLogAsync(currentUserId, familyId, action, "VaultFamilySettings", familyId.ToString(), null, null, cancellationToken);
        return s;
    }

    public async Task<SafeZoneRulesDto> GetSafeZoneRulesAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken)
    {
        var member = await EnsureGuardianAsync(currentUserId, familyId, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, member.FamilyId, cancellationToken);
        var defaults = DefaultSafeZoneRules();
        var stored = ReadJson(s.SafeZoneRulesJson, defaults);
        // Every zone type has a radius even if the stored rules predate a type.
        var radius = defaults.DefaultRadiusMetres.ToDictionary(kv => kv.Key, kv => stored.DefaultRadiusMetres.TryGetValue(kv.Key, out var r) ? r : kv.Value);
        return stored with { DefaultRadiusMetres = radius, DefaultTrackedMemberIds = stored.DefaultTrackedMemberIds ?? Array.Empty<Guid>() };
    }

    public async Task<SafeZoneRulesDto> UpdateSafeZoneRulesAsync(Guid currentUserId, Guid familyId, UpdateSafeZoneRulesRequest request, CancellationToken cancellationToken)
    {
        var current = await GetSafeZoneRulesAsync(currentUserId, familyId, cancellationToken);
        var radius = new Dictionary<string, int>(current.DefaultRadiusMetres);
        foreach (var (type, metres) in request.DefaultRadiusMetres ?? new Dictionary<string, int>())
        {
            if (!SafeZoneType.All.Contains(type)) throw Invalid(nameof(request.DefaultRadiusMetres), $"Unknown zone type '{type}'.");
            if (metres is < 50 or > 500) throw Invalid(nameof(request.DefaultRadiusMetres), "Radius must be between 50 and 500 metres.");
            radius[type] = metres;
        }
        var lateTime = request.DefaultLateAlertTime is null ? current.DefaultLateAlertTime
            : request.DefaultLateAlertTime.Length == 0 ? null : request.DefaultLateAlertTime;
        if (lateTime is not null && !TimeOfDay.IsMatch(lateTime)) throw Invalid(nameof(request.DefaultLateAlertTime), "Use a time like 08:15.");
        var tracked = request.DefaultTrackedMemberIds ?? current.DefaultTrackedMemberIds;
        await EnsureMembersInFamilyAsync(familyId, tracked, nameof(request.DefaultTrackedMemberIds), cancellationToken);

        var next = new SafeZoneRulesDto(radius, lateTime, tracked.Distinct().ToArray());
        await SaveConfigAsync(currentUserId, familyId, "SafeZoneRulesUpdated", s => s.SafeZoneRulesJson = JsonSerializer.Serialize(next), cancellationToken);
        return next;
    }

    public async Task<ReportAutomationDto> GetReportAutomationAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken)
    {
        var admin = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, admin.FamilyId, cancellationToken);
        return ReadJson(s.ReportAutomationJson, DefaultReportAutomation());
    }

    public async Task<ReportAutomationDto> UpdateReportAutomationAsync(Guid currentUserId, Guid familyId, UpdateReportAutomationRequest request, CancellationToken cancellationToken)
    {
        var current = await GetReportAutomationAsync(currentUserId, familyId, cancellationToken);
        var day = request.WeeklyDigestDay ?? current.WeeklyDigestDay;
        if (!WeekDays.Contains(day)) throw Invalid(nameof(request.WeeklyDigestDay), "Choose a day from Monday to Sunday.");
        var time = request.WeeklyDigestTime ?? current.WeeklyDigestTime;
        if (!TimeOfDay.IsMatch(time)) throw Invalid(nameof(request.WeeklyDigestTime), "Use a time like 18:00.");
        var cutoff = request.MonthlyCutoffDay ?? current.MonthlyCutoffDay;
        if (cutoff is < 1 or > 28) throw Invalid(nameof(request.MonthlyCutoffDay), "Cut-off day must be between 1 and 28.");
        var modules = request.DigestModules ?? current.DigestModules;
        if (modules.Count == 0 || modules.Any(m => !DigestModuleCodes.Contains(m)))
            throw Invalid(nameof(request.DigestModules), "Choose at least one module from the list.");

        var next = new ReportAutomationDto(day, time, cutoff, modules.Distinct().ToArray(), request.AutoShareWhatsApp ?? current.AutoShareWhatsApp);
        await SaveConfigAsync(currentUserId, familyId, "ReportAutomationUpdated", s => s.ReportAutomationJson = JsonSerializer.Serialize(next), cancellationToken);
        return next;
    }

    public async Task<EscalationConfigDto> GetEscalationConfigAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken)
    {
        var admin = await EnsureFamilyAdminAsync(currentUserId, familyId, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, admin.FamilyId, cancellationToken);
        var stored = ReadJson(s.EscalationJson, DefaultEscalation());
        return stored with { EscalateToMemberIds = stored.EscalateToMemberIds ?? Array.Empty<Guid>() };
    }

    public async Task<EscalationConfigDto> UpdateEscalationConfigAsync(Guid currentUserId, Guid familyId, UpdateEscalationConfigRequest request, CancellationToken cancellationToken)
    {
        var current = await GetEscalationConfigAsync(currentUserId, familyId, cancellationToken);
        var wait = request.WaitMinutes ?? current.WaitMinutes;
        if (wait is < 5 or > 60) throw Invalid(nameof(request.WaitMinutes), "Wait time must be between 5 and 60 minutes.");
        var members = request.EscalateToMemberIds ?? current.EscalateToMemberIds;
        await EnsureMembersInFamilyAsync(familyId, members, nameof(request.EscalateToMemberIds), cancellationToken);
        var name = request.BackupContactName is null ? current.BackupContactName : NullIfBlank(request.BackupContactName);
        var phone = request.BackupContactPhone is null ? current.BackupContactPhone : NullIfBlank(request.BackupContactPhone);
        if (phone is not null && !IndianMobile.IsMatch(phone)) throw Invalid(nameof(request.BackupContactPhone), "Use a +91 10-digit mobile number.");
        if (name is { Length: > 100 }) throw Invalid(nameof(request.BackupContactName), "Name is too long.");
        var enabled = request.Enabled ?? current.Enabled;
        if (enabled && members.Count == 0 && phone is null)
            throw Invalid(nameof(request.EscalateToMemberIds), "Choose at least one member or a backup contact to escalate to.");

        var next = new EscalationConfigDto(enabled, wait, members.Distinct().ToArray(), name, phone);
        await SaveConfigAsync(currentUserId, familyId, "EscalationConfigUpdated", s => s.EscalationJson = JsonSerializer.Serialize(next), cancellationToken);
        return next;
    }

    public async Task<IReadOnlyCollection<DocumentCategoryConfigDto>> GetDocumentCategoryConfigAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken)
    {
        var member = await EnsureGuardianAsync(currentUserId, familyId, cancellationToken);
        var s = await GetVaultSettingsOrDefaultsAsync(familyId, member.FamilyId, cancellationToken);
        var defaults = DefaultDocumentCategories(s);
        var stored = ReadJson<DocumentCategoryConfigDto[]>(s.DocumentCategoryConfigJson, []).ToDictionary(c => c.Code, StringComparer.Ordinal);
        // Always all eight categories (the enum is fixed); stored entries override the defaults.
        return defaults.Select(d => stored.TryGetValue(d.Code, out var c) ? c : d).OrderBy(c => c.SortOrder).ToArray();
    }

    public async Task<IReadOnlyCollection<DocumentCategoryConfigDto>> UpdateDocumentCategoryConfigAsync(Guid currentUserId, Guid familyId, UpdateDocumentCategoryConfigRequest request, CancellationToken cancellationToken)
    {
        var current = (await GetDocumentCategoryConfigAsync(currentUserId, familyId, cancellationToken)).ToDictionary(c => c.Code, StringComparer.Ordinal);
        foreach (var c in request.Categories ?? Array.Empty<DocumentCategoryConfigDto>())
        {
            if (!current.ContainsKey(c.Code)) throw Invalid(nameof(request.Categories), $"Unknown category '{c.Code}'. Categories are fixed; you can rename, reorder or switch them off.");
            if (string.IsNullOrWhiteSpace(c.DisplayName) || c.DisplayName.Trim().Length > 60) throw Invalid(nameof(request.Categories), "Each category needs a name of up to 60 characters.");
            if (c.ExpiryLeadDays is < 1 or > 365) throw Invalid(nameof(request.Categories), "Expiry reminder must be between 1 and 365 days.");
            if (!Enum.TryParse<DocumentVisibility>(c.DefaultVisibility, out _)) throw Invalid(nameof(request.Categories), "Unknown visibility.");
            current[c.Code] = c with { DisplayName = c.DisplayName.Trim() };
        }
        if (!current.Values.Any(c => c.IsEnabled)) throw Invalid(nameof(request.Categories), "Keep at least one category switched on.");

        var next = current.Values.OrderBy(c => c.SortOrder).ToArray();
        await SaveConfigAsync(currentUserId, familyId, "DocumentCategoryConfigUpdated", s => s.DocumentCategoryConfigJson = JsonSerializer.Serialize(next), cancellationToken);
        return next;
    }

    private static string? NullIfBlank(string value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();

    // ── Vault/Medical/Safety/Finance/Reports private helpers ────────────────────────────────────────────────────

    private async Task<VaultFamilySettings> GetVaultSettingsOrDefaultsAsync(
        Guid familyId, long familyInternalId, CancellationToken cancellationToken) =>
        await _familyAdminConfigRepository.GetVaultFamilySettingsAsync(familyId, cancellationToken)
            ?? new VaultFamilySettings { FamilyId = familyInternalId };

    private static string SerializeStorageSettings(VaultFamilySettings settings) =>
        JsonSerializer.Serialize(new
        {
            settings.StorageMode,
            settings.StorageQuotaAlertThresholdPct,
            settings.OfflineCacheSizeMb,
            HybridRouting = DeserializeHybridRouting(settings.HybridRoutingJson),
        }, AuditJsonOptions);

    private static IReadOnlyCollection<HybridRoutingRuleDto> DeserializeHybridRouting(string? json)
    {
        if (string.IsNullOrWhiteSpace(json)) return Array.Empty<HybridRoutingRuleDto>();
        try { return JsonSerializer.Deserialize<HybridRoutingRuleDto[]>(json) ?? Array.Empty<HybridRoutingRuleDto>(); }
        catch { return Array.Empty<HybridRoutingRuleDto>(); }
    }

    private static IReadOnlyCollection<EmergencyContactDto> DeserializeContacts(string? json)
    {
        if (string.IsNullOrWhiteSpace(json)) return Array.Empty<EmergencyContactDto>();
        try { return JsonSerializer.Deserialize<EmergencyContactDto[]>(json) ?? Array.Empty<EmergencyContactDto>(); }
        catch { return Array.Empty<EmergencyContactDto>(); }
    }

    private static long ResolveQuotaBytes(Guid familyId)
    {
        // Plan-based quota — resolved from subscription in production.
        // Returns Premium default (10 GB) for MVP.
        return 10L * 1024 * 1024 * 1024;
    }

    private async Task WriteAuditLogAsync(
        Guid currentUserId,
        Guid familyId,
        string action,
        string entityType,
        string entityId,
        string? oldValues,
        string? newValues,
        CancellationToken cancellationToken)
    {
        var auditMember = await _familyAdminConfigRepository.GetActiveFamilyMemberAsync(familyId, currentUserId, cancellationToken);
        await _auditLogRepository.AddAsync(
            new AuditLog
            {
                UserId = auditMember?.UserId,
                FamilyId = auditMember?.FamilyId,
                Action = action,
                EntityType = entityType,
                EntityId = entityId,
                OldValues = oldValues,
                NewValues = newValues
            },
            cancellationToken);
    }

    private async Task EnsurePermissionAsync(UserRole role, FamilyFirstPermission permission, CancellationToken cancellationToken)
    {
        var hasPermission = await _permissionService.CheckAsync(
            role,
            FamilyFirstModule.AdminConfiguration,
            permission,
            cancellationToken);

        if (!hasPermission)
        {
            throw new ForbiddenAccessException(await GetMessageAsync(FamilyFirstErrorCode.Permission_Denied, cancellationToken));
        }
    }

    private async Task EnsureFamilyGuidValidAsync(Guid familyId, CancellationToken cancellationToken)
    {
        var resolvedFamilyId = await _masterDataResolver.ResolveAsync(
            MasterDataCodes.Family,
            familyId.ToString(),
            cancellationToken: cancellationToken);

        if (!resolvedFamilyId.HasValue)
        {
            throw new ValidationException(new Dictionary<string, string[]>
            {
                [nameof(familyId)] = new[] { await GetMessageAsync(FamilyFirstErrorCode.Invalid_MasterData, cancellationToken) }
            });
        }
    }

    private async Task<string> GetMessageAsync(FamilyFirstErrorCode errorCode, CancellationToken cancellationToken)
    {
        return await _errorCodeService.GetMessageAsync(errorCode, cancellationToken: cancellationToken);
    }

    private void LogApiCall(string methodName, object? request, object? response)
    {
        _apiLogService.Log(
            methodName,
            request is null ? null : JsonSerializer.Serialize(request),
            response is null ? null : JsonSerializer.Serialize(response));
    }
}
