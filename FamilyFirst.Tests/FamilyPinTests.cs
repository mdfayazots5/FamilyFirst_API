using FamilyFirst.Application.Common.Exceptions;
using FamilyFirst.Application.Common.Security;
using FamilyFirst.Application.DTOs.Admin;
using FamilyFirst.Application.DTOs.Family;
using FamilyFirst.Application.Services.Implementations;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Application.Validators;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;
using FluentAssertions;
using Moq;

namespace FamilyFirst.Tests;

/// <summary>
/// FF-174: only the FamilyAdmin adds members and sets their first PIN; the SuperAdmin adds a family with its
/// FamilyAdmin and first PIN. All mock-based.
/// </summary>
public sealed class FamilyPinTests
{
    private static readonly Guid FamilyId = Guid.NewGuid();

    [Fact]
    public async Task FamilyAdmin_adds_a_member_with_a_hashed_first_pin()
    {
        var setup = new Setup(UserRole.FamilyAdmin);
        User? saved = null;
        setup.Members.Setup(r => r.AddWithRoleProfileAsync(It.IsAny<FamilyMember>(), It.IsAny<ChildProfile?>(), It.IsAny<TeacherProfile?>(), default))
            .Callback<FamilyMember, ChildProfile?, TeacherProfile?, CancellationToken>((m, _, _, _) => saved = m.User)
            .Returns(Task.CompletedTask);

        await setup.Service().AddMemberAsync(setup.Caller.User!.Id, FamilyId,
            new AddMemberRequest { PhoneNumber = "9111111111", FullName = "Asha Rao", Role = UserRole.Parent, LinkType = "Mother", Pin = "480213" }, default);

        saved.Should().NotBeNull();
        saved!.PinHash.Should().NotBeNullOrEmpty().And.NotContain("480213");
        PinHasher.Verify("480213", saved.PinHash!).Should().BeTrue();
        saved.PinChangedAt.Should().BeNull("the member may change the shared PIN straight away");
    }

    [Fact]
    public async Task An_existing_account_keeps_its_own_pin_when_added_to_another_family()
    {
        var setup = new Setup(UserRole.FamilyAdmin);
        var existing = new User { InternalId = 77, PhoneNumber = "+919111111111", FullName = "Old", PinHash = PinHasher.Hash("902468") };
        var before = existing.PinHash;
        setup.Users.Setup(r => r.GetByPhoneNumberAsync("+919111111111", default)).ReturnsAsync(existing);

        await setup.Service().AddMemberAsync(setup.Caller.User!.Id, FamilyId,
            new AddMemberRequest { PhoneNumber = "9111111111", FullName = "Asha Rao", Role = UserRole.Parent, LinkType = "Mother", Pin = "480213" }, default);

        existing.PinHash.Should().Be(before);
    }

    [Theory]
    [InlineData(UserRole.Parent)]
    [InlineData(UserRole.Teacher)]
    [InlineData(UserRole.Child)]
    [InlineData(UserRole.Elder)]
    public async Task Only_the_FamilyAdmin_can_add_a_member_or_set_a_pin(UserRole callerRole)
    {
        var setup = new Setup(callerRole);

        Func<Task> add = () => setup.Service().AddMemberAsync(setup.Caller.User!.Id, FamilyId,
            new AddMemberRequest { PhoneNumber = "9111111111", FullName = "Asha Rao", Role = UserRole.Child, LinkType = "Son", Pin = "480213" }, default);
        Func<Task> setPin = () => setup.Service().SetMemberPinAsync(setup.Caller.User!.Id, FamilyId, setup.Target.Id, new SetMemberPinRequest { Pin = "480213" }, default);

        await add.Should().ThrowAsync<ForbiddenAccessException>();
        await setPin.Should().ThrowAsync<ForbiddenAccessException>();
    }

    [Theory]
    [InlineData(UserRole.Parent)]
    [InlineData(UserRole.Teacher)]
    [InlineData(UserRole.Child)]
    [InlineData(UserRole.Elder)]
    public async Task FamilyAdmin_sets_the_pin_of_any_member_and_it_clears_lockout_and_the_daily_limit(UserRole targetRole)
    {
        var setup = new Setup(UserRole.FamilyAdmin, targetRole);
        setup.Target.User!.FailedLoginAttemptCount = 4;
        setup.Target.User.LockoutUntil = DateTime.UtcNow.AddMinutes(5);
        setup.Target.User.PinChangedAt = DateTime.UtcNow;

        var done = await setup.Service().SetMemberPinAsync(setup.Caller.User!.Id, FamilyId, setup.Target.Id, new SetMemberPinRequest { Pin = "480213" }, default);

        done.Should().BeTrue();
        PinHasher.Verify("480213", setup.Target.User.PinHash!).Should().BeTrue();
        setup.Target.User.FailedLoginAttemptCount.Should().Be(0);
        setup.Target.User.LockoutUntil.Should().BeNull();
        setup.Target.User.PinChangedAt.Should().BeNull();
    }

