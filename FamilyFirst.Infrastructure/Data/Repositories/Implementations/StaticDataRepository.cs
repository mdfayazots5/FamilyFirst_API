using System.Data;
using System.Data.Common;
using FamilyFirst.Application.DTOs.StaticData;
using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Enums;
using FamilyFirst.Infrastructure.Services;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging;

namespace FamilyFirst.Infrastructure.Data.Repositories.Implementations;

public sealed class StaticDataRepository : IStaticDataRepository
{
    private readonly FamilyFirstDatabase _database;
    private readonly IMasterDataResolver _masterDataResolver;
    private readonly ILogger<StaticDataRepository> _logger;
    private readonly IMemoryCache _cache;

    public StaticDataRepository(
        FamilyFirstDatabase database,
        IMasterDataResolver masterDataResolver,
        ILogger<StaticDataRepository> logger,
        IMemoryCache cache)
    {
        _database = database;
        _masterDataResolver = masterDataResolver;
        _logger = logger;
        _cache = cache;
    }

    public async Task<string?> GetStoredProcedureNameAsync(
        string moduleCode,
        string methodName,
        CancellationToken cancellationToken)
    {
        await using var connection = _database.CreateConnection();
        await connection.OpenAsync(cancellationToken);

        await using var command = _database.CreateRoutine(connection, "dbo.uspGetStaticAPITemplateByModuleCode");
        command.AddInput("@ModuleCode", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(moduleCode) ? DBNull.Value : moduleCode, 64);
        command.AddInput("@MethodName", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(methodName) ? DBNull.Value : methodName, 256);

        _database.PrepareRoutine(command);
        var result = await command.ExecuteScalarAsync(cancellationToken);

        return result is DBNull || result is null ? null : result.ToString();
    }

    public async Task<(IReadOnlyCollection<IReadOnlyDictionary<string, object?>> Items, int TotalCount)> ExecuteSearchAsync(
        string spName,
        StaticSpParameters parameters,
        CancellationToken cancellationToken)
    {
        await using var connection = _database.CreateConnection();
        await connection.OpenAsync(cancellationToken);

        await using var command = BuildSpCommand(connection, spName, parameters);

        var items = new List<IReadOnlyDictionary<string, object?>>();
        var totalCount = 0;

        _database.PrepareRoutine(command);
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);

        while (await reader.ReadAsync(cancellationToken))
        {
            var row = new Dictionary<string, object?>(reader.FieldCount, StringComparer.OrdinalIgnoreCase);

            for (var i = 0; i < reader.FieldCount; i++)
            {
                var colName  = reader.GetName(i);
                var colValue = reader.IsDBNull(i) ? null : reader.GetValue(i);

                if (string.Equals(colName, "TotalCount", StringComparison.OrdinalIgnoreCase)
                    && colValue is int tc)
                {
                    totalCount = tc;
                }

                row[colName] = colValue;
            }

            items.Add(row);
        }

        _logger.LogDebug("[{Repo}] SP={SpName} returned {Rows} rows, TotalCount={TotalCount}",
            nameof(StaticDataRepository), spName, items.Count, totalCount);

