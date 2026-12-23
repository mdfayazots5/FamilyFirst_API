using FamilyFirst.Domain.Entities;

namespace FamilyFirst.Application.Services.Interfaces;

/// <summary>Voice call states (FF-175). Stored as text in <c>tblVoiceCall.Status</c>.</summary>
public static class CallStatus
{
    public const string Ringing = "Ringing";
    public const string Answered = "Answered";
    public const string Declined = "Declined";
    public const string Missed = "Missed";
    public const string Ended = "Ended";
    public const string Failed = "Failed";
}

/// <summary>One live call, held in memory while it rings or runs. The audio is peer to peer and never touches the server.</summary>
public sealed class CallSession
{
    public Guid CallId { get; init; } = Guid.NewGuid();
    public Guid FamilyId { get; init; }
    public long FamilyInternalId { get; init; }
    public Guid CallerId { get; init; }
    public Guid CalleeId { get; init; }
    public long CallerInternalId { get; init; }
    public long CalleeInternalId { get; init; }
    public string CallerName { get; init; } = string.Empty;
    public string CalleeName { get; init; } = string.Empty;
    public DateTime StartedAt { get; init; } = DateTime.UtcNow;
    public string Status { get; set; } = CallStatus.Ringing;

    /// <summary>The other party of <paramref name="userId"/>.</summary>
    public Guid OtherParty(Guid userId) => userId == CallerId ? CalleeId : CallerId;

    public bool IsParty(Guid userId) => userId == CallerId || userId == CalleeId;
}

public sealed record CallStartResult(CallSession Session, bool CalleeOnline);

/// <summary>In-memory live-call and presence state. Singleton: one API instance owns all live calls [VERIFY single instance on Render].</summary>
public interface ICallRegistry
{
    /// <summary>Adds the call unless either party is already in a call.</summary>
    bool TryAdd(CallSession session);

    CallSession? Get(Guid callId);

    CallSession? GetActiveForUser(Guid userId);

    void Remove(CallSession session);

    /// <summary>A hub connection opened for the user.</summary>
    void Connected(Guid userId);

    /// <summary>A hub connection closed; returns how many connections the user still has.</summary>
    int Disconnected(Guid userId);

    bool IsOnline(Guid userId);
}

public interface ICallService
{
    /// <summary>Starts a call to another active member of the caller's family. Throws Forbidden / Conflict (busy).</summary>
    Task<CallStartResult> StartAsync(Guid callerId, Guid calleeId, CancellationToken cancellationToken);

    Task<CallSession> AnswerAsync(Guid callId, Guid userId, CancellationToken cancellationToken);

    /// <summary>The callee refuses a ringing call.</summary>
    Task<CallSession> DeclineAsync(Guid callId, Guid userId, CancellationToken cancellationToken);

    /// <summary>Either party ends a call (or the caller cancels it while it rings).</summary>
    Task<CallSession> EndAsync(Guid callId, Guid userId, string reason, CancellationToken cancellationToken);

    /// <summary>Ring time is up: a still-ringing call becomes Missed. Returns null when the call already finished.</summary>
    Task<CallSession?> TimeoutAsync(Guid callId, CancellationToken cancellationToken);

    /// <summary>Ends the user's current call, if any (their last connection dropped).</summary>
    Task<CallSession?> EndForUserAsync(Guid userId, string reason, CancellationToken cancellationToken);

    /// <summary>The user the signalling message must go to. Throws Forbidden when the sender is not a party of a live call.</summary>
    Guid GetRelayTarget(Guid callId, Guid senderId);
}

public interface IVoiceCallRepository
{
    Task AddAsync(VoiceCall call, CancellationToken cancellationToken);

    Task UpdateAsync(VoiceCall call, CancellationToken cancellationToken);

    Task<VoiceCall?> GetByIdAsync(Guid callId, CancellationToken cancellationToken);
}
