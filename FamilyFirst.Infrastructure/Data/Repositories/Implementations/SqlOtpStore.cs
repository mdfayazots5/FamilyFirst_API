using System.Data;
using System.Data.Common;
using FamilyFirst.Application.Services.Interfaces;

namespace FamilyFirst.Infrastructure.Data.Repositories.Implementations;

public sealed class SqlOtpStore(FamilyFirstDatabase database) : IOtpStore
{
    private const int RequestWindowMinutes = 60;
    private const int RequestLimit = 3;
    private const int LifetimeMinutes = 5;
    private const int AttemptLimit = 5;

    public Task<bool> TryCreateAsync(byte[] phoneHash, byte[] tokenHash, byte[] otpHash, CancellationToken cancellationToken)
    {
        return ExecuteAsync("dbo.uspInsertOtpRequest", phoneHash, tokenHash, otpHash, command =>
        {
            command.AddInput("@WindowMinutes", SqlDbType.Int, RequestWindowMinutes);
            command.AddInput("@RequestLimit", SqlDbType.Int, RequestLimit);
            command.AddInput("@LifetimeMinutes", SqlDbType.Int, LifetimeMinutes);
        }, cancellationToken);
    }

    public Task<bool> TryVerifyAsync(byte[] phoneHash, byte[] tokenHash, byte[] otpHash, CancellationToken cancellationToken)
    {
        return ExecuteAsync("dbo.uspUpdateOtpRequestByTokenHash", phoneHash, tokenHash, otpHash, command =>
        {
            command.AddInput("@AttemptLimit", SqlDbType.Int, AttemptLimit);
        }, cancellationToken);
    }

    public async Task<int> PurgeBatchOlderThanAsync(DateTime cutoffUtc, int batchSize, CancellationToken cancellationToken)
    {
        await using var connection = database.CreateConnection();
        await using var command = database.CreateRoutine(connection, "dbo.uspDeleteOtpRequestByAge");
        command.AddInput("@CutoffUtc", SqlDbType.DateTime2, cutoffUtc);
        command.AddInput("@BatchSize", SqlDbType.Int, batchSize);
        await connection.OpenAsync(cancellationToken);
        database.PrepareRoutine(command);
        return Convert.ToInt32(await command.ExecuteScalarAsync(cancellationToken) ?? 0);
    }

    private async Task<bool> ExecuteAsync(
        string procedure, byte[] phoneHash, byte[] tokenHash, byte[] otpHash,
        Action<DbCommand> addParameters, CancellationToken cancellationToken)
    {
        await using var connection = database.CreateConnection();
        await using var command = database.CreateRoutine(connection, procedure);
        command.AddInput("@PhoneNumberHash", SqlDbType.Binary, phoneHash, 32);
        command.AddInput("@TokenHash", SqlDbType.Binary, tokenHash, 32);
        command.AddInput("@OtpHash", SqlDbType.Binary, otpHash, 32);
        addParameters(command);
        await connection.OpenAsync(cancellationToken);
        database.PrepareRoutine(command);
        return await command.ExecuteScalarAsync(cancellationToken) is Guid;
    }
}
