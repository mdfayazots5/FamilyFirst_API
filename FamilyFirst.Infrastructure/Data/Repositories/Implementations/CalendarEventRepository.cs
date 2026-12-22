using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace FamilyFirst.Infrastructure.Data.Repositories.Implementations;

public sealed class CalendarEventRepository : ICalendarEventRepository
{
    private readonly FamilyFirstDbContext _dbContext;

    public CalendarEventRepository(FamilyFirstDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public Task<CalendarEvent?> GetByIdAsync(Guid eventId, CancellationToken cancellationToken)
    {
        return QueryEvents()
            .SingleOrDefaultAsync(calendarEvent => calendarEvent.Id == eventId, cancellationToken);
    }

    public Task<CalendarEvent?> GetByIdForFamilyAsync(Guid id, long familyId, CancellationToken cancellationToken)
    {
        return QueryEvents()
            .SingleOrDefaultAsync(calendarEvent => calendarEvent.Id == id && calendarEvent.FamilyId == familyId, cancellationToken);
    }

    public async Task<IReadOnlyCollection<CalendarEvent>> ListByFamilyAsync(
        Guid familyId,
        DateTime? fromDate,
        DateTime? toDate,
        CancellationToken cancellationToken)
    {
        // Family goals are stored as calendar events but are not calendar items: every calendar list
        // (calendar screen, upcoming, weekly digest) excludes them. Goals are read via ListFamilyGoalsAsync.
        var query = QueryEvents()
            .Where(calendarEvent => calendarEvent.Family!.Id == familyId)
            .Where(calendarEvent => calendarEvent.EventType != EventType.FamilyGoal);

        if (fromDate.HasValue)
        {
            query = query.Where(calendarEvent =>
                (calendarEvent.EndDateTime ?? calendarEvent.StartDateTime) >= fromDate.Value);
        }

        if (toDate.HasValue)
        {
            query = query.Where(calendarEvent => calendarEvent.StartDateTime <= toDate.Value);
        }

        return await query
            .OrderBy(calendarEvent => calendarEvent.StartDateTime)
            .ThenBy(calendarEvent => calendarEvent.EventTitle)
            .ToArrayAsync(cancellationToken);
    }

    public async Task<IReadOnlyCollection<CalendarEvent>> ListFamilyGoalsAsync(
        Guid familyId,
        CancellationToken cancellationToken)
    {
        return await QueryEvents()
            .Where(calendarEvent => calendarEvent.Family!.Id == familyId)
            .Where(calendarEvent => calendarEvent.EventType == EventType.FamilyGoal && calendarEvent.IsActive)
            .OrderBy(calendarEvent => calendarEvent.StartDateTime)
            .ThenBy(calendarEvent => calendarEvent.EventTitle)
            .ToArrayAsync(cancellationToken);
    }

    public Task<CalendarEvent?> GetBirthdayEventAsync(
        Guid familyId,
        Guid linkedChildProfileId,
        DateOnly eventDate,
        CancellationToken cancellationToken)
    {
        var dayStart = eventDate.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc);
        var nextDayStart = dayStart.AddDays(1);

        return QueryEvents()
            .SingleOrDefaultAsync(
                calendarEvent => calendarEvent.Family!.Id == familyId
                    && calendarEvent.LinkedChildProfile!.Id == linkedChildProfileId
                    && calendarEvent.EventType == Domain.Enums.EventType.Birthday
                    && calendarEvent.StartDateTime >= dayStart
                    && calendarEvent.StartDateTime < nextDayStart,
                cancellationToken);
    }

    private IQueryable<CalendarEvent> QueryEvents()
    {
        return _dbContext.Set<CalendarEvent>()
            .Include(calendarEvent => calendarEvent.Family)
            .Include(calendarEvent => calendarEvent.CreatedByUser)
            .Include(calendarEvent => calendarEvent.LinkedChildProfile)
            .ThenInclude(childProfile => childProfile!.User)
            .Include(calendarEvent => calendarEvent.LinkedChildProfile)
            .ThenInclude(childProfile => childProfile!.FamilyMember)
            .ThenInclude(member => member!.User)
            .Include(calendarEvent => calendarEvent.Reminders);
    }
}
