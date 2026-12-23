using FamilyFirst.Application.Common.Exceptions;
using FamilyFirst.Application.Common.Security;
using FamilyFirst.Application.DTOs.Auth;
using FamilyFirst.Application.Services.Implementations;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Application.Validators;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;
using FluentAssertions;
using Moq;

namespace FamilyFirst.Tests;

/// <summary>
/// FF-174 authentication rules: one sign-in (mobile number + 6-digit PIN) for every role, credential lockout,
/// generic errors, inactive-user rejection, counter reset on success, own PIN change at most once per 24 hours.
/// </summary>
public sealed class AuthSecurityTests
{
    private const string Pin = "258014";
    private const string Phone = "9000000099";

    private static LoginWithPinRequest Login(string pin, string phone = Phone) => new(phone, "+91", pin);

    [Theory]
    [InlineData(UserRole.SuperAdmin)]
    [InlineData(UserRole.FamilyAdmin)]
    [InlineData(UserRole.Parent)]
    [InlineData(UserRole.Teacher)]
    [InlineData(UserRole.Child)]
    [InlineData(UserRole.Elder)]
    public async Task Every_role_signs_in_with_mobile_number_and_pin_and_the_failure_counter_resets(UserRole role)
    {
        var setup = new Setup(role);
        setup.User.FailedLoginAttemptCount = 3;

        var response = await setup.Auth().LoginWithPinAsync(Login(Pin), default);

        response.AccessToken.Should().Be("access-token");
        response.Role.Should().Be(role.ToString());
        setup.Users.Verify(r => r.UpdateAsync(It.Is<User>(u => u.FailedLoginAttemptCount == 0 && u.LockoutUntil == null), default), Times.Once);
        setup.Users.Verify(r => r.RegisterFailedLoginAsync(It.IsAny<long>(), It.IsAny<int>(), It.IsAny<DateTime>(), default), Times.Never);
    }

    [Theory]
    [InlineData("9000000099")]
    [InlineData("+919000000099")]
    public async Task Mobile_number_may_be_typed_with_or_without_the_country_code(string phone)
    {
        var setup = new Setup(UserRole.Parent);
        var response = await setup.Auth().LoginWithPinAsync(Login(Pin, phone), default);
        response.AccessToken.Should().Be("access-token");
    }

    [Fact]
    public async Task Wrong_pin_records_one_atomic_failure_with_the_documented_policy_and_the_generic_message()
    {
        var setup = new Setup(UserRole.Child);
        var before = DateTime.UtcNow;

        Func<Task> act = () => setup.Auth().LoginWithPinAsync(Login("135790"), default);

        (await act.Should().ThrowAsync<UnauthorizedAccessException>()).WithMessage(FamilyFirstErrorCode.Invalid_User.ToString());
        setup.Users.Verify(r => r.RegisterFailedLoginAsync(
            setup.User.InternalId,
            AuthService.MaxFailedLoginAttempts,
            It.Is<DateTime>(until => until >= before.Add(AuthService.LoginLockoutDuration) && until <= DateTime.UtcNow.Add(AuthService.LoginLockoutDuration)),
            default), Times.Once);
        AuthService.MaxFailedLoginAttempts.Should().Be(5);
        AuthService.LoginLockoutDuration.Should().Be(TimeSpan.FromMinutes(15));
    }

    [Fact]
    public async Task An_unknown_number_gets_the_same_message_as_a_wrong_pin_and_no_lockout_is_recorded()
    {
        var setup = new Setup(UserRole.Child);
        Func<Task> act = () => setup.Auth().LoginWithPinAsync(Login(Pin, "9111111111"), default);

        (await act.Should().ThrowAsync<UnauthorizedAccessException>()).WithMessage(FamilyFirstErrorCode.Invalid_User.ToString());
        setup.Users.Verify(r => r.RegisterFailedLoginAsync(It.IsAny<long>(), It.IsAny<int>(), It.IsAny<DateTime>(), default), Times.Never);
    }

    [Fact]
    public async Task An_account_with_no_pin_cannot_sign_in()
    {
        var setup = new Setup(UserRole.Parent);
        setup.User.PinHash = null;
        Func<Task> act = () => setup.Auth().LoginWithPinAsync(Login(Pin), default);
        await act.Should().ThrowAsync<UnauthorizedAccessException>();
    }

