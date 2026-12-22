using FamilyFirst.Application.Common.Exceptions;
using FamilyFirst.Application.DTOs.Calendar;
using FamilyFirst.Application.DTOs.FamilyGoals;
using FamilyFirst.Application.Services.Implementations;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Application.Validators;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;
using FluentAssertions;
using Moq;

namespace FamilyFirst.Tests;

/// <summary>
/// Family goals (FF-102 MOB-004): stored as CalendarEvent rows with EventType.FamilyGoal (Tech Spec P-11).
/// </summary>
public sealed class FamilyGoalTests
{
    private static readonly DateOnly TodayIst = DateOnly.FromDateTime(DateTime.UtcNow.AddMinutes(330));

    [Theory]
    [InlineData(UserRole.Parent)]
    [InlineData(UserRole.FamilyAdmin)]
    [InlineData(UserRole.Child)]
    [InlineData(UserRole.Elder)]
    public async Task Family_roles_can_read_goals(UserRole role)
    {
        var setup = new Setup(role);
        setup.Goals.Add(setup.Goal("Picnic fund", target: 100, current: 40, deadline: TodayIst.AddDays(5)));

        var goals = await setup.Service().ListGoalsAsync(setup.UserId, setup.Family.Id, default);

        goals.Should().ContainSingle();
        var goal = goals.Single();
        goal.Title.Should().Be("Picnic fund");
        goal.TargetValue.Should().Be(100);
        goal.CurrentValue.Should().Be(40);
        goal.Unit.Should().Be("Points");
        goal.Status.Should().Be("Active");
    }

    [Fact]
    public async Task Teacher_cannot_read_goals()
    {
        var setup = new Setup(UserRole.Teacher);

        Func<Task> action = () => setup.Service().ListGoalsAsync(setup.UserId, setup.Family.Id, default);

        await action.Should().ThrowAsync<ForbiddenAccessException>();
    }

    [Theory]
    [InlineData(100, 100, 5, "Completed")]
    [InlineData(100, 120, -3, "Completed")]
    [InlineData(100, 99, -1, "Failed")]
    [InlineData(100, 0, 0, "Active")]
    public async Task Status_is_computed_from_progress_and_deadline(int target, int current, int daysFromToday, string expected)
    {
        var setup = new Setup(UserRole.Parent);
        setup.Goals.Add(setup.Goal("Goal", target, current, TodayIst.AddDays(daysFromToday)));

        var goals = await setup.Service().ListGoalsAsync(setup.UserId, setup.Family.Id, default);

        goals.Single().Status.Should().Be(expected);
    }

    [Theory]
    [InlineData(UserRole.Child)]
    [InlineData(UserRole.Elder)]
    [InlineData(UserRole.Teacher)]
    public async Task Only_parent_and_family_admin_can_create_goals(UserRole role)
    {
        var setup = new Setup(role);

        Func<Task> action = () => setup.Service().CreateGoalAsync(setup.UserId, setup.Family.Id, ValidCreate(), default);

        await action.Should().ThrowAsync<ForbiddenAccessException>();
        setup.Mock<IEventReminderRepository>().Verify(
            repo => repo.AddEventGraphAsync(It.IsAny<CalendarEvent>(), It.IsAny<IReadOnlyCollection<EventReminder>>(), default),
            Times.Never);
    }

    [Fact]
    public async Task Create_stores_a_family_goal_event_with_metadata_and_returns_it()
    {
        var setup = new Setup(UserRole.Parent);
        CalendarEvent? saved = null;
        setup.Mock<IEventReminderRepository>()
            .Setup(repo => repo.AddEventGraphAsync(It.IsAny<CalendarEvent>(), It.IsAny<IReadOnlyCollection<EventReminder>>(), default))
            .Callback<CalendarEvent, IReadOnlyCollection<EventReminder>, CancellationToken>((goal, _, _) =>
            {
                goal.Family = setup.Family;
                goal.CreatedByUser = setup.User;
                saved = goal;
                setup.Goals.Add(goal);
            })
            .Returns(Task.CompletedTask);

        var request = ValidCreate();
        var result = await setup.Service().CreateGoalAsync(setup.UserId, setup.Family.Id, request, default);

        saved.Should().NotBeNull();
        saved!.EventType.Should().Be(EventType.FamilyGoal);
        saved.IsAllDay.Should().BeTrue();
        saved.VisibilityScope.Should().Be("Family");
        saved.Description!.Length.Should().BeLessThanOrEqualTo(1024);
        result.Title.Should().Be("Sunday picnic fund");
        result.Deadline.Should().Be(request.Deadline);
        result.Reward.Should().Be("Movie night");
        result.CurrentValue.Should().Be(0);
        result.Status.Should().Be("Active");
    }

