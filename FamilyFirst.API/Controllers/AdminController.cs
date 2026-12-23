using System.Security.Claims;
using FamilyFirst.Application.Common.Models;
using FamilyFirst.Application.DTOs.Admin;
using FamilyFirst.Application.Services.Interfaces;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace FamilyFirst.API.Controllers;

[ApiController]
[Authorize(Policy = "SuperAdmin")]
[Route("api/admin")]
public sealed class AdminController : ControllerBase
{
    private readonly IAdminService _adminService;
    private readonly IFamilyService _familyService;

    public AdminController(IAdminService adminService, IFamilyService familyService)
    {
        _adminService = adminService;
        _familyService = familyService;
    }

    [HttpGet("dashboard")]
    public async Task<ActionResult<ApiResponse<AdminDashboardDto>>> GetDashboard(CancellationToken cancellationToken)
    {
        var dashboard = await _adminService.GetDashboardAsync(GetCurrentUserRole(), cancellationToken);
        return Ok(ApiResponse<AdminDashboardDto>.Success(dashboard));
    }

    [HttpGet("families")]
    public async Task<ActionResult<ApiResponse<PaginatedList<AdminFamilySummaryDto>>>> SearchFamilies(
        [FromQuery] AdminFamilySearchRequest request,
        CancellationToken cancellationToken)
    {
        var families = await _adminService.SearchFamiliesAsync(GetCurrentUserRole(), request, cancellationToken);
        return Ok(ApiResponse<PaginatedList<AdminFamilySummaryDto>>.Success(families));
    }

    /// <summary>FF-174: the SuperAdmin adds a family with its FamilyAdmin and first 6-digit PIN.</summary>
    [HttpPost("families")]
    public async Task<ActionResult<ApiResponse<AdminCreateFamilyResponse>>> CreateFamily(
        AdminCreateFamilyRequest request,
        CancellationToken cancellationToken)
    {
        var created = await _familyService.AdminCreateFamilyAsync(GetCurrentUserRole(), request, cancellationToken);
        return Ok(ApiResponse<AdminCreateFamilyResponse>.Success(created, "Family added."));
    }

    /// <summary>FF-174: the SuperAdmin sets or resets the FamilyAdmin's PIN (shares it; the admin changes it after signing in).</summary>
    [HttpPut("families/{familyId:guid}/admin-pin")]
    public async Task<ActionResult<ApiResponse<bool>>> SetFamilyAdminPin(
        Guid familyId,
        FamilyFirst.Application.DTOs.Family.SetMemberPinRequest request,
        CancellationToken cancellationToken)
    {
        var updated = await _familyService.AdminSetFamilyAdminPinAsync(GetCurrentUserRole(), familyId, request, cancellationToken);
        return Ok(ApiResponse<bool>.Success(updated, "FamilyAdmin PIN updated."));
    }

    [HttpGet("families/{familyId:guid}")]
    public async Task<ActionResult<ApiResponse<AdminFamilyDetailDto>>> GetFamilyDetail(
        Guid familyId,
        CancellationToken cancellationToken)
    {
        var family = await _adminService.GetFamilyDetailAsync(GetCurrentUserRole(), familyId, cancellationToken);
        return Ok(ApiResponse<AdminFamilyDetailDto>.Success(family));
    }

    [HttpDelete("families/{familyId:guid}")]
    public async Task<ActionResult<ApiResponse<bool>>> BlockFamily(
        Guid familyId,
        CancellationToken cancellationToken)
    {
        var blocked = await _adminService.BlockFamilyAsync(GetCurrentUserRole(), familyId, cancellationToken);
        return Ok(ApiResponse<bool>.Success(blocked, "Family blocked."));
    }

    [HttpGet("analytics/overview")]
    public async Task<ActionResult<ApiResponse<AnalyticsOverviewDto>>> GetAnalyticsOverview(
        CancellationToken cancellationToken)
    {
        var analytics = await _adminService.GetAnalyticsOverviewAsync(GetCurrentUserRole(), cancellationToken);
        return Ok(ApiResponse<AnalyticsOverviewDto>.Success(analytics));
    }

    [HttpGet("feature-flags")]
    public async Task<ActionResult<ApiResponse<IReadOnlyCollection<FeatureFlagDto>>>> ListFeatureFlags(
        CancellationToken cancellationToken)
    {
        var featureFlags = await _adminService.ListFeatureFlagsAsync(GetCurrentUserRole(), cancellationToken);
        return Ok(ApiResponse<IReadOnlyCollection<FeatureFlagDto>>.Success(featureFlags));
    }

    [HttpPut("feature-flags/{flag}")]
    public async Task<ActionResult<ApiResponse<FeatureFlagDto>>> UpdateFeatureFlag(
        string flag,
        UpdateFeatureFlagRequest request,
        CancellationToken cancellationToken)
    {
        var featureFlag = await _adminService.UpdateFeatureFlagAsync(
            GetCurrentUserRole(),
            flag,
            request,
            cancellationToken);

        return Ok(ApiResponse<FeatureFlagDto>.Success(featureFlag, "Feature flag updated."));
    }

    [HttpPost("notifications/campaign")]
    public async Task<ActionResult<ApiResponse<NotificationCampaignResultDto>>> SendCampaign(
        NotificationCampaignRequest request,
        CancellationToken cancellationToken)
    {
        var result = await _adminService.SendCampaignAsync(GetCurrentUserRole(), request, cancellationToken);
        return Ok(ApiResponse<NotificationCampaignResultDto>.Success(result, "Notification campaign queued."));
    }

    private string? GetCurrentUserRole()
    {
        return User.FindFirstValue(ClaimTypes.Role) ?? User.FindFirstValue("role");
    }
}
