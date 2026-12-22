using System.Text.Encodings.Web;
using System.Text.Json;
using FamilyFirst.Application.Common.Exceptions;
using FamilyFirst.Application.DTOs.FamilyGoals;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;

namespace FamilyFirst.Application.Services.Implementations;

/// <summary>
/// Shared family goals (Tech Spec P-11): a CalendarEvent with EventType.FamilyGoal, the goal deadline as an all-day
/// StartDateTime, and the goal fields as JSON in Description. No dedicated table, so no schema change (FF-102 MOB-004).
/// </summary>
public sealed class FamilyGoalService : IFamilyGoalService
{
    /// <summary>tblCalendarEvent.Description is NVARCHAR(1024).</summary>
    private const int DescriptionColumnLength = 1024;

    /// <summary>India only, no DST: "today" for a goal deadline is the IST date (UTC+05:30).</summary>
    private static readonly TimeSpan IndiaOffset = TimeSpan.FromMinutes(330);

    private static readonly JsonSerializerOptions MetadataJsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        // Keep Hindi and other non-ASCII text as characters: \uXXXX escapes would overflow the column.
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping
    };

    private readonly ICalendarEventRepository _calendarEventRepository;
    private readonly IEventReminderRepository _eventReminderRepository;
    private readonly IFamilyMemberRepository _familyMemberRepository;
    private readonly IApiLogService _apiLogService;
    private readonly IPermissionService _permissionService;
    private readonly IErrorCodeService _errorCodeService;

    public FamilyGoalService(
        ICalendarEventRepository calendarEventRepository,
        IEventReminderRepository eventReminderRepository,
        IFamilyMemberRepository familyMemberRepository,
        IApiLogService apiLogService,
        IPermissionService permissionService,
        IErrorCodeService errorCodeService)
    {
        _calendarEventRepository = calendarEventRepository;
        _eventReminderRepository = eventReminderRepository;
        _familyMemberRepository = familyMemberRepository;
        _apiLogService = apiLogService;
        _permissionService = permissionService;
        _errorCodeService = errorCodeService;
    }

    public async Task<IReadOnlyCollection<FamilyGoalDto>> ListGoalsAsync(
        Guid currentUserId,
        Guid familyId,
        CancellationToken cancellationToken)
    {
        var member = await EnsureFamilyMemberAsync(currentUserId, familyId, cancellationToken);

        // Goals are a family-wide summary: Parent, FamilyAdmin, Child and Elder read them. Teacher is scoped to
        // their own sessions and assigned children only (product-rules, role data scope).
        if (member.Role is not (UserRole.Parent or UserRole.FamilyAdmin or UserRole.Child or UserRole.Elder))
        {
            throw await ForbiddenAsync(cancellationToken);
        }

        var goals = await _calendarEventRepository.ListFamilyGoalsAsync(familyId, cancellationToken);
        var today = TodayInIndia();
        var response = goals.Select(goal => ToDto(goal, today)).ToArray();

        LogApiCall(nameof(ListGoalsAsync), new { currentUserId, familyId }, new { Count = response.Length });
        return response;
    }

    public async Task<FamilyGoalDto> CreateGoalAsync(
        Guid currentUserId,
        Guid familyId,
        CreateFamilyGoalRequest request,
        CancellationToken cancellationToken)
    {
        // STEP 01 + 03: identity and caller.
        var member = await EnsureFamilyMemberAsync(currentUserId, familyId, cancellationToken);
        // STEP 04: role gate and permission.
        await EnsureGoalWriterAsync(member, FamilyFirstPermission.CreateUpdate, cancellationToken);

        // STEP 06: business rules.
        if (request.Deadline < TodayInIndia())
        {
            throw await ValidationAsync(nameof(request.Deadline), cancellationToken);
        }

        var metadata = new GoalMetadata(
            NormalizeText(request.Description),
            request.TargetValue,
            Math.Max(0, request.CurrentValue ?? 0),
            request.Unit.Trim(),
            NormalizeText(request.Reward));

        // STEP 07: persist.
        var goal = new CalendarEvent
        {
            FamilyId = member.FamilyId,
            CreatedByUserId = member.UserId,
            EventTitle = request.Title.Trim(),
            EventType = EventType.FamilyGoal,
            Description = await SerializeMetadataAsync(metadata, cancellationToken),
            StartDateTime = ToDeadlineUtc(request.Deadline),
            EndDateTime = null,
            IsAllDay = true,
            VisibilityScope = "Family",
            IsRecurring = false,
            IsActive = true
        };
        await _eventReminderRepository.AddEventGraphAsync(goal, Array.Empty<EventReminder>(), cancellationToken);

        // STEP 08-10: respond and log.
        var saved = await GetGoalOrThrowAsync(goal.Id, member.FamilyId, cancellationToken);
        var response = ToDto(saved, TodayInIndia());
        LogApiCall(nameof(CreateGoalAsync), new { currentUserId, familyId, request.Title }, new { response.Id });
        return response;
    }

    public async Task<FamilyGoalDto> UpdateGoalAsync(
        Guid currentUserId,
        Guid familyId,
        Guid goalId,
        UpdateFamilyGoalRequest request,
        CancellationToken cancellationToken)
    {
        var member = await EnsureFamilyMemberAsync(currentUserId, familyId, cancellationToken);
        await EnsureGoalWriterAsync(member, FamilyFirstPermission.CreateUpdate, cancellationToken);
        var goal = await GetGoalOrThrowAsync(goalId, member.FamilyId, cancellationToken);

        // Progress is collaborative: any Parent or FamilyAdmin may update any family goal.
        var current = ReadMetadata(goal.Description);
        var updated = current with
        {
            Description = request.Description is null ? current.Description : NormalizeText(request.Description),
            TargetValue = request.TargetValue ?? current.TargetValue,
            CurrentValue = request.CurrentValue ?? current.CurrentValue,
            Unit = request.Unit is null ? current.Unit : request.Unit.Trim(),
            Reward = request.Reward is null ? current.Reward : NormalizeText(request.Reward)
        };

        if (request.Title is not null)
        {
            goal.EventTitle = request.Title.Trim();
        }

        if (request.Deadline.HasValue)
        {
            goal.StartDateTime = ToDeadlineUtc(request.Deadline.Value);
        }

        goal.Description = await SerializeMetadataAsync(updated, cancellationToken);
        await _eventReminderRepository.UpdateEventGraphAsync(goal, Array.Empty<EventReminder>(), cancellationToken);

        var response = ToDto(await GetGoalOrThrowAsync(goalId, member.FamilyId, cancellationToken), TodayInIndia());
        LogApiCall(nameof(UpdateGoalAsync), new { currentUserId, familyId, goalId, request.CurrentValue }, new { response.Id, response.Status });
        return response;
    }

    public async Task<bool> DeleteGoalAsync(
        Guid currentUserId,
        Guid familyId,
        Guid goalId,
        CancellationToken cancellationToken)
    {
        var member = await EnsureFamilyMemberAsync(currentUserId, familyId, cancellationToken);
        await EnsureGoalWriterAsync(member, FamilyFirstPermission.Delete, cancellationToken);
        var goal = await GetGoalOrThrowAsync(goalId, member.FamilyId, cancellationToken);

        // Deleting is narrower than updating: FamilyAdmin, or the Parent who created the goal.
        if (member.Role != UserRole.FamilyAdmin && goal.CreatedByUser?.Id != currentUserId)
        {
            throw await ForbiddenAsync(cancellationToken);
        }

        await _eventReminderRepository.SoftDeleteEventGraphAsync(goal, cancellationToken);

        LogApiCall(nameof(DeleteGoalAsync), new { currentUserId, familyId, goalId }, new { Deleted = true });
        return true;
    }

    /// <summary>Goal fields kept in CalendarEvent.Description. Title and deadline live in their own columns.</summary>
    private sealed record GoalMetadata(string Description, int TargetValue, int CurrentValue, string Unit, string Reward);

    private static FamilyGoalDto ToDto(CalendarEvent goal, DateOnly today)
    {
        var metadata = ReadMetadata(goal.Description);
        var deadline = DateOnly.FromDateTime(goal.StartDateTime);
        var status = metadata.TargetValue > 0 && metadata.CurrentValue >= metadata.TargetValue
            ? "Completed"
            : deadline < today ? "Failed" : "Active";

        return new FamilyGoalDto(
            goal.Id,
            goal.EventTitle,
            metadata.Description,
            metadata.TargetValue,
            metadata.CurrentValue,
            metadata.Unit,
            deadline,
            metadata.Reward,
            status);
    }

    /// <summary>A goal row whose metadata cannot be read still renders (title and deadline) instead of failing the list.</summary>
    private static GoalMetadata ReadMetadata(string? json)
    {
        var empty = new GoalMetadata(string.Empty, 0, 0, string.Empty, string.Empty);
        if (string.IsNullOrWhiteSpace(json))
        {
            return empty;
        }

        try
        {
            var metadata = JsonSerializer.Deserialize<GoalMetadata>(json, MetadataJsonOptions);
            return metadata is null
                ? empty
                : metadata with
                {
                    Description = metadata.Description ?? string.Empty,
                    Unit = metadata.Unit ?? string.Empty,
                    Reward = metadata.Reward ?? string.Empty
                };
        }
        catch (JsonException)
        {
            return empty;
        }
    }

    private async Task<string> SerializeMetadataAsync(GoalMetadata metadata, CancellationToken cancellationToken)
    {
        var json = JsonSerializer.Serialize(metadata, MetadataJsonOptions);
        if (json.Length > DescriptionColumnLength)
        {
            throw await ValidationAsync(nameof(GoalMetadata.Description), cancellationToken);
        }

        return json;
    }

    /// <summary>The deadline date at 00:00 UTC; read back with DateOnly.FromDateTime, so no timezone shift.</summary>
    private static DateTime ToDeadlineUtc(DateOnly deadline) => deadline.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc);

    private static DateOnly TodayInIndia() => DateOnly.FromDateTime(DateTime.UtcNow.Add(IndiaOffset));

    private static string NormalizeText(string? value) => value?.Trim() ?? string.Empty;

    private async Task EnsureGoalWriterAsync(FamilyMember member, FamilyFirstPermission permission, CancellationToken cancellationToken)
    {
        if (member.Role is not (UserRole.Parent or UserRole.FamilyAdmin))
        {
            throw await ForbiddenAsync(cancellationToken);
        }

        var hasPermission = await _permissionService.CheckAsync(member.Role, FamilyFirstModule.Calendar, permission, cancellationToken);
        if (!hasPermission)
        {
            throw await ForbiddenAsync(cancellationToken);
        }
    }

    private async Task<CalendarEvent> GetGoalOrThrowAsync(Guid goalId, long familyId, CancellationToken cancellationToken)
    {
        var goal = await _calendarEventRepository.GetByIdForFamilyAsync(goalId, familyId, cancellationToken);

        // A calendar event of another type is not a goal: report it as not found, never edit it here.
        if (goal is null || goal.EventType != EventType.FamilyGoal || !goal.IsActive)
        {
            throw new NotFoundException(await GetMessageAsync(FamilyFirstErrorCode.Not_Found, cancellationToken));
        }

        return goal;
    }

    private async Task<FamilyMember> EnsureFamilyMemberAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken)
    {
        if (currentUserId == Guid.Empty)
        {
            throw new UnauthorizedAccessException(await GetMessageAsync(FamilyFirstErrorCode.Invalid_Token, cancellationToken));
        }

        return await _familyMemberRepository.GetActiveByFamilyAndUserAsync(familyId, currentUserId, cancellationToken)
            ?? throw await ForbiddenAsync(cancellationToken);
    }

    private async Task<ForbiddenAccessException> ForbiddenAsync(CancellationToken cancellationToken) =>
        new(await GetMessageAsync(FamilyFirstErrorCode.Permission_Denied, cancellationToken));

    private async Task<ValidationException> ValidationAsync(string field, CancellationToken cancellationToken) =>
        new(new Dictionary<string, string[]>
        {
            [field] = new[] { await GetMessageAsync(FamilyFirstErrorCode.Validation_Error, cancellationToken) }
        });

    private Task<string> GetMessageAsync(FamilyFirstErrorCode errorCode, CancellationToken cancellationToken) =>
        _errorCodeService.GetMessageAsync(errorCode, cancellationToken: cancellationToken);

    private void LogApiCall(string methodName, object? request, object? response)
    {
        _apiLogService.Log(
            methodName,
            request is null ? null : JsonSerializer.Serialize(request),
            response is null ? null : JsonSerializer.Serialize(response));
    }
}
