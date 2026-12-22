namespace FamilyFirst.Application.DTOs.FamilyGoals;

public sealed class CreateFamilyGoalRequest
{
    public string Title { get; init; } = string.Empty;

    public string? Description { get; init; }

    public int TargetValue { get; init; }

    public int? CurrentValue { get; init; }

    public string Unit { get; init; } = string.Empty;

    public DateOnly Deadline { get; init; }

    public string? Reward { get; init; }
}
