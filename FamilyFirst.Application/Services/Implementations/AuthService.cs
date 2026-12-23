using System.Security.Claims;
using System.Security.Cryptography;
using System.Text.Json;
using FamilyFirst.Application.Common.Exceptions;
using FamilyFirst.Application.Common.Models;
using FamilyFirst.Application.DTOs.Auth;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;
namespace FamilyFirst.Application.Services.Implementations;

public sealed class AuthService : IAuthService
{
    private const int RefreshTokenExpiryDays = 30;

    /// <summary>FF-174: a user may change their own PIN at most once in this period (an admin reset does not count).</summary>
    public static readonly TimeSpan PinChangeInterval = TimeSpan.FromHours(24);

    private readonly IUserRepository _userRepository;
    private readonly IRefreshTokenRepository _refreshTokenRepository;
    private readonly IFamilyMemberRepository _familyMemberRepository;
    private readonly IChildProfileRepository _childProfileRepository;
    private readonly ITeacherProfileRepository _teacherProfileRepository;
    private readonly ITeacherChildAssignmentRepository _teacherChildAssignmentRepository;
    private readonly IJwtTokenService _jwtTokenService;
    private readonly IApiLogService _apiLogService;
    private readonly IErrorCodeService _errorCodeService;

    public AuthService(
        IUserRepository userRepository,
        IRefreshTokenRepository refreshTokenRepository,
        IFamilyMemberRepository familyMemberRepository,
        IChildProfileRepository childProfileRepository,
        ITeacherProfileRepository teacherProfileRepository,
        ITeacherChildAssignmentRepository teacherChildAssignmentRepository,
        IJwtTokenService jwtTokenService,
        IApiLogService apiLogService,
        IErrorCodeService errorCodeService)
    {
        _userRepository = userRepository;
        _refreshTokenRepository = refreshTokenRepository;
        _familyMemberRepository = familyMemberRepository;
        _childProfileRepository = childProfileRepository;
        _teacherProfileRepository = teacherProfileRepository;
        _teacherChildAssignmentRepository = teacherChildAssignmentRepository;
        _jwtTokenService = jwtTokenService;
        _apiLogService = apiLogService;
        _errorCodeService = errorCodeService;
    }

    public async Task<AuthResponse> RefreshTokenAsync(RefreshTokenRequest request, CancellationToken cancellationToken)
    {
        var tokenHash = _jwtTokenService.HashToken(request.RefreshToken);
        var refreshToken = await _refreshTokenRepository.GetByTokenHashAsync(tokenHash, cancellationToken);

        if (refreshToken?.User is null || refreshToken.IsRevoked || refreshToken.ExpiresAt <= DateTime.UtcNow)
        {
            var msg = await _errorCodeService.GetMessageAsync(FamilyFirstErrorCode.Session_Expired, cancellationToken: cancellationToken);
            throw new UnauthorizedAccessException(msg);
        }

        refreshToken.IsRevoked = true;
        await _refreshTokenRepository.UpdateAsync(refreshToken, cancellationToken);

        refreshToken.User.LastLoginAt = DateTime.UtcNow;
        await _userRepository.UpdateAsync(refreshToken.User, cancellationToken);

        var refreshResponse = await CreateAuthResponseAsync(refreshToken.User, UserRole.Parent.ToString(), cancellationToken);
        LogApiCall(
            nameof(RefreshTokenAsync),
            new { HasRefreshToken = !string.IsNullOrWhiteSpace(request.RefreshToken) },
            CreateAuthResponseLog(refreshResponse));

        return refreshResponse;
    }

    public async Task<bool> RevokeTokenAsync(RevokeTokenRequest request, CancellationToken cancellationToken)
    {
        var tokenHash = _jwtTokenService.HashToken(request.RefreshToken);
        var refreshToken = await _refreshTokenRepository.GetByTokenHashAsync(tokenHash, cancellationToken);

        if (refreshToken is null)
        {
            LogApiCall(
                nameof(RevokeTokenAsync),
                new { HasRefreshToken = !string.IsNullOrWhiteSpace(request.RefreshToken) },
                new { Revoked = false, Reason = "TokenNotFound" });
            return true;
        }

        refreshToken.IsRevoked = true;
        await _refreshTokenRepository.UpdateAsync(refreshToken, cancellationToken);

        LogApiCall(
            nameof(RevokeTokenAsync),
            new { HasRefreshToken = !string.IsNullOrWhiteSpace(request.RefreshToken) },
            new { Revoked = true });

        return true;
    }