    [Fact]
    public async Task Locked_account_is_refused_with_Account_Locked_even_for_the_correct_pin()
    {
        var setup = new Setup(UserRole.Parent);
        setup.User.LockoutUntil = DateTime.UtcNow.AddMinutes(10);

        Func<Task> act = () => setup.Auth().LoginWithPinAsync(Login(Pin), default);

        (await act.Should().ThrowAsync<TooManyRequestsException>()).Which.ErrorCode.Should().Be(FamilyFirstErrorCode.Account_Locked);
        setup.Users.Verify(r => r.RegisterFailedLoginAsync(It.IsAny<long>(), It.IsAny<int>(), It.IsAny<DateTime>(), default), Times.Never);
        setup.Users.Verify(r => r.UpdateAsync(It.IsAny<User>(), default), Times.Never);
    }

    [Fact]
    public async Task Expired_lockout_no_longer_blocks_sign_in()
    {
        var setup = new Setup(UserRole.Parent);
        setup.User.LockoutUntil = DateTime.UtcNow.AddSeconds(-1);
        var response = await setup.Auth().LoginWithPinAsync(Login(Pin), default);
        response.AccessToken.Should().Be("access-token");
    }

    [Fact]
    public async Task Inactive_user_cannot_sign_in_even_with_the_correct_pin()
    {
        var setup = new Setup(UserRole.Parent);
        setup.User.IsActive = false;
        Func<Task> act = () => setup.Auth().LoginWithPinAsync(Login(Pin), default);
        (await act.Should().ThrowAsync<UnauthorizedAccessException>()).WithMessage(FamilyFirstErrorCode.Invalid_User.ToString());
    }

    // ---- Own PIN change: once per 24 hours (FF-174) ----

    [Fact]
    public async Task First_own_pin_change_succeeds_and_stamps_the_change_time()
    {
        var setup = new Setup(UserRole.Parent);
        var before = DateTime.UtcNow;

        var changed = await setup.Auth().SetPinAsync(setup.User.Id, new SetPinRequest { Pin = "480213", CurrentPin = Pin }, default);

        changed.Should().BeTrue();
        setup.User.PinChangedAt.Should().NotBeNull().And.BeOnOrAfter(before);
        PinHasher.Verify("480213", setup.User.PinHash!).Should().BeTrue();
    }

    [Fact]
    public async Task A_second_change_within_24_hours_is_refused_with_a_validation_error_and_the_pin_is_unchanged()
    {
        var setup = new Setup(UserRole.Parent);
        setup.User.PinChangedAt = DateTime.UtcNow.AddHours(-23);
        var oldHash = setup.User.PinHash;

        Func<Task> act = () => setup.Auth().SetPinAsync(setup.User.Id, new SetPinRequest { Pin = "480213", CurrentPin = Pin }, default);

        var error = (await act.Should().ThrowAsync<ValidationException>()).Which;
        error.Errors.Should().ContainKey(nameof(SetPinRequest.Pin));
        error.Errors[nameof(SetPinRequest.Pin)].Single().Should().Contain("once in 24 hours");
        setup.User.PinHash.Should().Be(oldHash);
    }

    [Fact]
    public async Task A_change_is_allowed_again_after_24_hours()
    {
        var setup = new Setup(UserRole.Parent);
        setup.User.PinChangedAt = DateTime.UtcNow.AddHours(-24).AddMinutes(-1);

        var changed = await setup.Auth().SetPinAsync(setup.User.Id, new SetPinRequest { Pin = "480213", CurrentPin = Pin }, default);

        changed.Should().BeTrue();
    }

    [Fact]
    public async Task An_admin_reset_clears_the_limit_so_the_member_can_change_the_pin_at_once()
    {
        var setup = new Setup(UserRole.Parent);
        setup.User.PinChangedAt = null; // what SetMemberPinAsync / AdminSetFamilyAdminPinAsync leave behind

        var changed = await setup.Auth().SetPinAsync(setup.User.Id, new SetPinRequest { Pin = "480213", CurrentPin = Pin }, default);

        changed.Should().BeTrue();
    }

    [Fact]
    public async Task Changing_the_pin_needs_the_current_pin()
    {
        var setup = new Setup(UserRole.Parent);
        Func<Task> act = () => setup.Auth().SetPinAsync(setup.User.Id, new SetPinRequest { Pin = "480213", CurrentPin = "999111" }, default);
        (await act.Should().ThrowAsync<ValidationException>()).Which.Errors.Should().ContainKey(nameof(SetPinRequest.CurrentPin));
    }

