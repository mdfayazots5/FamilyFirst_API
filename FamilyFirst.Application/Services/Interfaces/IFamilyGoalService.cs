using FamilyFirst.Application.DTOs.FamilyGoals;

namespace FamilyFirst.Application.Services.Interfaces;

/// <summary>
/// Shared family goals (Tech Spec P-11), stored as CalendarEvent rows with EventType.FamilyGoal.
/// Reads: Parent, FamilyAdmin, Child, Elder. Writes: Parent and FamilyAdmin (Calendar module permissions).
/// </summary>
public interface IFamilyGoalService
{
    Task<IReadOnlyCollection<FamilyGoalDto>> ListGoalsAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken);

    Task<FamilyGoalDto> CreateGoalAsync(
        Guid currentUserId,
        Guid familyId,
        CreateFamilyGoalRequest request,
        CancellationToken cancellationToken);

    Task<FamilyGoalDto> UpdateGoalAsync(
        Guid currentUserId,
        Guid familyId,
        Guid goalId,
        UpdateFamilyGoalRequest request,
        CancellationToken cancellationToken);

    Task<bool> DeleteGoalAsync(
        Guid currentUserId,
        Guid familyId,
        Guid goalId,
        CancellationToken cancellationToken);
}
