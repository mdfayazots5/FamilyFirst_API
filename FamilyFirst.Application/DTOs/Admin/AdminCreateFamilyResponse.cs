namespace FamilyFirst.Application.DTOs.Admin;

public sealed record AdminCreateFamilyResponse(
    Guid FamilyId,
    string FamilyName,
    string? City,
    string JoinCode,
    Guid AdminUserId,
    string AdminName,
    string AdminPhoneNumber);
