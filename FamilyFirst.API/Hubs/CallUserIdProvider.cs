using System.Security.Claims;
using Microsoft.AspNetCore.SignalR;

namespace FamilyFirst.API.Hubs;

/// <summary>Maps a hub connection to the signed-in user's GUID (the JWT <c>sub</c> / NameIdentifier claim).</summary>
public sealed class CallUserIdProvider : IUserIdProvider
{
    public string? GetUserId(HubConnectionContext connection) => Normalize(connection.User);

    public static string? Normalize(ClaimsPrincipal? user)
    {
        var subject = user?.FindFirstValue(ClaimTypes.NameIdentifier) ?? user?.FindFirstValue("sub");
        return Guid.TryParse(subject, out var id) ? id.ToString("D") : null;
    }
}