    // ---- PIN rules ----

    [Theory]
    [InlineData("258014", true)]
    [InlineData("000001", true)]
    [InlineData("111111", false)]
    [InlineData("123456", false)]
    [InlineData("654321", false)]
    [InlineData("2580", false)]
    [InlineData("2580147", false)]
    [InlineData("25801a", false)]
    [InlineData("", false)]
    public void Set_pin_rules_are_six_digits_not_all_the_same_and_not_a_plain_sequence(string pin, bool valid)
    {
        new SetPinRequestValidator().Validate(new SetPinRequest { Pin = pin }).IsValid.Should().Be(valid);
        new SetMemberPinRequestValidator().Validate(new FamilyFirst.Application.DTOs.Family.SetMemberPinRequest { Pin = pin }).IsValid.Should().Be(valid);
    }

    [Theory]
    [InlineData("258014", true)]
    [InlineData("123456", true)] // sign-in only checks the shape; trivial PINs are refused when set, never revealed at sign-in
    [InlineData("2580", false)]
    [InlineData("abcdef", false)]
    public void Login_request_needs_a_valid_mobile_number_and_a_six_digit_pin(string pin, bool valid)
    {
        new LoginWithPinRequestValidator().Validate(Login(pin)).IsValid.Should().Be(valid);
    }

    [Fact]
    public void Login_request_refuses_a_number_that_is_not_an_indian_mobile()
    {
        new LoginWithPinRequestValidator().Validate(Login(Pin, "12345")).IsValid.Should().BeFalse();
    }

    [Fact]
    public void Pin_hasher_is_salted_and_verifies_only_the_original_secret()
    {
        var first = PinHasher.Hash(Pin);
        var second = PinHasher.Hash(Pin);
        first.Should().NotBe(second, "each hash carries its own random salt");
        PinHasher.Verify(Pin, first).Should().BeTrue();
        PinHasher.Verify("258015", first).Should().BeFalse();
        PinHasher.Verify(Pin, "not-a-hash").Should().BeFalse();
    }

    private sealed class Setup
    {
        private readonly Dictionary<Type, Mock> _mocks = [];
        public User User { get; }
        public Mock<IUserRepository> Users => Mock<IUserRepository>();

        public Setup(UserRole role)
        {
            User = new User
            {
                InternalId = 42,
                PhoneNumber = "+919000000099",
                PinHash = PinHasher.Hash(Pin),
                IsActive = true,
            };
            var membership = new FamilyMember { Role = role, UserId = User.InternalId, FamilyId = 7, Family = new Family { InternalId = 7 } };

            Users.Setup(r => r.GetByIdAsync(User.Id, default)).ReturnsAsync(User);
            Users.Setup(r => r.GetByPhoneNumberAsync(User.PhoneNumber, default)).ReturnsAsync(User);
            Mock<IFamilyMemberRepository>().Setup(r => r.GetPrimaryActiveMembershipForUserAsync(User.Id, default)).ReturnsAsync(membership);
            Mock<IJwtTokenService>().Setup(s => s.GenerateAccessToken(It.IsAny<User>(), It.IsAny<AuthTokenContext>())).Returns("access-token");
            Mock<IJwtTokenService>().Setup(s => s.GenerateRefreshToken()).Returns("refresh-token");
            Mock<IJwtTokenService>().Setup(s => s.HashToken(It.IsAny<string>())).Returns("hash");
            Mock<IErrorCodeService>().Setup(s => s.GetMessageAsync(It.IsAny<FamilyFirstErrorCode>(), It.IsAny<int>(), default))
                .ReturnsAsync((FamilyFirstErrorCode code, int _, CancellationToken _) => code.ToString());
        }

        public Mock<T> Mock<T>() where T : class
        {
            if (!_mocks.TryGetValue(typeof(T), out var mock))
                _mocks.Add(typeof(T), mock = new Mock<T>());
            return (Mock<T>)mock;
        }

        private T Get<T>() where T : class => Mock<T>().Object;

        public AuthService Auth() => new(Get<IUserRepository>(), Get<IRefreshTokenRepository>(), Get<IFamilyMemberRepository>(),
            Get<IChildProfileRepository>(), Get<ITeacherProfileRepository>(), Get<ITeacherChildAssignmentRepository>(),
            Get<IJwtTokenService>(), Get<IApiLogService>(), Get<IErrorCodeService>());
    }
}
