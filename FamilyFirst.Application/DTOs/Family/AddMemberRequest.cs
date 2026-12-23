using FamilyFirst.Domain.Enums;

namespace FamilyFirst.Application.DTOs.Family;

public sealed class AddMemberRequest
{
    public string PhoneNumber { get; init; } = string.Empty;

    public string FullName { get; init; } = string.Empty;

    public UserRole Role { get; init; }

    public string LinkType { get; init; } = string.Empty;

    /// <summary>The member's first 6-digit PIN (FF-174). The FamilyAdmin shares it with the member, who can change it
    /// after signing in. Ignored when the mobile number already belongs to an existing account (its PIN is left alone).</summary>
    public string Pin { get; init; } = string.Empty;
}
