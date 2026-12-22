using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace FamilyFirst.Infrastructure.Data.BackgroundServices;

/// <summary>
/// FF-062: reminds adult members who were invited to share family finances but have not answered. Runs daily; a
/// member is reminded when their last reminder (or the invite) is older than the family's Finance Privacy
/// "consent reminder interval" (VaultFamilySettings.ConsentReminderIntervalDays, default 30 — monthly).
/// Writes an in-app notification and FinanceConsents.LastReminderSentAt. Push/SMS delivery follows the normal
/// notification pipeline (blocked on FF-059 / FF-058 for real delivery).
/// </summary>
public sealed class FinanceConsentReminderWorker : BackgroundService
{
    private const int DefaultIntervalDays = 30;

    private readonly IServiceScopeFactory _scopeFactory;
    private readonly ILogger<FinanceConsentReminderWorker> _logger;

    public FinanceConsentReminderWorker(IServiceScopeFactory scopeFactory, ILogger<FinanceConsentReminderWorker> logger)
    {
        _scopeFactory = scopeFactory;
        _logger = logger;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                await ProcessAsync(stoppingToken);
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "FinanceConsentReminderWorker: unhandled error.");
            }

            await Task.Delay(TimeSpan.FromHours(24), stoppingToken);
        }
    }

    internal async Task ProcessAsync(CancellationToken cancellationToken)
    {
        using var scope = _scopeFactory.CreateScope();
        var finance = scope.ServiceProvider.GetRequiredService<IFinanceRepository>();
        var vault = scope.ServiceProvider.GetRequiredService<IVaultDocumentRepository>();
        var notifications = scope.ServiceProvider.GetRequiredService<INotificationRepository>();

        var now = DateTime.UtcNow;
        var intervalByFamily = new Dictionary<Guid, int>();
        var reminded = 0;

        foreach (var consent in await finance.ListPendingConsentsAsync(cancellationToken))
        {
            var familyId = consent.Family.Id;
            if (!intervalByFamily.TryGetValue(familyId, out var interval))
            {
                var settings = await vault.GetVaultFamilySettingsAsync(familyId, cancellationToken);
                interval = settings?.ConsentReminderIntervalDays is > 0 ? settings.ConsentReminderIntervalDays : DefaultIntervalDays;
                intervalByFamily[familyId] = interval;
            }

            var since = consent.LastReminderSentAt ?? consent.InvitedAt;
            if (since is null || now - since.Value < TimeSpan.FromDays(interval)) continue;

            await notifications.AddRangeAsync(
            [
                new Notification
                {
                    RecipientUserId = consent.FamilyMember.UserId,
                    FamilyId = consent.FamilyId,
                    Title = "Family finance sharing is waiting for you",
                    Body = "You were invited to share your finances with the family. Open FamilyFirst to accept or decline.",
                    Channel = NotificationChannel.Push,
                    Priority = NotificationPriority.Normal,
                    IsRead = false,
                    ScheduledFor = now,
                },
            ], cancellationToken);

            consent.LastReminderSentAt = now;
            await finance.UpdateConsentAsync(consent, cancellationToken);
            reminded++;
        }

        if (reminded > 0)
            _logger.LogInformation("FinanceConsentReminderWorker: {Count} consent reminders sent.", reminded);
    }
}