    [Fact]
    public async Task FamilyAdmin_cannot_use_the_member_pin_endpoint_on_their_own_account()
    {
        var setup = new Setup(UserRole.FamilyAdmin, UserRole.FamilyAdmin);
        setup.Target.User = setup.Caller.User; // same person
        Func<Task> act = () => setup.Service().SetMemberPinAsync(setup.Caller.User!.Id, FamilyId, setup.Target.Id, new SetMemberPinRequest { Pin = "480213" }, default);
        await act.Should().ThrowAsync<ValidationException>();
    }

    [Fact]
    public void Add_member_needs_a_valid_six_digit_pin()
    {
        var validator = new AddMemberRequestValidator();
        AddMemberRequest With(string pin) => new() { PhoneNumber = "9111111111", FullName = "Asha Rao", Role = UserRole.Parent, LinkType = "Mother", Pin = pin };

        validator.Validate(With("480213")).IsValid.Should().BeTrue();
        validator.Validate(With("4802")).IsValid.Should().BeFalse();
        validator.Validate(With("111111")).IsValid.Should().BeFalse();
        validator.Validate(With("")).IsValid.Should().BeFalse();
    }

    // ---- SuperAdmin adds a family ----

    [Fact]
    public async Task SuperAdmin_adds_a_family_with_its_FamilyAdmin_and_a_hashed_pin()
    {
        var setup = new Setup(UserRole.FamilyAdmin);
        User? admin = null;
        setup.Families.Setup(r => r.GetPlanByCodeAsync("free_trial", default)).ReturnsAsync(new Plan { InternalId = 1, TrialDays = 14 });
        setup.Families.Setup(r => r.AddFamilyWithNewAdminAsync(It.IsAny<User>(), It.IsAny<Family>(), It.IsAny<Subscription>(), It.IsAny<FamilyMember>(), default))
            .Callback<User, Family, Subscription, FamilyMember, CancellationToken>((u, _, _, _, _) => admin = u)
            .Returns(Task.CompletedTask);

        var response = await setup.Service().AdminCreateFamilyAsync("SuperAdmin",
            new AdminCreateFamilyRequest { FamilyName = "QA Rao Family", City = "Pune", AdminName = "Ravi Rao", AdminPhoneNumber = "9222222222", Pin = "480213" }, default);

        response.FamilyName.Should().Be("QA Rao Family");
        admin.Should().NotBeNull();
        admin!.PhoneNumber.Should().Be("+919222222222");
        PinHasher.Verify("480213", admin.PinHash!).Should().BeTrue();
        setup.Families.Verify(r => r.AddFamilyWithNewAdminAsync(It.IsAny<User>(),
            It.Is<Family>(f => f.FamilyName == "QA Rao Family"), It.IsAny<Subscription>(),
            It.Is<FamilyMember>(m => m.Role == UserRole.FamilyAdmin), default), Times.Once);
    }

    [Theory]
    [InlineData("FamilyAdmin")]
    [InlineData("Parent")]
    [InlineData(null)]
    public async Task Only_the_SuperAdmin_can_add_a_family_or_reset_a_FamilyAdmin_pin(string? role)
    {
        var setup = new Setup(UserRole.FamilyAdmin);
        Func<Task> add = () => setup.Service().AdminCreateFamilyAsync(role,
            new AdminCreateFamilyRequest { FamilyName = "QA", AdminName = "Ravi Rao", AdminPhoneNumber = "9222222222", Pin = "480213" }, default);
        Func<Task> reset = () => setup.Service().AdminSetFamilyAdminPinAsync(role, FamilyId, new SetMemberPinRequest { Pin = "480213" }, default);

        await add.Should().ThrowAsync<ForbiddenAccessException>();
        await reset.Should().ThrowAsync<ForbiddenAccessException>();
    }

    [Fact]
    public async Task An_already_registered_number_cannot_become_a_new_family_admin()
    {
        var setup = new Setup(UserRole.FamilyAdmin);
        setup.Users.Setup(r => r.GetByPhoneNumberAsync("+919222222222", default)).ReturnsAsync(new User { PhoneNumber = "+919222222222" });

        Func<Task> act = () => setup.Service().AdminCreateFamilyAsync("SuperAdmin",
            new AdminCreateFamilyRequest { FamilyName = "QA", AdminName = "Ravi Rao", AdminPhoneNumber = "9222222222", Pin = "480213" }, default);

        await act.Should().ThrowAsync<ConflictException>();
        setup.Families.Verify(r => r.AddFamilyWithNewAdminAsync(It.IsAny<User>(), It.IsAny<Family>(), It.IsAny<Subscription>(), It.IsAny<FamilyMember>(), default), Times.Never);
    }

