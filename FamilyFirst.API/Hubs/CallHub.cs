using FamilyFirst.Application.Common.Exceptions;
using FamilyFirst.Application.Services.Interfaces;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;

namespace FamilyFirst.API.Hubs;

/// <summary>
/// Signalling for family voice calls (FF-175). Carries who is calling whom and the WebRTC offer/answer/ICE messages
/// between the two parties; the audio itself is peer to peer. Client events: IncomingCall, CallAnswered, CallTaken,
/// CallEnded, Signal. Client errors are short codes: not-allowed, busy, gone, invalid.
/// </summary>
[Authorize]
public sealed class CallHub : Hub
{
    private const int MaxPayloadLength = 20_000;
    private static readonly HashSet<string> SignalKinds = new(StringComparer.Ordinal) { "offer", "answer", "ice" };

    private readonly ICallRegistry _registry;
    private readonly ICallService _calls;
    private readonly CallTimeouts _timeouts;

    public CallHub(ICallRegistry registry, ICallService calls, CallTimeouts timeouts)
    {
        _registry = registry;
        _calls = calls;
        _timeouts = timeouts;
    }

    public static string UserGroup(Guid userId) => $"u:{userId:D}";

    public override async Task OnConnectedAsync()
    {
        var userId = CurrentUserId();
        _registry.Connected(userId);
        await Groups.AddToGroupAsync(Context.ConnectionId, UserGroup(userId));
        await base.OnConnectedAsync();
    }

    public override async Task OnDisconnectedAsync(Exception? exception)
    {
        var userId = CurrentUserId();
        if (_registry.Disconnected(userId) == 0)
        {
            var session = await _calls.EndForUserAsync(userId, "disconnected", CancellationToken.None);
            if (session is not null)
            {
                await Clients.Group(UserGroup(session.OtherParty(userId)))
                    .SendAsync("CallEnded", new { callId = session.CallId, reason = "disconnected" });
            }
        }

        await base.OnDisconnectedAsync(exception);
    }

    /// <summary>Starts a call to another member of the caller's family.</summary>
    public async Task<object> Call(Guid calleeUserId)
    {
        var callerId = CurrentUserId();
        var result = await Guarded(() => _calls.StartAsync(callerId, calleeUserId, Context.ConnectionAborted));
        var session = result.Session;

        if (!result.CalleeOnline)
        {
            return new { callId = session.CallId, status = "unavailable", calleeName = session.CalleeName };
        }

        await Clients.Group(UserGroup(session.CalleeId))
            .SendAsync("IncomingCall", new { callId = session.CallId, fromUserId = session.CallerId, fromName = session.CallerName });
        _timeouts.Schedule(session.CallId);
        return new { callId = session.CallId, status = "ringing", calleeName = session.CalleeName };
    }

    public async Task Answer(Guid callId)
    {
        var userId = CurrentUserId();
        var session = await Guarded(() => _calls.AnswerAsync(callId, userId, Context.ConnectionAborted));
        await Clients.Group(UserGroup(session.CallerId)).SendAsync("CallAnswered", new { callId });
        // The callee may be signed in on a second device or tab: stop it ringing there.
        await Clients.GroupExcept(UserGroup(userId), [Context.ConnectionId]).SendAsync("CallTaken", new { callId });
    }

    public async Task Decline(Guid callId)
    {
        var userId = CurrentUserId();
        var session = await Guarded(() => _calls.DeclineAsync(callId, userId, Context.ConnectionAborted));
        await Clients.Group(UserGroup(session.CallerId)).SendAsync("CallEnded", new { callId, reason = "declined" });
        await Clients.GroupExcept(UserGroup(userId), [Context.ConnectionId]).SendAsync("CallTaken", new { callId });
    }

    public async Task End(Guid callId, string? reason)
    {
        var userId = CurrentUserId();
        var wasRinging = _registry.Get(callId)?.Status == CallStatus.Ringing;
        var session = await Guarded(() => _calls.EndAsync(callId, userId, reason ?? "ended", Context.ConnectionAborted));
        await Clients.Group(UserGroup(session.OtherParty(userId)))
            .SendAsync("CallEnded", new { callId, reason = wasRinging ? "cancelled" : "ended" });
    }

    /// <summary>Relays a WebRTC message (kind: offer, answer or ice) to the other party of the call.</summary>
    public async Task Signal(Guid callId, string kind, string payload)
    {
        if (!SignalKinds.Contains(kind) || string.IsNullOrEmpty(payload) || payload.Length > MaxPayloadLength)
        {
            throw new HubException("invalid");
        }

        var userId = CurrentUserId();
        var target = await Guarded(() => Task.FromResult(_calls.GetRelayTarget(callId, userId)));
        await Clients.Group(UserGroup(target)).SendAsync("Signal", new { callId, kind, payload });
    }

    private Guid CurrentUserId()
    {
        return Guid.TryParse(Context.UserIdentifier, out var id) ? id : throw new HubException("not-allowed");
    }

    private static async Task<T> Guarded<T>(Func<Task<T>> action)
    {
        try
        {
            return await action();
        }
        catch (ForbiddenAccessException)
        {
            throw new HubException("not-allowed");
        }
        catch (ConflictException)
        {
            throw new HubException("busy");
        }
        catch (NotFoundException)
        {
            throw new HubException("gone");
        }
    }
}
