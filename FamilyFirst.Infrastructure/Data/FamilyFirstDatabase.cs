using System.Data;
using System.Data.Common;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Npgsql;
using NpgsqlTypes;

namespace FamilyFirst.Infrastructure.Data;

public sealed class FamilyFirstDatabase
{
    private static readonly HashSet<string> StaticRoutineEntities = new(StringComparer.Ordinal)
    {
        "attendancerecord", "attendancesession", "calendarevent", "childprofile", "cointransaction",
        "family", "familymember", "featureflag", "notification", "reward", "rewardredemption",
        "taskcompletion", "taskitem", "teacherfeedback", "teacherprofile"
    };

    private readonly string _connectionString;

    public FamilyFirstDatabase(IConfiguration configuration)
    {
        var provider = configuration["Database:Provider"] ?? "SqlServer";
        IsPostgreSql = provider.Equals("PostgreSql", StringComparison.OrdinalIgnoreCase);
        if (!IsPostgreSql && !provider.Equals("SqlServer", StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("Database:Provider must be SqlServer or PostgreSql.");

        var connectionName = IsPostgreSql ? "PostgreSql" : "SqlServer";
        _connectionString = configuration.GetConnectionString(connectionName) is { Length: > 0 } value
            ? value : throw new InvalidOperationException($"Connection string '{connectionName}' is missing.");

        if (IsPostgreSql)
        {
            var connection = new NpgsqlConnectionStringBuilder(_connectionString);
            var loopback = connection.Host is "localhost" or "127.0.0.1" or "::1";
            if (!loopback && connection.SslMode != SslMode.VerifyFull)
                throw new InvalidOperationException("Remote PostgreSQL requires SSL Mode=VerifyFull.");
        }
    }

    public bool IsPostgreSql { get; }

    public void Configure(DbContextOptionsBuilder options)
    {
        if (IsPostgreSql)
            options.UseNpgsql(_connectionString, postgres => postgres.SetPostgresVersion(17, 0));
        else
            options.UseSqlServer(_connectionString, sqlServer => sqlServer.EnableRetryOnFailure());
    }

    public DbConnection CreateConnection() => IsPostgreSql
        ? new NpgsqlConnection(_connectionString)
        : new SqlConnection(_connectionString);

    public DbCommand CreateRoutine(DbConnection connection, string name, int timeout = 30)
    {
        var command = connection.CreateCommand();
        command.CommandText = name;
        command.CommandType = CommandType.StoredProcedure;
        command.CommandTimeout = timeout;
        return command;
    }

    public void PrepareRoutine(DbCommand command)
    {
        if (!IsPostgreSql)
            return;

        var routine = command.CommandText.ToLowerInvariant();
        if (routine.StartsWith("dbo.", StringComparison.Ordinal))
            routine = routine[4..];

        var valid = routine is "uspcheckrolepermission" or "uspdeleteotprequestbyage"
            or "uspgeterrorcodebyid" or "uspgetmasterdatabycode" or "uspgetmasterdatabycodeinternal"
            or "uspgetstaticapitemplatebymodulecode" or "uspinsertapilog" or "uspinsertotprequest"
            or "uspupdateotprequestbytokenhash";

        if (!valid && routine.StartsWith("uspget", StringComparison.Ordinal))
        {
            var suffix = routine.EndsWith("bysearch", StringComparison.Ordinal) ? "bysearch" : "byid";
            valid = routine.EndsWith(suffix, StringComparison.Ordinal)
                && StaticRoutineEntities.Contains(routine[6..^suffix.Length]);
        }

        if (!valid)
            throw new InvalidOperationException("No PostgreSQL equivalent is registered for this routine.");

        var arguments = command.Parameters.Cast<DbParameter>()
            .Select((parameter, index) => $"p_{parameter.ParameterName.TrimStart('@').ToLowerInvariant()} => ${index + 1}");
        command.CommandText = $"SELECT * FROM dbo.{routine}({string.Join(", ", arguments)})";
        command.CommandType = CommandType.Text;

        // Npgsql uses PostgreSQL's positional binding when the parameter names are empty.
        foreach (DbParameter parameter in command.Parameters)
            parameter.ParameterName = string.Empty;
    }

    internal static DateTime AsUtc(DateTime value) => value.Kind == DateTimeKind.Local
        ? value.ToUniversalTime()
        : DateTime.SpecifyKind(value, DateTimeKind.Utc);
}

internal static class FamilyFirstCommandParameters
{
    public static void AddInput(this DbCommand command, string name, SqlDbType type, object? value, int size = 0)
    {
        if (command is SqlCommand sql)
        {
            sql.Parameters.Add(name, type, size).Value = value ?? DBNull.Value;
            return;
        }

        var parameter = new NpgsqlParameter
        {
            ParameterName = name,
            NpgsqlDbType = type switch
            {
                SqlDbType.BigInt => NpgsqlDbType.Bigint,
                SqlDbType.Int => NpgsqlDbType.Integer,
                SqlDbType.NVarChar => NpgsqlDbType.Text,
                SqlDbType.Bit => NpgsqlDbType.Boolean,
                SqlDbType.DateTime2 => NpgsqlDbType.TimestampTz,
                SqlDbType.Binary => NpgsqlDbType.Bytea,
                _ => throw new InvalidOperationException($"No PostgreSQL parameter mapping for {type}.")
            },
            Value = value switch
            {
                DateTime dateTime => FamilyFirstDatabase.AsUtc(dateTime),
                int number when type == SqlDbType.BigInt => (long)number,
                null => DBNull.Value,
                _ => value
            }
        };

        if (size > 0 && type == SqlDbType.NVarChar)
            parameter.Size = size;

        command.Parameters.Add(parameter);
    }

    public static bool IsUniqueViolation(Exception? exception) => exception is
        SqlException { Number: 2601 or 2627 } or PostgresException { SqlState: PostgresErrorCodes.UniqueViolation };
}
