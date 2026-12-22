namespace FamilyFirst.Application.DTOs.Auth;

/// <summary>
/// PIN sign-in for Child and Elder members. Send the member's mobile number (the login page, FF-173) or, for the
/// older app version, their user id. One of the two is required.
/// </summary>
public sealed class VerifyPinRequest
{
    public Guid? UserId { get; init; }

    /// <summary>"9876543210" or "+919876543210" (India only).</summary>
    public string? PhoneNumber { get; init; }

    public string CountryCode { get; init; } = "+91";

    public string Pin { get; init; } = string.Empty;
}