    public async Task<bool> SetPinAsync(Guid currentUserId, SetPinRequest request, CancellationToken cancellationToken)
    {
        if (currentUserId == Guid.Empty)
        {
            var msgToken = await _errorCodeService.GetMessageAsync(FamilyFirstErrorCode.Invalid_Token, cancellationToken: cancellationToken);
            throw new UnauthorizedAccessException(msgToken);
        }

        var user = await _userRepository.GetByIdAsync(currentUserId, cancellationToken)
            ?? throw new NotFoundException(await _errorCodeService.GetMessageAsync(FamilyFirstErrorCode.User_Not_Found, cancellationToken: cancellationToken));

        // FF-054: changing an existing PIN needs the current one (wrong or missing → the same invalid-PIN error as sign-in).
        if (!string.IsNullOrWhiteSpace(user.PinHash)
            && (string.IsNullOrWhiteSpace(request.CurrentPin) || !VerifyPin(request.CurrentPin, user.PinHash)))
        {
            // A validation error (400), not 401: the app treats 401 as an expired session and would sign the user out.
            throw new ValidationException(new Dictionary<string, string[]>
            {
                [nameof(SetPinRequest.CurrentPin)] = new[] { "Your current PIN is not correct." }
            });
        }

        // FF-174: one own PIN change per 24 hours (rolling, counted from the last own change).
        if (user.PinChangedAt is { } lastChange && lastChange + PinChangeInterval > DateTime.UtcNow)
        {
            var allowedAt = lastChange + PinChangeInterval;
            throw new ValidationException(new Dictionary<string, string[]>
            {
                [nameof(SetPinRequest.Pin)] = new[]
                {
                    $"You can change your PIN once in 24 hours. You can change it again after {FormatIndiaTime(allowedAt)}."
                }
            });
        }

        user.PinHash = HashPin(request.Pin);
        user.PinChangedAt = DateTime.UtcNow;
        await _userRepository.UpdateAsync(user, cancellationToken);

        LogApiCall(
            nameof(SetPinAsync),
            new
            {
                CurrentUserId = currentUserId,
                HasPin = !string.IsNullOrWhiteSpace(request.Pin)
            },
            new { Updated = true },
            createdByUserId: user.InternalId);

        return true;
    }

    public async Task<CurrentUserDto> GetCurrentUserAsync(ClaimsPrincipal principal, CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId(principal);
        var user = userId == Guid.Empty
            ? null
            : await _userRepository.GetByIdAsync(userId, cancellationToken);

        var claimFamilyId = TryGetGuidClaim(principal, "familyId");
        var tokenContext = claimFamilyId is null && user is not null
            ? await CreateAuthTokenContextAsync(user.Id, UserRole.Parent.ToString(), cancellationToken)
            : null;

        var currentUserDto = new CurrentUserDto(
            userId,
            user?.FullName ?? FindClaimValue(principal, ClaimTypes.Name),
            user?.PhoneNumber ?? FindClaimValue(principal, "phone"),
            tokenContext?.Role ?? FindClaimValue(principal, ClaimTypes.Role) ?? FindClaimValue(principal, "role"),
            claimFamilyId ?? tokenContext?.FamilyId,
            TryGetGuidClaim(principal, "familyMemberId") ?? tokenContext?.FamilyMemberId,
            TryGetGuidClaim(principal, "childProfileId") ?? tokenContext?.ChildProfileId,
            TryGetGuidClaim(principal, "teacherProfileId") ?? tokenContext?.TeacherProfileId,
            tokenContext?.AssignedChildIds ?? ParseGuidArrayClaim(FindClaimValue(principal, "assignedChildIds")));

        LogApiCall(
            nameof(GetCurrentUserAsync),
            new { UserId = userId },
            new
            {
                currentUserDto.UserId,
                currentUserDto.Role,
                currentUserDto.FamilyId,
                currentUserDto.ChildProfileId,
                currentUserDto.TeacherProfileId
            });

        return currentUserDto;
    }

