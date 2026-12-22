namespace FamilyFirst.Application.DTOs.FamilyGoals;

/// <summary>
/// Partial update: the mobile app sends only the fields that changed (e.g. { currentValue } for progress).
/// A null field keeps its saved value.
/// </summary>
public sealed class UpdateFamilyGoalRequest
{
    public string? Title { get; init; }

    public string? Description { get; init; }

    public int? TargetValue { get; init; }

    public int? CurrentValue { get; init; }

    public string? Unit { get; init; }

    public DateOnly? Deadline { get; init; }

    public string? Reward { get; init; }
}
