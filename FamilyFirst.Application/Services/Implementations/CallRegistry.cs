using FamilyFirst.Application.Services.Interfaces;

namespace FamilyFirst.Application.Services.Implementations;

/// <summary>In-memory live calls and hub presence (FF-175). Thread-safe; one lock guards the small dictionaries.</summary>
public sealed class CallRegistry : ICallRegistry
{
    private readonly object _gate = new();
    private readonly Dictionary<Guid, CallSession> _calls = new();
    private readonly Dictionary<Guid, Guid> _callByUser = new();
    private readonly Dictionary<Guid, int> _connections = new();

    public bool TryAdd(CallSession session)
    {
        lock (_gate)
        {
            if (_callByUser.ContainsKey(session.CallerId) || _callByUser.ContainsKey(session.CalleeId))
            {
                return false;
            }

            _calls[session.CallId] = session;
            _callByUser[session.CallerId] = session.CallId;
            _callByUser[session.CalleeId] = session.CallId;
            return true;
        }
    }

    public CallSession? Get(Guid callId)
    {
        lock (_gate)
        {
            return _calls.GetValueOrDefault(callId);
        }
    }

    public CallSession? GetActiveForUser(Guid userId)
    {
        lock (_gate)
        {
            return _callByUser.TryGetValue(userId, out var callId) ? _calls.GetValueOrDefault(callId) : null;
        }
    }

    public void Remove(CallSession session)
    {
        lock (_gate)
        {
            _calls.Remove(session.CallId);
            if (_callByUser.TryGetValue(session.CallerId, out var callerCall) && callerCall == session.CallId)
            {
                _callByUser.Remove(session.CallerId);
            }

            if (_callByUser.TryGetValue(session.CalleeId, out var calleeCall) && calleeCall == session.CallId)
            {
                _callByUser.Remove(session.CalleeId);
            }
        }
    }

    public void Connected(Guid userId)
    {
        lock (_gate)
        {
            _connections[userId] = _connections.GetValueOrDefault(userId) + 1;
        }
    }

    public int Disconnected(Guid userId)
    {
        lock (_gate)
        {
            var remaining = Math.Max(0, _connections.GetValueOrDefault(userId) - 1);
            if (remaining == 0)
            {
                _connections.Remove(userId);
            }
            else
            {
                _connections[userId] = remaining;
            }

            return remaining;
        }
    }

    public bool IsOnline(Guid userId)
    {
        lock (_gate)
        {
            return _connections.GetValueOrDefault(userId) > 0;
        }
    }
}