    private void LogApiCall(string methodName, object? request, object? response, long createdByUserId = 0)
    {
        _apiLogService.Log(
            methodName,
            request is null ? null : JsonSerializer.Serialize(request),
            response is null ? null : JsonSerializer.Serialize(response),
            createdByUserId: createdByUserId);
    }

    private static object CreateAuthResponseLog(AuthResponse response)
    {
        return new
        {
            response.Role,
            response.User.UserId,
            response.User.PhoneNumber,
            HasAccessToken = !string.IsNullOrWhiteSpace(response.AccessToken),
            HasRefreshToken = !string.IsNullOrWhiteSpace(response.RefreshToken)
        };
    }

    // Credential lockout (R2): 5 consecutive failed PIN attempts lock the account for 15 minutes.
    public const int MaxFailedLoginAttempts = 5;
    public static readonly TimeSpan LoginLockoutDuration = TimeSpan.FromMinutes(15);

    private async Task EnsureNotLockedOutAsync(User user, CancellationToken cancellationToken)
    {
        if (user.LockoutUntil is { } lockedUntil && lockedUntil > DateTime.UtcNow)
        {
            var msg = await _errorCodeService.GetMessageAsync(FamilyFirstErrorCode.Account_Locked, cancellationToken: cancellationToken);
            throw new TooManyRequestsException(FamilyFirstErrorCode.Account_Locked, msg);
        }
    }

    private Task RegisterFailedLoginAsync(User user, CancellationToken cancellationToken) =>
        _userRepository.RegisterFailedLoginAsync(
            user.InternalId,
            MaxFailedLoginAttempts,
            DateTime.UtcNow.Add(LoginLockoutDuration),
            cancellationToken);

    private static void MarkSuccessfulLogin(User user)
    {
        user.FailedLoginAttemptCount = 0;
        user.LockoutUntil = null;
        user.LastLoginAt = DateTime.UtcNow;
    }

    private async Task<AuthResponse> CreateAuthResponseAsync(User user, string role, CancellationToken cancellationToken)
    {
        var tokenContext = await CreateAuthTokenContextAsync(user.Id, role, cancellationToken);
        var accessToken = _jwtTokenService.GenerateAccessToken(user, tokenContext);
        var refreshToken = _jwtTokenService.GenerateRefreshToken();
        var refreshTokenHash = _jwtTokenService.HashToken(refreshToken);

        await _refreshTokenRepository.AddAsync(
            new RefreshToken
            {
                UserId = user.InternalId,
                Token = refreshTokenHash,
                ExpiresAt = DateTime.UtcNow.AddDays(RefreshTokenExpiryDays),
                IsRevoked = false
            },
            cancellationToken);

        return new AuthResponse(accessToken, refreshToken, CreateUserDto(user, tokenContext.Role), tokenContext.Role);
    }

    private async Task<AuthTokenContext> CreateAuthTokenContextAsync(Guid userId, string fallbackRole, CancellationToken cancellationToken)
    {
        var membership = await _familyMemberRepository.GetPrimaryActiveMembershipForUserAsync(userId, cancellationToken);

        if (membership is null)
        {
            return new AuthTokenContext(fallbackRole, null, null, null, null, Array.Empty<Guid>());
        }

        Guid? childProfileId = null;
        Guid? teacherProfileId = null;
        IReadOnlyCollection<Guid> assignedChildIds = Array.Empty<Guid>();

        if (membership.Role == UserRole.Child)
        {
            childProfileId = (await _childProfileRepository.GetByFamilyMemberIdAsync(membership.Id, cancellationToken))?.Id;
        }

        if (membership.Role == UserRole.Teacher)
        {
            teacherProfileId = (await _teacherProfileRepository.GetByFamilyMemberIdAsync(membership.Id, cancellationToken))?.Id;

            if (teacherProfileId.HasValue)
            {
                assignedChildIds = await _teacherChildAssignmentRepository.ListActiveChildIdsByTeacherProfileIdAsync(
                    teacherProfileId.Value,
                    cancellationToken);
            }
        }

        return new AuthTokenContext(
            membership.Role.ToString(),
            membership.Family?.Id,
            membership.Id,
            childProfileId,
            teacherProfileId,
            assignedChildIds);
    }

    public static Guid GetCurrentUserId(ClaimsPrincipal principal)
    {
        var subject = FindClaimValue(principal, ClaimTypes.NameIdentifier) ?? FindClaimValue(principal, "sub");

        return Guid.TryParse(subject, out var userId) ? userId : Guid.Empty;
    }

