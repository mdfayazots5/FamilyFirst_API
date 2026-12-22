using FamilyFirst.Domain.Enums;

namespace FamilyFirst.Application.DTOs.Admin;

public sealed record FeatureFlagDto(
    string FlagKey,
    string FlagValue,
    string? Description,
    DateTime UpdatedAt);

public sealed class UpdateFeatureFlagRequest
{
    public string FlagValue { get; init; } = string.Empty;

    public string? Description { get; init; }
}

public sealed class NotificationCampaignRequest
{
    public string Title { get; init; } = string.Empty;

    public string Body { get; init; } = string.Empty;

    public IReadOnlyCollection<string> Roles { get; init; } = Array.Empty<string>();

    public NotificationPriority Priority { get; init; } = NotificationPriority.Normal;

    public string? DeepLinkPath { get; init; }

    public DateTimeOffset? ScheduledFor { get; init; }

    /// <summary>FF-053 (AC-09): optional module names; only members whose family has every listed module switched on
    /// for their role (Module Visibility, or the default when the family never changed it) receive the campaign.</summary>
    public IReadOnlyCollection<string>? Modules { get; init; }
}

public sealed record NotificationCampaignResultDto(int RecipientCount);
