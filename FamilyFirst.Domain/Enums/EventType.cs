namespace FamilyFirst.Domain.Enums;

public enum EventType
{
    DoctorAppointment = 1,
    SchoolEvent = 2,
    TuitionClass = 3,
    Birthday = 4,
    MedicineReminder = 5,
    ExamDate = 6,
    FamilyTravel = 7,
    Other = 8,

    /// <summary>
    /// A shared family goal (Tech Spec P-11: "create as CalendarEvent with EventType=FamilyGoal + metadata in
    /// Description JSON"). Owned by FamilyGoalService and /api/families/{familyId}/goals; never listed, created,
    /// edited or deleted through the calendar endpoints. Not in tblCalendarEventType, so it is not a calendar
    /// picker option. tblCalendarEvent.EventType is a plain INT with no CHECK constraint: no schema change.
    /// </summary>
    FamilyGoal = 9
}
