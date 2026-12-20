using System.Data;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Enums;
using FamilyFirst.Infrastructure.Services;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging;

namespace FamilyFirst.Infrastructure.Data.Repositories.Implementations;

/// <summary>
/// Reads error/success messages from tblErrorCode via uspGetErrorCodeById.
/// Wraps: uspGetErrorCodeById
///
/// Usage in any service method finally block:
///   var message = await _errorCodeService.GetMessageAsync(FamilyFirstErrorCode.Permission_Denied);
///   throw new ForbiddenAccessException(message);
///
///   -- OR for success response --
///   var message = await _errorCodeService.GetMessageAsync(FamilyFirstErrorCode.Success);
///   return ApiResponse{T}.Success(data, message);
/// </summary>
public sealed class ErrorCodeService : IErrorCodeService
{
    private readonly FamilyFirstDatabase _database;
    private readonly ILogger<ErrorCodeService> _logger;
    private readonly IMemoryCache _cache;
    private readonly StartupCache _startupCache;

    public ErrorCodeService(FamilyFirstDatabase database, ILogger<ErrorCodeService> logger, IMemoryCache cache, StartupCache startupCache)
    {
        _database = database;
        _logger = logger;
        _cache = cache;
        _startupCache = startupCache;
    }

    public Task InvalidateAsync(FamilyFirstErrorCode code, int languageId = 1)
    {
        _startupCache.Invalidate(StartupCache.Error((int)code, languageId));
        return Task.CompletedTask;
    }

    public async Task<string> GetMessageAsync(
        FamilyFirstErrorCode code,
        int languageId = 1,
        CancellationToken cancellationToken = default)
    {
        var (_, message) = await GetAsync(code, languageId, cancellationToken);
        return message;
    }

    public async Task<(int ReturnCode, string ReturnMessage)> GetAsync(
        FamilyFirstErrorCode code,
        int languageId = 1,
        CancellationToken cancellationToken = default)
    {
        var errorCodeInt = (int)code;
        var generation = _startupCache.Generation;
        var key = StartupCache.Error(errorCodeInt, languageId);
        if (_cache.TryGetValue(key, out (int ReturnCode, string ReturnMessage) cached))
        {
            _logger.LogDebug("Error code cache hit. Code={Code} Language={Language}", errorCodeInt, languageId);
            return cached;
        }

        _logger.LogDebug("[{Service}] Step 1 — Calling uspGetErrorCodeById. Code={Code} Language={Lang}",
            nameof(ErrorCodeService), errorCodeInt, languageId);

        try
        {
            await using var connection = _database.CreateConnection();
            await connection.OpenAsync(cancellationToken);

            await using var command = _database.CreateRoutine(connection, "dbo.uspGetErrorCodeById", 5);

            command.AddInput("@ErrorCode", SqlDbType.Int, errorCodeInt);
            command.AddInput("@LanguageId", SqlDbType.Int, languageId);

            _database.PrepareRoutine(command);
            await using var reader = await command.ExecuteReaderAsync(CommandBehavior.SingleRow, cancellationToken);

            if (await reader.ReadAsync(cancellationToken))
            {
                var returnCode    = reader.IsDBNull(reader.GetOrdinal("ReturnCode"))
                    ? errorCodeInt
                    : reader.GetInt32(reader.GetOrdinal("ReturnCode"));

                var returnMessage = reader.IsDBNull(reader.GetOrdinal("ReturnMessage"))
                    ? FallbackMessage(errorCodeInt)
                    : reader.GetString(reader.GetOrdinal("ReturnMessage"));

                _logger.LogDebug("[{Service}] Step 2 — Message retrieved. Code={Code} Message={Msg}",
                    nameof(ErrorCodeService), errorCodeInt, returnMessage);

                _startupCache.Remember(generation, key, (returnCode, returnMessage));
                return (returnCode, returnMessage);
            }
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "[{Service}] Failed to get error code {Code}", nameof(ErrorCodeService), errorCodeInt);
        }

        return (errorCodeInt, FallbackMessage(errorCodeInt));
    }

    private static string FallbackMessage(int code) =>
        code == 0 ? "Success" : $"A technical error occurred. Code: {code}";
}
