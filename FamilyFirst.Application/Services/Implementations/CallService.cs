using FamilyFirst.Application.Common.Exceptions;
using FamilyFirst.Application.DTOs.Notification;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;

namespace FamilyFirst.Application.Services.Implementations;

/// <summary>
/// Family voice call rules (FF-175). Only active members of the same family can call each other; Teacher and
/// SuperAdmin cannot. One call per person at a time. The audio is peer to peer; this service only decides who may
/// call whom, tracks the call state and writes the call log and the missed-call notification.
/// </summary>
public sealed class CallService : ICallService
{
    private static readonly UserRole[] CallerRoles = [UserRole.FamilyAdmin, UserRole.Parent, UserRole.Child, UserRole.Elder];

    private readonly ICallRegistry _registry;
    private readonly IFamilyMemberRepository _members;
    private readonly IUserRepository _users;
    private readonly IVoiceCallRepository _calls;
    private readonly INotificationService _notifications;
    private readonly IErrorCodeService _errorCodes;
    private readonly IApiLogService _apiLog;

    public CallService(
        ICallRegistry registry,
        IFamilyMemberRepository members,
        IUserRepository users,
        IVoiceCallRepository calls,
        INotificationService notifications,
        IErrorCodeService errorCodes,
        IApiLogService apiLog)
    {
        _registry = registry;
        _members = members;
        _users = users;
        _calls = calls;
        _notifications = notifications;
        _errorCodes = errorCodes;
        _apiLog = apiLog;
    }

    public async Task<CallStartResult> StartAsync(Guid callerId, Guid calleeId, CancellationToken cancellationToken)
    {
        if (callerId == Guid.Empty || calleeId == Guid.Empty || callerId == calleeId)
        {
            throw await ForbiddenAsync(cancellationToken);
        }

        var callerMember = await _members.GetPrimaryActiveMembershipForUserAsync(callerId, cancellationToken);
        if (callerMember?.Family is null || !CallerRoles.Contains(callerMember.Role))
        {
            throw await ForbiddenAsync(cancellationToken);
        }

        var calleeMember = await _members.GetActiveByFamilyAndUserAsync(callerMember.Family.Id, calleeId, cancellationToken);
        if (calleeMember is null || !CallerRoles.Contains(calleeMember.Role))
        {
            throw await ForbiddenAsync(cancellationToken);
        }

        var caller = await _users.GetByIdAsync(callerId, cancellationToken) ?? throw await ForbiddenAsync(cancellationToken);
        var callee = await _users.GetByIdAsync(calleeId, cancellationToken) ?? throw await ForbiddenAsync(cancellationToken);
        if (!caller.IsActive || !callee.IsActive)
        {
            throw await ForbiddenAsync(cancellationToken);
        }

        var session = new CallSession
        {
            FamilyId = callerMember.Family.Id,
            FamilyInternalId = callerMember.FamilyId,
            CallerId = callerId,
            CalleeId = calleeId,
            CallerInternalId = caller.InternalId,
            CalleeInternalId = callee.InternalId,
            CallerName = DisplayName(caller),
            CalleeName = DisplayName(callee),
        };

        if (!_registry.TryAdd(session))
        {
            throw new ConflictException(await _errorCodes.GetMessageAsync(FamilyFirstErrorCode.Duplicate_Record, cancellationToken: cancellationToken));
        }

        try
        {
            await _calls.AddAsync(new VoiceCall
            {
                Id = session.CallId,
                FamilyId = session.FamilyInternalId,
                CallerUserId = session.CallerInternalId,
                CalleeUserId = session.CalleeInternalId,
                Status = CallStatus.Ringing,
                StartedAt = session.StartedAt,
            }, cancellationToken);
        }
        catch
        {
            _registry.Remove(session);
            throw;
        }

        var online = _registry.IsOnline(calleeId);
        if (!online)
        {
            await FinishAsync(session, CallStatus.Missed, "unavailable", notifyMissed: true, cancellationToken);
        }

        _apiLog.Log(nameof(StartAsync), $"{{\"callId\":\"{session.CallId}\",\"online\":{online.ToString().ToLowerInvariant()}}}", null);
        return new CallStartResult(session, online);
    }

    public async Task<CallSession> AnswerAsync(Guid callId, Guid userId, CancellationToken cancellationToken)
    {
        var session = _registry.Get(callId) ?? throw new NotFoundException("The call is no longer available.");
        if (session.CalleeId != userId)
        {
            throw await ForbiddenAsync(cancellationToken);
        }

        if (session.Status != CallStatus.Ringing)
        {
            throw new ConflictException("The call is no longer ringing.");
        }

        session.Status = CallStatus.Answered;
        var log = await _calls.GetByIdAsync(callId, cancellationToken);
        if (log is not null)
        {
            log.Status = CallStatus.Answered;
            log.AnsweredAt = DateTime.UtcNow;
            await _calls.UpdateAsync(log, cancellationToken);
        }

        return session;
    }