    private static UserDto CreateUserDto(User user, string role)
    {
        return new UserDto(
            user.Id,
            user.PhoneNumber,
            user.CountryCode,
            user.FullName,
            user.Email,
            user.ProfilePhotoUrl,
            user.IsPhoneVerified,
            user.IsActive,
            user.PreferredLanguage,
            role);
    }

    private static readonly Lazy<string> DummyPinHash = new(() => Common.Security.PinHasher.Hash("000000"));

    private static string FormatIndiaTime(DateTime utc)
    {
        var india = utc.AddHours(5).AddMinutes(30);
        return india.ToString("h:mm tt 'on' d MMM", System.Globalization.CultureInfo.InvariantCulture) + " (IST)";
    }

    private static string HashPin(string pin) => Common.Security.PinHasher.Hash(pin);

    private static bool VerifyPin(string pin, string pinHash) => Common.Security.PinHasher.Verify(pin, pinHash);

    // India-only (founder decision 2026-11-22): the country code is always +91; the request's
    // CountryCode is validated to "+91" and otherwise ignored.
    private static string NormalizePhoneNumber(string phoneNumber, string countryCode)
    {
        return Common.Models.IndianPhoneNumber.Normalize(phoneNumber);
    }

    private static string MaskPhoneNumber(string phoneNumber)
    {
        if (string.IsNullOrWhiteSpace(phoneNumber) || phoneNumber.Length <= 4)
        {
            return phoneNumber;
        }

        return $"{phoneNumber[..Math.Min(4, phoneNumber.Length)]}****{phoneNumber[^2..]}";
    }

    private static Guid? TryGetGuidClaim(ClaimsPrincipal principal, string claimType)
    {
        var claimValue = FindClaimValue(principal, claimType);

        return Guid.TryParse(claimValue, out var value) ? value : null;
    }

    public async Task<AuthResponse> LoginWithPinAsync(LoginWithPinRequest request, CancellationToken cancellationToken)
    {
        var phoneNumber = NormalizePhoneNumber(request.PhoneNumber, request.CountryCode);
        var invalidMsg = await _errorCodeService.GetMessageAsync(FamilyFirstErrorCode.Invalid_User, cancellationToken: cancellationToken);

        var user = await _userRepository.GetByPhoneNumberAsync(phoneNumber, cancellationToken);
        if (user is null)
        {
            // Same work as a real check so an unknown number cannot be told apart by response time.
            VerifyPin(request.Pin, DummyPinHash.Value);
            throw new UnauthorizedAccessException(invalidMsg);
        }

        await EnsureNotLockedOutAsync(user, cancellationToken);

        if (string.IsNullOrWhiteSpace(user.PinHash) || !VerifyPin(request.Pin, user.PinHash))
        {
            await RegisterFailedLoginAsync(user, cancellationToken);
            throw new UnauthorizedAccessException(invalidMsg);
        }

        if (!user.IsActive)
        {
            throw new UnauthorizedAccessException(invalidMsg);
        }

        MarkSuccessfulLogin(user);
        await _userRepository.UpdateAsync(user, cancellationToken);

        var membership = await _familyMemberRepository.GetPrimaryActiveMembershipForUserAsync(user.Id, cancellationToken);
        var role = membership?.Role.ToString() ?? UserRole.Parent.ToString();

        var authResponse = await CreateAuthResponseAsync(user, role, cancellationToken);

        LogApiCall(
            nameof(LoginWithPinAsync),
            new { PhoneNumber = MaskPhoneNumber(phoneNumber), Role = role },
            CreateAuthResponseLog(authResponse));

        return authResponse;
    }

    private static string? FindClaimValue(ClaimsPrincipal principal, string claimType)
    {
        return principal.FindFirst(claimType)?.Value;
    }

    private static IReadOnlyCollection<Guid> ParseGuidArrayClaim(string? claimValue)
    {
        if (string.IsNullOrWhiteSpace(claimValue))
        {
            return Array.Empty<Guid>();
        }

        return claimValue
            .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .Select(value => Guid.TryParse(value, out var guid) ? guid : Guid.Empty)
            .Where(value => value != Guid.Empty)
            .ToArray();
    }
}
