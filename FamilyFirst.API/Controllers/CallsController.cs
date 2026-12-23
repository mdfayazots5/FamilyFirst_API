using FamilyFirst.Application.Common.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace FamilyFirst.API.Controllers;

[ApiController]
[Authorize]
[Route("api/calls")]
public sealed class CallsController : ControllerBase
{
    private static readonly string[] DefaultStun = ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"];

    private readonly IConfiguration _configuration;

    public CallsController(IConfiguration configuration)
    {
        _configuration = configuration;
    }

    /// <summary>
    /// The ICE servers for a voice call (FF-175). Free Google STUN by default. A TURN relay is added from
    /// configuration (<c>Calls:Turn:Urls</c>, <c>Calls:Turn:Username</c>, <c>Calls:Turn:Credential</c>) so no
    /// credentials ship inside the app.
    /// </summary>
    [HttpGet("ice-servers")]
    public ActionResult<ApiResponse<IceServersResponse>> GetIceServers()
    {
        var stun = _configuration.GetSection("Calls:StunUrls").Get<string[]>() is { Length: > 0 } configured ? configured : DefaultStun;
        var servers = new List<IceServer> { new(stun, null, null) };

        var turnUrls = _configuration.GetSection("Calls:Turn:Urls").Get<string[]>();
        var turnUser = _configuration["Calls:Turn:Username"];
        var turnCredential = _configuration["Calls:Turn:Credential"];
        if (turnUrls is { Length: > 0 } && !string.IsNullOrWhiteSpace(turnUser) && !string.IsNullOrWhiteSpace(turnCredential))
        {
            servers.Add(new IceServer(turnUrls, turnUser, turnCredential));
        }

        return Ok(ApiResponse<IceServersResponse>.Success(new IceServersResponse(servers)));
    }
}

public sealed record IceServer(string[] Urls, string? Username, string? Credential);

public sealed record IceServersResponse(IReadOnlyCollection<IceServer> IceServers);