    [Fact]
    public async Task Create_rejects_a_deadline_in_the_past()
    {
        var setup = new Setup(UserRole.FamilyAdmin);
        var request = new CreateFamilyGoalRequest
        {
            Title = "Late goal",
            TargetValue = 10,
            Unit = "Books",
            Deadline = TodayIst.AddDays(-1)
        };

        Func<Task> action = () => setup.Service().CreateGoalAsync(setup.UserId, setup.Family.Id, request, default);

        await action.Should().ThrowAsync<ValidationException>();
    }

    [Fact]
    public async Task Hindi_text_fits_the_description_column()
    {
        var setup = new Setup(UserRole.Parent);
        setup.Mock<IEventReminderRepository>()
            .Setup(repo => repo.AddEventGraphAsync(It.IsAny<CalendarEvent>(), It.IsAny<IReadOnlyCollection<EventReminder>>(), default))
            .Callback<CalendarEvent, IReadOnlyCollection<EventReminder>, CancellationToken>((goal, _, _) =>
            {
                goal.Family = setup.Family;
                setup.Goals.Add(goal);
            })
            .Returns(Task.CompletedTask);
        var request = new CreateFamilyGoalRequest
        {
            Title = "परिवार का लक्ष्य",
            Description = new string('क', FamilyGoalLimits.DescriptionMaxLength),
            TargetValue = 100,
            Unit = new string('क', FamilyGoalLimits.UnitMaxLength),
            Reward = new string('क', FamilyGoalLimits.RewardMaxLength),
            Deadline = TodayIst.AddDays(3)
        };

        var result = await setup.Service().CreateGoalAsync(setup.UserId, setup.Family.Id, request, default);

        result.Description.Should().Be(request.Description);
    }

    [Fact]
    public async Task Update_changes_only_the_fields_sent()
    {
        var setup = new Setup(UserRole.Parent);
        var goal = setup.Goal("Read 20 books", target: 20, current: 5, deadline: TodayIst.AddDays(10), reward: "Book shop trip");
        setup.Goals.Add(goal);

        var result = await setup.Service().UpdateGoalAsync(
            setup.UserId, setup.Family.Id, goal.Id, new UpdateFamilyGoalRequest { CurrentValue = 20 }, default);

        result.CurrentValue.Should().Be(20);
        result.TargetValue.Should().Be(20);
        result.Title.Should().Be("Read 20 books");
        result.Reward.Should().Be("Book shop trip");
        result.Status.Should().Be("Completed");
        setup.Mock<IEventReminderRepository>().Verify(
            repo => repo.UpdateEventGraphAsync(goal, It.IsAny<IReadOnlyCollection<EventReminder>>(), default), Times.Once);
    }

    [Fact]
    public async Task Goal_endpoints_do_not_touch_ordinary_calendar_events()
    {
        var setup = new Setup(UserRole.FamilyAdmin);
        var birthday = setup.Goal("Birthday", 1, 0, TodayIst);
        birthday.EventType = EventType.Birthday;
        setup.Goals.Add(birthday);

        Func<Task> action = () => setup.Service().UpdateGoalAsync(
            setup.UserId, setup.Family.Id, birthday.Id, new UpdateFamilyGoalRequest { CurrentValue = 1 }, default);

        await action.Should().ThrowAsync<NotFoundException>();
    }

    [Fact]
    public async Task Parent_cannot_delete_another_members_goal_but_family_admin_can()
    {
        var parent = new Setup(UserRole.Parent);
        var someoneElses = parent.Goal("Shared", 10, 0, TodayIst.AddDays(2));
        someoneElses.CreatedByUser = new User();
        parent.Goals.Add(someoneElses);

        Func<Task> parentDelete = () => parent.Service().DeleteGoalAsync(parent.UserId, parent.Family.Id, someoneElses.Id, default);
        await parentDelete.Should().ThrowAsync<ForbiddenAccessException>();

        var admin = new Setup(UserRole.FamilyAdmin);
        var goal = admin.Goal("Shared", 10, 0, TodayIst.AddDays(2));
        goal.CreatedByUser = new User();
        admin.Goals.Add(goal);

        (await admin.Service().DeleteGoalAsync(admin.UserId, admin.Family.Id, goal.Id, default)).Should().BeTrue();
        admin.Mock<IEventReminderRepository>().Verify(repo => repo.SoftDeleteEventGraphAsync(goal, default), Times.Once);
    }

