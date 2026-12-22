namespace FamilyFirst.Application.DTOs.FamilyGoals;

/// <summary>
/// One shared family goal. Serialised in camelCase to match the immutable mobile contract
/// (Mobile/src/features/family/repositories/FamilyGoalRepository.ts → FamilyGoal).
/// Status is computed, never stored: Completed when CurrentValue reaches TargetValue, Failed when the deadline has
/// passed without it, otherwise Active.
/// </summary>
public sealed record FamilyGoalDto(
    Guid Id,
    string Title,
    string Description,
    int TargetValue,
    int CurrentValue,
    string Unit,
    DateOnly Deadline,
    string Reward,
    string Status);
