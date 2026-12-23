using FamilyFirst.Domain.Entities.Base;
using FamilyFirst.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace FamilyFirst.Infrastructure.Data;

public sealed class FamilyFirstDbContext : DbContext
{
    public FamilyFirstDbContext(DbContextOptions<FamilyFirstDbContext> options)
        : base(options)
    {
    }

    public DbSet<User> Users => Set<User>();

    public DbSet<RefreshToken> RefreshTokens => Set<RefreshToken>();

    public DbSet<Plan> Plans => Set<Plan>();

    public DbSet<Family> Families => Set<Family>();

    public DbSet<Subscription> Subscriptions => Set<Subscription>();

    public DbSet<FamilyMember> FamilyMembers => Set<FamilyMember>();

    public DbSet<ChildProfile> ChildProfiles => Set<ChildProfile>();

    public DbSet<TeacherProfile> TeacherProfiles => Set<TeacherProfile>();

    public DbSet<TeacherChildAssignment> TeacherChildAssignments => Set<TeacherChildAssignment>();

    public DbSet<AttendanceSession> AttendanceSessions => Set<AttendanceSession>();

    public DbSet<AttendanceRecord> AttendanceRecords => Set<AttendanceRecord>();

    public DbSet<AuditLog> AuditLogs => Set<AuditLog>();

    public DbSet<CommentTemplate> CommentTemplates => Set<CommentTemplate>();

    public DbSet<TaskItem> TaskItems => Set<TaskItem>();

    public DbSet<TaskCompletion> TaskCompletions => Set<TaskCompletion>();

    public DbSet<CoinTransaction> CoinTransactions => Set<CoinTransaction>();

    public DbSet<TeacherFeedback> TeacherFeedback => Set<TeacherFeedback>();

    public DbSet<Reward> Rewards => Set<Reward>();

    public DbSet<RewardRedemption> RewardRedemptions => Set<RewardRedemption>();

    public DbSet<CalendarEvent> CalendarEvents => Set<CalendarEvent>();

    public DbSet<EventReminder> EventReminders => Set<EventReminder>();

    public DbSet<Notification> Notifications => Set<Notification>();

    public DbSet<NotificationPreference> NotificationPreferences => Set<NotificationPreference>();

    public DbSet<FeatureFlag> FeatureFlags => Set<FeatureFlag>();

    public DbSet<ModuleVisibilityConfig> ModuleVisibilityConfigs => Set<ModuleVisibilityConfig>();

    public DbSet<NotificationRule> NotificationRules => Set<NotificationRule>();

    public DbSet<CustomAttendanceStatus> CustomAttendanceStatuses => Set<CustomAttendanceStatus>();

    public DbSet<VaultDocument> VaultDocuments => Set<VaultDocument>();

    public DbSet<VaultDocumentVersion> VaultDocumentVersions => Set<VaultDocumentVersion>();

    public DbSet<VaultShareLink> VaultShareLinks => Set<VaultShareLink>();

    public DbSet<VaultExpiryReminderLog> VaultExpiryReminderLogs => Set<VaultExpiryReminderLog>();

    public DbSet<VaultFamilySettings> VaultFamilySettings => Set<VaultFamilySettings>();

    public DbSet<HealthProfile> HealthProfiles => Set<HealthProfile>();

    public DbSet<Prescription> Prescriptions => Set<Prescription>();

    public DbSet<Vaccination> Vaccinations => Set<Vaccination>();

    public DbSet<HealthRecord> HealthRecords => Set<HealthRecord>();

    public DbSet<EmergencyCardLink> EmergencyCardLinks => Set<EmergencyCardLink>();

    public DbSet<HeightWeightRecord> HeightWeightRecords => Set<HeightWeightRecord>();

    public DbSet<SafeZone> SafeZones => Set<SafeZone>();

    public DbSet<LocationHistory> LocationHistories => Set<LocationHistory>();

    public DbSet<LocationAlert> LocationAlerts => Set<LocationAlert>();

    public DbSet<SosEvent> SosEvents => Set<SosEvent>();

    public DbSet<VoiceCall> VoiceCalls => Set<VoiceCall>();

    public DbSet<LocationSharingConsent> LocationSharingConsents => Set<LocationSharingConsent>();

    public DbSet<FinanceConsent>          FinanceConsents          => Set<FinanceConsent>();

    public DbSet<Transaction>             Transactions             => Set<Transaction>();

    public DbSet<TransactionQuestion>     TransactionQuestions     => Set<TransactionQuestion>();

    public DbSet<Budget>                  Budgets                  => Set<Budget>();

    public DbSet<Commitment>              Commitments              => Set<Commitment>();

    public DbSet<FinanceSetting>          FinanceSettings          => Set<FinanceSetting>();

    public DbSet<WeeklyDigestArchive>     WeeklyDigestArchives     => Set<WeeklyDigestArchive>();
    public DbSet<ReportExport> ReportExports => Set<ReportExport>();

    public DbSet<ChildPillarScoreHistory> ChildPillarScoreHistories => Set<ChildPillarScoreHistory>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(FamilyFirstDbContext).Assembly);
        if (Database.IsNpgsql())
        {
            modelBuilder.HasDefaultSchema("dbo");

            var utc = new Microsoft.EntityFrameworkCore.Storage.ValueConversion.ValueConverter<DateTime, DateTime>(
                value => FamilyFirstDatabase.AsUtc(value), value => value);
            foreach (var entity in modelBuilder.Model.GetEntityTypes())
            foreach (var property in entity.GetProperties())
            {
                if (property.ClrType == typeof(DateTime) || property.ClrType == typeof(DateTime?))
                    property.SetValueConverter(utc);
                var defaultSql = property.GetDefaultValueSql();
                if (defaultSql == "NEWID()")
                    property.SetDefaultValueSql("gen_random_uuid()");
                else if (defaultSql == "GETDATE()")
                    property.SetDefaultValueSql("statement_timestamp()");
            }

            modelBuilder.Entity<Plan>().Property(plan => plan.PriceMonthly).HasColumnType("numeric(19,4)");
            modelBuilder.Entity<WeeklyDigestArchive>().Property(archive => archive.DigestContentJson).HasColumnType("text");
            modelBuilder.Entity<TeacherFeedback>().Property(feedback => feedback.IsEditable).HasComputedColumnSql();
        }
    }

    public override Task<int> SaveChangesAsync(CancellationToken cancellationToken = default)
    {
        SetAuditFields();
        return base.SaveChangesAsync(cancellationToken);
    }

    public override int SaveChanges()
    {
        SetAuditFields();
        return base.SaveChanges();
    }

    private void SetAuditFields()
    {
        var utcNow = DateTime.UtcNow;

        foreach (var entry in ChangeTracker.Entries<BaseEntity>())
        {
            if (entry.State == EntityState.Added)
                entry.Entity.DateCreated = utcNow;

            if (entry.State == EntityState.Modified)
                entry.Entity.LastUpdated = utcNow;
        }

        foreach (var entry in ChangeTracker.Entries<AppendOnlyEntity>())
        {
            if (entry.State == EntityState.Added)
                entry.Entity.DateCreated = utcNow;
        }
    }
}
