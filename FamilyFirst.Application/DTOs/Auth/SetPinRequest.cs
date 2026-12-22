namespace FamilyFirst.Application.DTOs.Auth;

public sealed class SetPinRequest
{
    public string Pin { get; init; } = string.Empty;

    /// <summary>The caller's current PIN. Required when the account already has a PIN (FF-054), so a signed-in
    /// session on a shared device cannot change someone's PIN without knowing it.</summary>
    public string? CurrentPin { get; init; }
}
