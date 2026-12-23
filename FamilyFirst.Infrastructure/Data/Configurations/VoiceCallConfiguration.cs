using FamilyFirst.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace FamilyFirst.Infrastructure.Data.Configurations;

public sealed class VoiceCallConfiguration : IEntityTypeConfiguration<VoiceCall>
{
    public void Configure(EntityTypeBuilder<VoiceCall> builder)
    {
        builder.ConfigureBaseEntity("tblVoiceCall", "VoiceCallId");

        builder.Property(c => c.Status).HasMaxLength(16).IsRequired();
        builder.Property(c => c.StartedAt).IsRequired();
        builder.Property(c => c.EndReason).HasMaxLength(32);

        builder.HasIndex(c => new { c.FamilyId, c.StartedAt })
            .HasDatabaseName("IDX_tblVoiceCall_FamilyId_StartedAt")
            .HasFilter("[IsDeleted] = 0");
        builder.HasIndex(c => new { c.CalleeUserId, c.StartedAt })
            .HasDatabaseName("IDX_tblVoiceCall_CalleeUserId_StartedAt")
            .HasFilter("[IsDeleted] = 0");

        builder.HasOne<Family>().WithMany().HasForeignKey(c => c.FamilyId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne<User>().WithMany().HasForeignKey(c => c.CallerUserId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne<User>().WithMany().HasForeignKey(c => c.CalleeUserId).OnDelete(DeleteBehavior.Restrict);
    }
}
