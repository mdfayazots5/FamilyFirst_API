using FamilyFirst.Domain.Entities.Base;

namespace FamilyFirst.Domain.Entities;

/// <summary>Call log of a family voice call (FF-175). The audio itself is peer to peer and never stored.</summary>
public sealed class VoiceCall : BaseEntity
{
    public long FamilyId { get; set; }

    public long CallerUserId { get; set; }

    public long CalleeUserId { get; set; }

    /// <summary>Ringing, Answered, Declined, Missed, Ended or Failed (see <c>CallStatus</c>).</summary>
    public string Status { get; set; } = "Ringing";

    public DateTime StartedAt { get; set; } = DateTime.UtcNow;

    public DateTime? AnsweredAt { get; set; }

    public DateTime? EndedAt { get; set; }

    public string? EndReason { get; set; }
}
