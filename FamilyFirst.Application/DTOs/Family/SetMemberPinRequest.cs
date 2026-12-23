namespace FamilyFirst.Application.DTOs.Family;

/// <summary>PUT /api/families/{familyId}/members/{memberId}/pin — the FamilyAdmin sets or resets a member's 6-digit PIN (FF-174).</summary>
public sealed class SetMemberPinRequest
{
    public string Pin { get; init; } = string.Empty;
}