    public async Task<CallSession> DeclineAsync(Guid callId, Guid userId, CancellationToken cancellationToken)
    {
        var session = _registry.Get(callId) ?? throw new NotFoundException("The call is no longer available.");
        if (session.CalleeId != userId || session.Status != CallStatus.Ringing)
        {
            throw await ForbiddenAsync(cancellationToken);
        }

        await FinishAsync(session, CallStatus.Declined, "declined", notifyMissed: false, cancellationToken);
        return session;
    }

    public async Task<CallSession> EndAsync(Guid callId, Guid userId, string reason, CancellationToken cancellationToken)
    {
        var session = _registry.Get(callId) ?? throw new NotFoundException("The call is no longer available.");
        if (!session.IsParty(userId))
        {
            throw await ForbiddenAsync(cancellationToken);
        }

        if (session.Status == CallStatus.Ringing)
        {
            // Only the caller can cancel a ringing call (the callee uses Decline). It shows as a missed call.
            if (session.CallerId != userId)
            {
                throw await ForbiddenAsync(cancellationToken);
            }

            await FinishAsync(session, CallStatus.Missed, "cancelled", notifyMissed: true, cancellationToken);
            return session;
        }

        await FinishAsync(session, CallStatus.Ended, Clean(reason, "ended"), notifyMissed: false, cancellationToken);
        return session;
    }

    public async Task<CallSession?> TimeoutAsync(Guid callId, CancellationToken cancellationToken)
    {
        var session = _registry.Get(callId);
        if (session is null || session.Status != CallStatus.Ringing)
        {
            return null;
        }

        await FinishAsync(session, CallStatus.Missed, "timeout", notifyMissed: true, cancellationToken);
        return session;
    }

    public async Task<CallSession?> EndForUserAsync(Guid userId, string reason, CancellationToken cancellationToken)
    {
        var session = _registry.GetActiveForUser(userId);
        if (session is null)
        {
            return null;
        }

        if (session.Status == CallStatus.Ringing)
        {
            await FinishAsync(session, CallStatus.Missed, Clean(reason, "disconnected"), notifyMissed: true, cancellationToken);
        }
        else
        {
            await FinishAsync(session, CallStatus.Ended, Clean(reason, "disconnected"), notifyMissed: false, cancellationToken);
        }

        return session;
    }

    public Guid GetRelayTarget(Guid callId, Guid senderId)
    {
        var session = _registry.Get(callId);
        if (session is null || !session.IsParty(senderId))
        {
            throw new ForbiddenAccessException();
        }

        return session.OtherParty(senderId);
    }

    private async Task FinishAsync(CallSession session, string status, string reason, bool notifyMissed, CancellationToken cancellationToken)
    {
        session.Status = status;
        _registry.Remove(session);

        var log = await _calls.GetByIdAsync(session.CallId, cancellationToken);
        if (log is not null)
        {
            log.Status = status;
            log.EndedAt = DateTime.UtcNow;
            log.EndReason = reason;
            await _calls.UpdateAsync(log, cancellationToken);
        }

        if (notifyMissed)
        {
            await NotifyMissedAsync(session, cancellationToken);
        }
    }

    private async Task NotifyMissedAsync(CallSession session, CancellationToken cancellationToken)
    {
        try
        {
            await _notifications.CreateAsync(new CreateNotificationRequest
            {
                FamilyId = session.FamilyId,
                RecipientUserId = session.CalleeId,
                Title = "Missed call",
                Body = $"{session.CallerName} called you.",
                Priority = NotificationPriority.Normal,
                Channel = NotificationChannel.InApp,
                ReferenceType = "VoiceCall",
                ReferenceId = session.CallId,
                DeepLinkPath = $"/call/{session.CallerId}",
            }, cancellationToken);
        }
        catch (Exception exception) when (exception is not OperationCanceledException)
        {
            // A notification problem must never break call handling; the call log row is already written.
            _apiLog.Log(nameof(NotifyMissedAsync), $"{{\"callId\":\"{session.CallId}\"}}", $"{{\"failed\":\"{exception.GetType().Name}\"}}");
        }
    }

    private static string DisplayName(User user) => string.IsNullOrWhiteSpace(user.FullName) ? "Family member" : user.FullName.Trim();

    private static string Clean(string? reason, string fallback)
    {
        var value = string.IsNullOrWhiteSpace(reason) ? fallback : reason.Trim().ToLowerInvariant();
        var filtered = new string(value.Where(char.IsLetterOrDigit).Take(32).ToArray());
        return filtered.Length == 0 ? fallback : filtered;
    }

    private async Task<ForbiddenAccessException> ForbiddenAsync(CancellationToken cancellationToken) =>
        new(await _errorCodes.GetMessageAsync(FamilyFirstErrorCode.Permission_Denied, cancellationToken: cancellationToken));
}