    [Fact]
    public async Task SuperAdmin_resets_the_FamilyAdmin_pin_and_clears_lockout_and_the_daily_limit()
    {
        var setup = new Setup(UserRole.FamilyAdmin);
        var adminUser = setup.Caller.User!;
        adminUser.FailedLoginAttemptCount = 3;
        adminUser.LockoutUntil = DateTime.UtcNow.AddMinutes(9);
        adminUser.PinChangedAt = DateTime.UtcNow;
        setup.Families.Setup(r => r.GetByIdAsync(FamilyId, default)).ReturnsAsync(new Family { FamilyName = "QA" });
        setup.Members.Setup(r => r.ListActiveByFamilyAsync(FamilyId, default)).ReturnsAsync(new[] { setup.Caller, setup.Target });

        var done = await setup.Service().AdminSetFamilyAdminPinAsync("SuperAdmin", FamilyId, new SetMemberPinRequest { Pin = "480213" }, default);

        done.Should().BeTrue();
        PinHasher.Verify("480213", adminUser.PinHash!).Should().BeTrue();
        adminUser.FailedLoginAttemptCount.Should().Be(0);
        adminUser.LockoutUntil.Should().BeNull();
        adminUser.PinChangedAt.Should().BeNull();
    }

    [Fact]
    public void Add_family_request_needs_name_admin_mobile_and_a_valid_pin()
    {
        var validator = new AdminCreateFamilyRequestValidator();
        AdminCreateFamilyRequest With(string pin, string phone = "9222222222") =>
            new() { FamilyName = "QA Rao Family", City = "Pune", AdminName = "Ravi Rao", AdminPhoneNumber = phone, Pin = pin };

        validator.Validate(With("480213")).IsValid.Should().BeTrue();
        validator.Validate(With("480213", "123")).IsValid.Should().BeFalse();
        validator.Validate(With("123456")).IsValid.Should().BeFalse();
        validator.Validate(With("4802")).IsValid.Should().BeFalse();
    }

    private sealed class Setup
    {
        private readonly Dictionary<Type, Mock> _mocks = [];

        public FamilyMember Caller { get; }
        public FamilyMember Target { get; }
        public Mock<IUserRepository> Users => Mock<IUserRepository>();
        public Mock<IFamilyMemberRepository> Members => Mock<IFamilyMemberRepository>();
        public Mock<IFamilyRepository> Families => Mock<IFamilyRepository>();

        public Setup(UserRole callerRole, UserRole targetRole = UserRole.Child)
        {
            Caller = new FamilyMember { Role = callerRole, IsActive = true, FamilyId = 7, Family = new Family { InternalId = 7 }, User = new User { InternalId = 1, PhoneNumber = "+919000000001", FullName = "Caller" } };
            Target = new FamilyMember { Role = targetRole, IsActive = true, FamilyId = 7, User = new User { InternalId = 2, PhoneNumber = "+919000000002", FullName = "Target" } };

            Members.Setup(r => r.GetActiveByFamilyAndUserAsync(FamilyId, Caller.User!.Id, default)).ReturnsAsync(Caller);
            Members.Setup(r => r.GetByIdAsync(Target.Id, default)).ReturnsAsync(Target);
            Members.Setup(r => r.GetByIdForFamilyAsync(Target.Id, It.IsAny<long>(), default)).ReturnsAsync(Target);
            Families.Setup(r => r.GetByIdAsync(FamilyId, default)).ReturnsAsync(new Family { FamilyName = "QA" });
            Mock<IMasterDataResolver>().Setup(r => r.ResolveAsync(It.IsAny<MasterDataCodes>(), It.IsAny<string>(), It.IsAny<long>(), It.IsAny<CancellationToken>())).ReturnsAsync(1L);
            Families.Setup(r => r.ExistsByJoinCodeAsync(It.IsAny<string>(), default)).ReturnsAsync(false);
            Mock<IPermissionService>().Setup(s => s.CheckAsync(It.IsAny<UserRole>(), It.IsAny<FamilyFirstModule>(), It.IsAny<FamilyFirstPermission>(), default)).ReturnsAsync(true);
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

        public FamilyService Service() => new(Get<IFamilyRepository>(), Get<IFamilyMemberRepository>(), Get<IFeedbackRepository>(),
            Get<IChildProfileRepository>(), Get<ITeacherProfileRepository>(), Get<IUserRepository>(),
            Get<IApiLogService>(), Get<IPermissionService>(), Get<IErrorCodeService>(), Get<IMasterDataResolver>());
    }
}