    [Fact]
    public async Task Calendar_endpoints_cannot_read_or_create_a_family_goal()
    {
        var setup = new Setup(UserRole.FamilyAdmin);
        var goal = setup.Goal("Picnic fund", 100, 0, TodayIst.AddDays(5));
        setup.Goals.Add(goal);
        var calendar = setup.Calendar();

        Func<Task> read = () => calendar.GetEventAsync(setup.UserId, null, setup.Family.Id, goal.Id, default);
        await read.Should().ThrowAsync<NotFoundException>();

        Func<Task> create = () => calendar.CreateEventAsync(setup.UserId, setup.Family.Id, new CreateEventRequest
        {
            EventTitle = "Sneaky goal",
            EventType = EventType.FamilyGoal,
            StartDateTime = DateTime.UtcNow.AddDays(1)
        }, default);
        await create.Should().ThrowAsync<ValidationException>();
    }

    private static CreateFamilyGoalRequest ValidCreate() => new()
    {
        Title = "  Sunday picnic fund ",
        Description = "Save points together",
        TargetValue = 100,
        Unit = "Points",
        Deadline = TodayIst.AddDays(7),
        Reward = "Movie night"
    };

    private sealed class Setup
    {
        private readonly Dictionary<Type, object> _mocks = new();

        public Setup(UserRole role)
        {
            Family = new Family { InternalId = 7, FamilyName = "Sharma" };
            User = new User { InternalId = 11 };
            Member = new FamilyMember { FamilyId = Family.InternalId, UserId = User.InternalId, Role = role, IsActive = true, Family = Family, User = User };

            Mock<IFamilyMemberRepository>()
                .Setup(repo => repo.GetActiveByFamilyAndUserAsync(Family.Id, User.Id, default))
                .ReturnsAsync(Member);
            Mock<ICalendarEventRepository>()
                .Setup(repo => repo.ListFamilyGoalsAsync(Family.Id, default))
                .ReturnsAsync(() => Goals.Where(goal => goal.EventType == EventType.FamilyGoal && goal.IsActive).ToArray());
            Mock<ICalendarEventRepository>()
                .Setup(repo => repo.GetByIdForFamilyAsync(It.IsAny<Guid>(), Family.InternalId, default))
                .ReturnsAsync((Guid id, long _, CancellationToken _) => Goals.SingleOrDefault(goal => goal.Id == id));
            Mock<IPermissionService>()
                .Setup(service => service.CheckAsync(It.IsAny<UserRole>(), It.IsAny<FamilyFirstModule>(), It.IsAny<FamilyFirstPermission>(), default))
                .ReturnsAsync(true);
            Mock<IErrorCodeService>()
                .Setup(service => service.GetMessageAsync(It.IsAny<FamilyFirstErrorCode>(), It.IsAny<int>(), default))
                .ReturnsAsync((FamilyFirstErrorCode code, int _, CancellationToken _) => code.ToString());
        }

        public Family Family { get; }

        public User User { get; }

        public FamilyMember Member { get; }

        public Guid UserId => User.Id;

        public List<CalendarEvent> Goals { get; } = new();

        public CalendarEvent Goal(string title, int target, int current, DateOnly deadline, string reward = "")
        {
            return new CalendarEvent
            {
                FamilyId = Family.InternalId,
                Family = Family,
                CreatedByUser = User,
                EventTitle = title,
                EventType = EventType.FamilyGoal,
                StartDateTime = deadline.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc),
                IsAllDay = true,
                IsActive = true,
                Description = $$"""{"description":"","targetValue":{{target}},"currentValue":{{current}},"unit":"Points","reward":"{{reward}}"}"""
            };
        }

        public FamilyGoalService Service() => new(
            Get<ICalendarEventRepository>(),
            Get<IEventReminderRepository>(),
            Get<IFamilyMemberRepository>(),
            Get<IApiLogService>(),
            Get<IPermissionService>(),
            Get<IErrorCodeService>());

        public CalendarService Calendar() => new(
            Get<ICalendarEventRepository>(),
            Get<IEventReminderRepository>(),
            Get<IFamilyMemberRepository>(),
            Get<IChildProfileRepository>(),
            Get<IApiLogService>(),
            Get<IPermissionService>(),
            Get<IErrorCodeService>(),
            Get<IMasterDataResolver>());

        public Mock<T> Mock<T>() where T : class
        {
            if (!_mocks.TryGetValue(typeof(T), out var mock))
            {
                _mocks.Add(typeof(T), mock = new Mock<T>());
            }

            return (Mock<T>)mock;
        }

        private T Get<T>() where T : class => Mock<T>().Object;
    }
}
