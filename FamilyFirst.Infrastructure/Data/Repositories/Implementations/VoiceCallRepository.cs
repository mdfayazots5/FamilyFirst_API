using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace FamilyFirst.Infrastructure.Data.Repositories.Implementations;

public sealed class VoiceCallRepository : IVoiceCallRepository
{
    private readonly FamilyFirstDbContext _dbContext;

    public VoiceCallRepository(FamilyFirstDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task AddAsync(VoiceCall call, CancellationToken cancellationToken)
    {
        await _dbContext.VoiceCalls.AddAsync(call, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);
    }

    public async Task UpdateAsync(VoiceCall call, CancellationToken cancellationToken)
    {
        call.UpdatedAt = DateTime.UtcNow;
        _dbContext.VoiceCalls.Update(call);
        await _dbContext.SaveChangesAsync(cancellationToken);
    }

    public Task<VoiceCall?> GetByIdAsync(Guid callId, CancellationToken cancellationToken)
    {
        return _dbContext.VoiceCalls.SingleOrDefaultAsync(call => call.Id == callId, cancellationToken);
    }
}
