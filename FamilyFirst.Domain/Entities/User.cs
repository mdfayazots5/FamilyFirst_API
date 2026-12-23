using FamilyFirst.Domain.Entities.Base;

namespace FamilyFirst.Domain.Entities;

public sealed class User : BaseEntity
{
    public string PhoneNumber { get; set; } = string.Empty;

    public string CountryCode { get; set; } = "+91";

    public string FullName { get; set; } = string.Empty;

    public string? Email { get; set; }

    public string? ProfilePhotoUrl { get; set; }

    public string? PinHash { get; set; }

    public string? PasswordHash { get; set; }

    public string? FcmToken { get; set; }

    public bool IsDefaultPassword { get; set; }

    public bool IsPhoneVerified { get; set; }

    public bool IsActive { get; set; } = true;

    public string PreferredLanguage { get; set; } = "en";

    public DateTime? LastLoginAt { get; set; }

    public int FailedLoginAttemptCount { get; set; }

    public DateTime? LockoutUntil { get; set; }

    /// <summary>When the user last changed their own PIN (null = never, or reset by an admin). FF-174: one own change per 24 hours.</summary>
    public DateTime? PinChangedAt { get; set; }

    public ICollection<RefreshToken> RefreshTokens { get; } = new List<RefreshToken>();
}