        return (items.AsReadOnly(), totalCount);
    }

    public async Task<IReadOnlyDictionary<string, object?>?> ExecuteCodeAsync(
        string spName,
        StaticSpParameters parameters,
        CancellationToken cancellationToken)
    {
        await using var connection = _database.CreateConnection();
        await connection.OpenAsync(cancellationToken);

        await using var command = BuildSpCommand(connection, spName, parameters);

        _database.PrepareRoutine(command);
        await using var reader = await command.ExecuteReaderAsync(CommandBehavior.SingleRow, cancellationToken);

        if (!await reader.ReadAsync(cancellationToken))
        {
            return null;
        }

        var row = new Dictionary<string, object?>(reader.FieldCount, StringComparer.OrdinalIgnoreCase);

        for (var i = 0; i < reader.FieldCount; i++)
        {
            row[reader.GetName(i)] = reader.IsDBNull(i) ? null : reader.GetValue(i);
        }

        return row;
    }

    // Delegates to IMasterDataResolver — uses MasterDataCodes.Family → uspGetMasterDataByCodeInternal
    // MasterDataCodes.Family.ToString() == "Family" → routes to tblFamily.FamilyId in SP
    public async Task<long> ResolveFamilyIdAsync(Guid familyGuid, CancellationToken cancellationToken)
    {
        if (familyGuid == Guid.Empty)
        {
            return 0L;
        }

        var result = await _masterDataResolver.ResolveAsync(
            MasterDataCodes.Family,
            familyGuid.ToString(),
            familyId: 0,
            cancellationToken);

        return result ?? 0L;
    }

    // Delegates to IMasterDataResolver — uses MasterDataCodes.User → uspGetMasterDataByCodeInternal
    // MasterDataCodes.User.ToString() == "User" → routes to tblUser.UserId in SP
    public async Task<long> ResolveUserIdAsync(Guid userGuid, CancellationToken cancellationToken)
    {
        if (userGuid == Guid.Empty)
        {
            return 0L;
        }

        var result = await _masterDataResolver.ResolveAsync(
            MasterDataCodes.User,
            userGuid.ToString(),
            familyId: 0,
            cancellationToken);

        return result ?? 0L;
    }

    public async Task<IReadOnlyCollection<MasterDataItemDto>> GetMasterDataByCodeAsync(
        GetMastersRequest request,
        long familyId,
        CancellationToken cancellationToken)
    {
        var cacheable = request.IsPublished && request.LanguageId == 1 &&
            string.IsNullOrWhiteSpace(request.Code) && string.IsNullOrWhiteSpace(request.SearchWord) &&
            StaticMasterData.Contains(request.MasterDataCode);
        var key = StartupCache.Master(request.MasterDataCode);
        if (cacheable && _cache.TryGetValue(key, out IReadOnlyCollection<MasterDataItemDto>? cached) && cached is not null)
            return cached;

        await using var connection = _database.CreateConnection();
        await connection.OpenAsync(cancellationToken);

        await using var command = _database.CreateRoutine(connection, "dbo.uspGetMasterDataByCode", 15);

        command.AddInput("@MasterDataCode", SqlDbType.NVarChar, request.MasterDataCode, 64);
        command.AddInput("@Code", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(request.Code) ? DBNull.Value : (object)request.Code.Trim(), 64);
        command.AddInput("@SearchWord", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(request.SearchWord) ? DBNull.Value : (object)request.SearchWord.Trim(), 256);
        command.AddInput("@IsPublished", SqlDbType.Bit, request.IsPublished);
        command.AddInput("@LanguageId", SqlDbType.Int, request.LanguageId);
        command.AddInput("@FamilyId", SqlDbType.BigInt, familyId);

        var items = new List<MasterDataItemDto>();

        _database.PrepareRoutine(command);
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);

        while (await reader.ReadAsync(cancellationToken))
        {
            var idOrd   = reader.GetOrdinal("Id");
            var nameOrd = reader.GetOrdinal("Name");
            var codeOrd = reader.GetOrdinal("Code");
            var sortOrd = reader.GetOrdinal("SortOrder");

            items.Add(new MasterDataItemDto
            {
                Id        = reader.IsDBNull(idOrd)   ? Guid.Empty   : reader.GetGuid(idOrd),
                Name      = reader.IsDBNull(nameOrd) ? string.Empty : reader.GetString(nameOrd),
                Code      = reader.IsDBNull(codeOrd) ? string.Empty : reader.GetString(codeOrd),
                SortOrder = reader.IsDBNull(sortOrd) ? 0            : reader.GetInt32(sortOrd)
            });
        }

        _logger.LogDebug("[{Repo}] uspGetMasterDataByCode Code={Code} returned {Count} rows",
            nameof(StaticDataRepository), request.MasterDataCode, items.Count);

        var result = items.AsReadOnly();
        if (cacheable)
            _cache.Set(key, result, StartupCache.Lifetime);
        return result;
    }

    private DbCommand BuildSpCommand(DbConnection connection, string spName, StaticSpParameters p)
    {
        var command = _database.CreateRoutine(connection, spName, 30);

        command.AddInput("@FamilyId", SqlDbType.BigInt, p.FamilyId);
        command.AddInput("@UserId", SqlDbType.BigInt, p.UserId);
        command.AddInput("@RoleId", SqlDbType.Int, p.RoleId);
        command.AddInput("@Id", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(p.Id) ? DBNull.Value : p.Id, 64);
        command.AddInput("@SearchWord", SqlDbType.NVarChar, p.SearchWord is null ? DBNull.Value : p.SearchWord, 256);
        command.AddInput("@FromDate", SqlDbType.DateTime2, p.FromDate.HasValue ? p.FromDate.Value : DBNull.Value);
        command.AddInput("@ToDate", SqlDbType.DateTime2, p.ToDate.HasValue ? p.ToDate.Value : DBNull.Value);
        command.AddInput("@PageNumber", SqlDbType.Int, p.PageNumber);
        command.AddInput("@PageSize", SqlDbType.Int, p.PageSize);
        command.AddInput("@LanguageId", SqlDbType.Int, p.LanguageId);

        return command;
    }
}
