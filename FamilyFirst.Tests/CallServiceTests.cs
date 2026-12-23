using FamilyFirst.Application.Common.Exceptions;
using FamilyFirst.Application.DTOs.Notification;
using FamilyFirst.Application.Services.Implementations;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;
using FluentAssertions;
using Moq;

namespace FamilyFirst.Tests;

/// <summary>FF-175 family voice call rules. Mock-based; the audio itself is peer to peer and not tested here.</summary>
public sealed class CallServiceTests
{
    [Theory]
    [InlineData(UserRole.FamilyAdmin)]
    [InlineData(UserRole.Parent)]
    [InlineData(UserRole.Child)]
    [InlineData(UserRole.Elder)]
    public async Task Members_of_the_same_family_can_call_each_other(UserRole callerRole)
    {
        var s = new Setup(callerRole, UserRole.Parent);
        s.Registry.Connected(s.Callee.Id);

        var result = await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default);

        result.CalleeOnline.Should().BeTrue();
        result.Session.Status.Should().Be(CallStatus.Ringing);
        result.Session.CallerName.Should().Be("Asha Rao");
        s.Calls.Verify(r => r.AddAsync(It.Is<VoiceCall>(c => c.Status == CallStatus.Ringing && c.FamilyId == 7 && c.CallerUserId == 1 && c.CalleeUserId == 2), default), Times.Once);
    }

    [Theory]
    [InlineData(UserRole.Teacher, UserRole.Parent)]
    [InlineData(UserRole.SuperAdmin, UserRole.Parent)]
    [InlineData(UserRole.Parent, UserRole.Teacher)]
    public async Task Teacher_and_SuperAdmin_cannot_call_or_be_called(UserRole callerRole, UserRole calleeRole)
    {
        var s = new Setup(callerRole, calleeRole);
        s.Registry.Connected(s.Callee.Id);

        Func<Task> act = () => s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default);

        await act.Should().ThrowAsync<ForbiddenAccessException>();
        s.Calls.Verify(r => r.AddAsync(It.IsAny<VoiceCall>(), default), Times.Never);
    }

    [Fact]
    public async Task A_member_of_another_family_cannot_be_called()
    {
        var s = new Setup(UserRole.Parent, UserRole.Parent);
        s.Members.Setup(r => r.GetActiveByFamilyAndUserAsync(s.FamilyGuid, s.Callee.Id, default)).ReturnsAsync((FamilyMember?)null);

        Func<Task> act = () => s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default);

        await act.Should().ThrowAsync<ForbiddenAccessException>();
    }

    [Fact]
    public async Task Calling_yourself_or_nobody_is_refused()
    {
        var s = new Setup(UserRole.Parent, UserRole.Parent);
        await FluentActions.Awaiting(() => s.Service().StartAsync(s.Caller.Id, s.Caller.Id, default)).Should().ThrowAsync<ForbiddenAccessException>();
        await FluentActions.Awaiting(() => s.Service().StartAsync(s.Caller.Id, Guid.Empty, default)).Should().ThrowAsync<ForbiddenAccessException>();
    }

    [Fact]
    public async Task Inactive_user_cannot_call_or_be_called()
    {
        var s = new Setup(UserRole.Parent, UserRole.Parent);
        s.Callee.IsActive = false;
        await FluentActions.Awaiting(() => s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default)).Should().ThrowAsync<ForbiddenAccessException>();
    }

    [Fact]
    public async Task A_person_already_in_a_call_is_busy()
    {
        var s = new Setup(UserRole.Parent, UserRole.Parent);
        s.Registry.Connected(s.Callee.Id);
        await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default);

        Func<Task> again = () => s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default);

        await again.Should().ThrowAsync<ConflictException>();
    }

    [Fact]
    public async Task An_offline_callee_makes_the_call_missed_at_once_with_a_notification()
    {
        var s = new Setup(UserRole.Parent, UserRole.Elder); // callee never connected

        var result = await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default);

        result.CalleeOnline.Should().BeFalse();
        result.Session.Status.Should().Be(CallStatus.Missed);
        s.Registry.GetActiveForUser(s.Caller.Id).Should().BeNull("both people are free again");
        s.Notifications.Verify(n => n.CreateAsync(It.Is<CreateNotificationRequest>(r =>
            r.RecipientUserId == s.Callee.Id && r.Title == "Missed call" && r.DeepLinkPath == $"/call/{s.Caller.Id}"), default), Times.Once);
    }

    [Fact]
    public async Task Only_the_callee_can_answer_and_the_call_log_records_it()
    {
        var s = new Setup(UserRole.Parent, UserRole.Child);
        s.Registry.Connected(s.Callee.Id);
        var call = (await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default)).Session;

        await FluentActions.Awaiting(() => s.Service().AnswerAsync(call.CallId, s.Caller.Id, default)).Should().ThrowAsync<ForbiddenAccessException>();
        var answered = await s.Service().AnswerAsync(call.CallId, s.Callee.Id, default);

        answered.Status.Should().Be(CallStatus.Answered);
        s.LastLog!.Status.Should().Be(CallStatus.Answered);
        s.LastLog.AnsweredAt.Should().NotBeNull();
    }

    [Fact]
    public async Task Decline_ends_the_call_without_a_missed_notification()
    {
        var s = new Setup(UserRole.Parent, UserRole.Child);
        s.Registry.Connected(s.Callee.Id);
        var call = (await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default)).Session;

        var declined = await s.Service().DeclineAsync(call.CallId, s.Callee.Id, default);

        declined.Status.Should().Be(CallStatus.Declined);
        s.Registry.Get(call.CallId).Should().BeNull();
        s.Notifications.Verify(n => n.CreateAsync(It.IsAny<CreateNotificationRequest>(), default), Times.Never);
    }

    [Fact]
    public async Task Ring_timeout_makes_a_ringing_call_missed_once_and_does_nothing_after_an_answer()
    {
        var s = new Setup(UserRole.Parent, UserRole.Child);
        s.Registry.Connected(s.Callee.Id);
        var ringing = (await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default)).Session;

        var timedOut = await s.Service().TimeoutAsync(ringing.CallId, default);
        timedOut!.Status.Should().Be(CallStatus.Missed);
        s.LastLog!.EndReason.Should().Be("timeout");
        (await s.Service().TimeoutAsync(ringing.CallId, default)).Should().BeNull("it already finished");
        s.Notifications.Verify(n => n.CreateAsync(It.IsAny<CreateNotificationRequest>(), default), Times.Once);

        var next = (await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default)).Session;
        await s.Service().AnswerAsync(next.CallId, s.Callee.Id, default);
        (await s.Service().TimeoutAsync(next.CallId, default)).Should().BeNull("an answered call is not missed");
    }

    [Fact]
    public async Task The_caller_can_cancel_a_ringing_call_but_the_callee_must_decline()
    {
        var s = new Setup(UserRole.Parent, UserRole.Child);
        s.Registry.Connected(s.Callee.Id);
        var call = (await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default)).Session;

        await FluentActions.Awaiting(() => s.Service().EndAsync(call.CallId, s.Callee.Id, "ended", default)).Should().ThrowAsync<ForbiddenAccessException>();
        var cancelled = await s.Service().EndAsync(call.CallId, s.Caller.Id, "ended", default);

        cancelled.Status.Should().Be(CallStatus.Missed);
        s.LastLog!.EndReason.Should().Be("cancelled");
    }

    [Fact]
    public async Task Either_party_can_end_an_answered_call_and_a_stranger_cannot()
    {
        var s = new Setup(UserRole.Parent, UserRole.Child);
        s.Registry.Connected(s.Callee.Id);
        var call = (await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default)).Session;
        await s.Service().AnswerAsync(call.CallId, s.Callee.Id, default);

        await FluentActions.Awaiting(() => s.Service().EndAsync(call.CallId, Guid.NewGuid(), "ended", default)).Should().ThrowAsync<ForbiddenAccessException>();
        var ended = await s.Service().EndAsync(call.CallId, s.Callee.Id, "ended", default);

        ended.Status.Should().Be(CallStatus.Ended);
        s.Registry.GetActiveForUser(s.Caller.Id).Should().BeNull();
    }

    [Fact]
    public async Task Signals_go_only_to_the_other_party_of_a_live_call()
    {
        var s = new Setup(UserRole.Parent, UserRole.Child);
        s.Registry.Connected(s.Callee.Id);
        var call = (await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default)).Session;

        s.Service().GetRelayTarget(call.CallId, s.Caller.Id).Should().Be(s.Callee.Id);
        s.Service().GetRelayTarget(call.CallId, s.Callee.Id).Should().Be(s.Caller.Id);
        FluentActions.Invoking(() => s.Service().GetRelayTarget(call.CallId, Guid.NewGuid())).Should().Throw<ForbiddenAccessException>();
        FluentActions.Invoking(() => s.Service().GetRelayTarget(Guid.NewGuid(), s.Caller.Id)).Should().Throw<ForbiddenAccessException>();
    }

    [Fact]
    public async Task A_dropped_connection_ends_the_users_call()
    {
        var s = new Setup(UserRole.Parent, UserRole.Child);
        s.Registry.Connected(s.Callee.Id);
        var call = (await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default)).Session;
        await s.Service().AnswerAsync(call.CallId, s.Callee.Id, default);

        var ended = await s.Service().EndForUserAsync(s.Callee.Id, "disconnected", default);

        ended!.Status.Should().Be(CallStatus.Ended);
        (await s.Service().EndForUserAsync(s.Callee.Id, "disconnected", default)).Should().BeNull();
    }

    [Fact]
    public async Task A_notification_failure_does_not_break_the_call_flow()
    {
        var s = new Setup(UserRole.Parent, UserRole.Child);
        s.Notifications.Setup(n => n.CreateAsync(It.IsAny<CreateNotificationRequest>(), default)).ThrowsAsync(new InvalidOperationException("boom"));

        var result = await s.Service().StartAsync(s.Caller.Id, s.Callee.Id, default); // offline callee -> missed + notify

        result.Session.Status.Should().Be(CallStatus.Missed);
    }

    [Fact]
    public void Presence_counts_connections_per_user()
    {
        var registry = new CallRegistry();
        var user = Guid.NewGuid();
        registry.IsOnline(user).Should().BeFalse();
        registry.Connected(user);
        registry.Connected(user);
        registry.Disconnected(user).Should().Be(1);
        registry.IsOnline(user).Should().BeTrue();
        registry.Disconnected(user).Should().Be(0);
        registry.IsOnline(user).Should().BeFalse();
        registry.Disconnected(user).Should().Be(0, "never goes below zero");
    }

    private sealed class Setup
    {
        public Guid FamilyGuid { get; } = Guid.NewGuid();
        public User Caller { get; }
        public User Callee { get; }
        public CallRegistry Registry { get; } = new();
        public Mock<IFamilyMemberRepository> Members { get; } = new();
        public Mock<IUserRepository> Users { get; } = new();
        public Mock<IVoiceCallRepository> Calls { get; } = new();
        public Mock<INotificationService> Notifications { get; } = new();
        public VoiceCall? LastLog { get; private set; }

        public Setup(UserRole callerRole, UserRole calleeRole)
        {
            Caller = new User { InternalId = 1, FullName = "Asha Rao", IsActive = true };
            Callee = new User { InternalId = 2, FullName = "Ravi Rao", IsActive = true };
            var family = new Family { InternalId = 7 };
            typeof(Family).GetProperty(nameof(Family.Id))!.SetValue(family, FamilyGuid);

            Members.Setup(r => r.GetPrimaryActiveMembershipForUserAsync(Caller.Id, default))
                .ReturnsAsync(new FamilyMember { Role = callerRole, FamilyId = 7, Family = family, UserId = 1 });
            Members.Setup(r => r.GetActiveByFamilyAndUserAsync(FamilyGuid, Callee.Id, default))
                .ReturnsAsync(new FamilyMember { Role = calleeRole, FamilyId = 7, Family = family, UserId = 2 });
            Users.Setup(r => r.GetByIdAsync(Caller.Id, default)).ReturnsAsync(Caller);
            Users.Setup(r => r.GetByIdAsync(Callee.Id, default)).ReturnsAsync(Callee);

            VoiceCall? stored = null;
            Calls.Setup(r => r.AddAsync(It.IsAny<VoiceCall>(), default))
                .Callback<VoiceCall, CancellationToken>((call, _) => { stored = call; LastLog = call; })
                .Returns(Task.CompletedTask);
            Calls.Setup(r => r.GetByIdAsync(It.IsAny<Guid>(), default)).ReturnsAsync(() => stored);
            Calls.Setup(r => r.UpdateAsync(It.IsAny<VoiceCall>(), default)).Returns(Task.CompletedTask);

            var errors = new Mock<IErrorCodeService>();
            errors.Setup(e => e.GetMessageAsync(It.IsAny<FamilyFirstErrorCode>(), It.IsAny<int>(), default))
                .ReturnsAsync((FamilyFirstErrorCode code, int _, CancellationToken _) => code.ToString());
            ErrorCodes = errors;
        }

        private Mock<IErrorCodeService> ErrorCodes { get; }

        public CallService Service() => new(Registry, Members.Object, Users.Object, Calls.Object, Notifications.Object, ErrorCodes.Object, new Mock<IApiLogService>().Object);
    }
}
