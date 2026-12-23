namespace FamilyFirst.Application.DTOs.Auth;

/// <summary>
/// The one sign-in for every role (FF-174): mobile number + 6-digit PIN. No OTP, no password.
/// </summary>
public sealed record LoginWithPinRequest(
    string PhoneNumber,
    string CountryCode,
    string Pin);
