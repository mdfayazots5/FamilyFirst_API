using System.Security.Claims;
using FamilyFirst.Application.Common.Models;
using FamilyFirst.Application.DTOs.FamilyGoals;
using FamilyFirst.Application.Services.Interfaces;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace FamilyFirst.API.Controllers;

/// <summary>
/// Shared family goals (Tech Spec P-11). Routes match the published mobile contract
/// (MasterApiReference.Families.Goals / Goal). The list is a plain array, as FamilyGoalRepository.getGoals expects.
/// </summary>
[ApiController]
[Authorize]
[Route("api/families/{familyId:guid}/goals")]
public sealed class FamilyGoalsController : ControllerBase
{
    private readonly IFamilyGoalService _familyGoalService;

    public FamilyGoalsController(IFamilyGoalService familyGoalService)
    {
        _familyGoalService = familyGoalService;
    }

    [HttpGet]
    public async Task<ActionResult<ApiResponse<IReadOnlyCollection<FamilyGoalDto>>>> ListGoals(
        Guid familyId,
        CancellationToken cancellationToken)
    {
        var goals = await _familyGoalService.ListGoalsAsync(GetCurrentUserId(), familyId, cancellationToken);

        return Ok(ApiResponse<IReadOnlyCollection<FamilyGoalDto>>.Success(goals));
    }

    [HttpPost]
    public async Task<ActionResult<ApiResponse<FamilyGoalDto>>> CreateGoal(
        Guid familyId,
        CreateFamilyGoalRequest request,
        CancellationToken cancellationToken)
    {
        var goal = await _familyGoalService.CreateGoalAsync(GetCurrentUserId(), familyId, request, cancellationToken);

        return Created(
            $"/api/families/{familyId}/goals/{goal.Id}",
            ApiResponse<FamilyGoalDto>.Success(goal, "Family goal created."));
    }

    [HttpPut("{goalId:guid}")]
    public async Task<ActionResult<ApiResponse<FamilyGoalDto>>> UpdateGoal(
        Guid familyId,
        Guid goalId,
        UpdateFamilyGoalRequest request,
        CancellationToken cancellationToken)
    {
        var goal = await _familyGoalService.UpdateGoalAsync(GetCurrentUserId(), familyId, goalId, request, cancellationToken);

        return Ok(ApiResponse<FamilyGoalDto>.Success(goal, "Family goal updated."));
    }

    /// <summary>Returns ApiResponse&lt;bool&gt;, like DELETE /calendar/events/{id} (Drift Entry 059).</summary>
    [HttpDelete("{goalId:guid}")]
    public async Task<ActionResult<ApiResponse<bool>>> DeleteGoal(
        Guid familyId,
        Guid goalId,
        CancellationToken cancellationToken)
    {
        var deleted = await _familyGoalService.DeleteGoalAsync(GetCurrentUserId(), familyId, goalId, cancellationToken);

        return Ok(ApiResponse<bool>.Success(deleted, "Family goal deleted."));
    }

    private Guid GetCurrentUserId()
    {
        var subject = User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub");

        return Guid.TryParse(subject, out var userId) ? userId : Guid.Empty;
    }
}
