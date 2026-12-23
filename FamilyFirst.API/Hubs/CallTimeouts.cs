using FamilyFirst.Application.Services.Interfaces;
using Microsoft.AspNetCore.SignalR;

namespace FamilyFirst.API.Hubs;

/// <summary>Ends a call that rings for too long (FF-175): the call becomes Missed and both sides are told.</summary>
public sealed class CallTimeouts
{
    public static readonly TimeSpan RingDuration = TimeSpan.FromSeconds(45);

    private readonly IServiceScopeFactory _scopes;
    private readonly IHubContext<CallHub> _hub;
    private readonly ILogger<CallTimeouts> _logger;

    public CallTimeouts(IServiceScopeFactory scopes, IHubContext<CallHub> hub, ILogger<CallTimeouts> logger)
    {
        _scopes = scopes;
        _hub = hub;
        _logger = logger;
    }

    public void Schedule(Guid callId, TimeSpan? after = null)
    {
        _ = Task.Run(async () =>
        {
            try
            {
                await Task.Delay(after ?? RingDuration);
                using var scope = _scopes.CreateScope();
                var session = await scope.ServiceProvider.GetRequiredService<ICallService>().TimeoutAsync(callId, CancellationToken.None);
                if (session is null)
                {
                    return;
                }

                var payload = new { callId, reason = "timeout" };
                await _hub.Clients.Group(CallHub.UserGroup(session.CallerId)).SendAsync("CallEnded", payload);
                await _hub.Clients.Group(CallHub.UserGroup(session.CalleeId)).SendAsync("CallEnded", payload);
            }
            catch (Exception exception)
            {
                _logger.LogWarning(exception, "Call ring timeout failed for {CallId}", callId);
            }
        });
    }
}
