using FamilyFirst.Application.DTOs.StaticData;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Enums;
using FamilyFirst.Infrastructure;
using FamilyFirst.Infrastructure.Data;
using FluentAssertions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace FamilyFirst.Tests;

public sealed class PostgreSqlFactAttribute : FactAttribute
{
    public PostgreSqlFactAttribute()
    {
        if (string.IsNullOrWhiteSpace(Environment.GetEnvironmentVariable(PostgreSqlTestDatabase.Setting)))
            Skip = $"Set {PostgreSqlTestDatabase.Setting} to a PostgreSQL test database initialized with the FamilyFirst schema.";
    }
}

internal static class PostgreSqlTestDatabase
{
    internal const string Setting = "FAMILYFIRST_TEST_POSTGRESQL";

    internal static IConfiguration Configuration() => new ConfigurationBuilder().AddInMemoryCollection(
        new Dictionary<string, string?>
        {
            ["Database:Provider"] = "PostgreSql",
            ["ConnectionStrings:PostgreSql"] = Environment.GetEnvironmentVariable(Setting)
        }).Build();

    internal static FamilyFirstDbContext CreateContext()
    {
        var options = new DbContextOptionsBuilder<FamilyFirstDbContext>();
        new FamilyFirstDatabase(Configuration()).Configure(options);
        return new FamilyFirstDbContext(options.Options);
    }
}

public sealed class PostgreSqlDatabaseTests
{
    [PostgreSqlFact]
    public async Task Mapped_tables_and_parameterized_routines_use_the_PostgreSql_provider()
    {
        var services = new ServiceCollection();
        services.AddLogging();
        services.AddInfrastructure(PostgreSqlTestDatabase.Configuration());
        await using var provider = services.BuildServiceProvider();
        await using var scope = provider.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<FamilyFirstDbContext>();

        db.Database.IsNpgsql().Should().BeTrue();
        _ = await db.Plans.AsNoTracking().Take(1).ToArrayAsync();
        _ = await db.TeacherFeedbacks.AsNoTracking().Take(1).ToArrayAsync();

        var data = scope.ServiceProvider.GetRequiredService<IStaticDataRepository>();
        var roles = await data.GetMasterDataByCodeAsync(new GetMastersRequest { MasterDataCode = "Role" }, 0, default);
        var resolver = scope.ServiceProvider.GetRequiredService<IMasterDataResolver>();
        foreach (var role in roles)
            (await resolver.ResolveAsync(MasterDataCodes.Role, role.Id.ToString(), cancellationToken: default)).Should().NotBeNull();

        var error = scope.ServiceProvider.GetRequiredService<IErrorCodeService>();
        (await error.GetMessageAsync((FamilyFirstErrorCode)987654)).Should().Contain("987654");
        var permissions = scope.ServiceProvider.GetRequiredService<IPermissionService>();
        (await permissions.CheckAsync((UserRole)int.MaxValue, (FamilyFirstModule)int.MaxValue, (FamilyFirstPermission)int.MaxValue))
            .Should().BeFalse();
    }
}
