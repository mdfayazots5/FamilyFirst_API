namespace FamilyFirst.Application.DTOs.Admin;

/// <summary>POST /api/admin/families — the SuperAdmin adds a family together with its FamilyAdmin and first PIN (FF-174).</summary>
public sealed class AdminCreateFamilyRequest
{
    public string FamilyName { get; init; } = string.Empty;

    public string? City { get; init; }

    public string AdminName { get; init; } = string.Empty;

    public string AdminPhoneNumber { get; init; } = string.Empty;

    /// <summary>The FamilyAdmin's first 6-digit PIN. The SuperAdmin shares it; the FamilyAdmin changes it after signing in.</summary>
    public string Pin { get; init; } = string.Empty;
}
