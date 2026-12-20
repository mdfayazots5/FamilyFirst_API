using System.Data;
using FamilyFirst.Application.Services.Interfaces;
using Microsoft.Extensions.Logging;

namespace FamilyFirst.Infrastructure.Data.Repositories.Implementations;

/// <summary>
/// Fire-and-forget implementation of IApiLogService.
/// Log() returns immediately — the actual DB insert runs in the background via Task.Run.
/// Never throws — all exceptions are swallowed so a logging failure never breaks the response.
/// Wraps: uspInsertAPILog
/// </summary>
public sealed class ApiLogService : IApiLogService
{
    private readonly FamilyFirstDatabase _database;
    private readonly ILogger<ApiLogService> _logger;

    public ApiLogService(FamilyFirstDatabase database, ILogger<ApiLogService> logger)
    {
        _database = database;
        _logger = logger;
    }

    public void Log(
        string methodName,
        string? requestJson,
        string? responseJson,
        long apiMethodId = 0,
        long createdByUserId = 0,
        string? ipAddress = null,
        string? createdBy = null)
    {
        _ = Task.Run(async () =>
        {
            try
            {
                await InsertAsync(
                    methodName, requestJson, responseJson,
                    apiMethodId, createdByUserId,
                    ipAddress, createdBy);
            }
            catch (Exception ex)
            {
                // Fire-and-forget — log failure must never crash the response
                _logger.LogWarning(ex, "[ApiLogService] Failed to insert API log for method {Method}", methodName);
            }
        });
    }

    private async Task InsertAsync(
        string methodName,
        string? requestJson,
        string? responseJson,
        long apiMethodId,
        long createdByUserId,
        string? ipAddress,
        string? createdBy)
    {
        await using var connection = _database.CreateConnection();
        await connection.OpenAsync();

        await using var command = _database.CreateRoutine(connection, "dbo.uspInsertAPILog", 10);

        command.AddInput("@APIMethodId", SqlDbType.BigInt, apiMethodId > 0 ? apiMethodId : DBNull.Value);
        command.AddInput("@MethodName", SqlDbType.NVarChar, methodName, 256);
        command.AddInput("@RequestJSON", SqlDbType.NVarChar, requestJson    is null ? DBNull.Value : requestJson, -1);
        command.AddInput("@ResponseJSON", SqlDbType.NVarChar, responseJson   is null ? DBNull.Value : responseJson, -1);
        command.AddInput("@Token", SqlDbType.NVarChar, DBNull.Value, 2048);
        command.AddInput("@CreatedByUserId", SqlDbType.BigInt, createdByUserId > 0 ? createdByUserId : DBNull.Value);
        command.AddInput("@IPAddress", SqlDbType.NVarChar, ipAddress      is null ? DBNull.Value : ipAddress, 64);
        command.AddInput("@CreatedBy", SqlDbType.NVarChar, createdBy      is null ? DBNull.Value : createdBy, 128);

        _database.PrepareRoutine(command);
        await command.ExecuteNonQueryAsync();

        _logger.LogDebug("[ApiLogService] Log inserted for method {Method}", methodName);
    }
}
