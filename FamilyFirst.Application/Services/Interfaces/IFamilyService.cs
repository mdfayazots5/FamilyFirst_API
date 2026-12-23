using FamilyFirst.Application.DTOs.Admin;
using FamilyFirst.Application.DTOs.Family;
using FamilyFirst.Domain.Entities;
using FamilyFirst.Domain.Enums;

namespace FamilyFirst.Application.Services.Interfaces;

public interface IFamilyService
{
    Task<FamilyDto> CreateFamilyAsync(Guid currentUserId, CreateFamilyRequest request, CancellationToken cancellationToken);

    Task<FamilyDto> GetFamilyAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken);

    Task<FamilyDto> UpdateFamilyAsync(Guid currentUserId, Guid familyId, UpdateFamilyRequest request, CancellationToken cancellationToken);

    Task<IReadOnlyCollection<FamilyMemberDto>> ListMembersAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken);

    Task<FamilyMemberDto> AddMemberAsync(Guid currentUserId, Guid familyId, AddMemberRequest request, CancellationToken cancellationToken);

    Task<FamilyMemberDto> UpdateMemberAsync(Guid currentUserId, Guid familyId, Guid memberId, UpdateMemberRequest request, CancellationToken cancellationToken);

    Task<bool> RemoveMemberAsync(Guid currentUserId, Guid familyId, Guid memberId, CancellationToken cancellationToken);

    Task<bool> SetMemberPinAsync(Guid currentUserId, Guid familyId, Guid memberId, SetMemberPinRequest request, CancellationToken cancellationToken);

    Task<FamilyDashboardDto> GetDashboardAsync(Guid currentUserId, Guid familyId, CancellationToken cancellationToken);

    /// <summary>FF-174: the SuperAdmin adds a family with its FamilyAdmin and first PIN (nobody signs up on their own).</summary>
    Task<AdminCreateFamilyResponse> AdminCreateFamilyAsync(string? currentUserRole, AdminCreateFamilyRequest request, CancellationToken cancellationToken);

    /// <summary>FF-174: the SuperAdmin sets or resets a family's FamilyAdmin PIN.</summary>
    Task<bool> AdminSetFamilyAdminPinAsync(string? currentUserRole, Guid familyId, SetMemberPinRequest request, CancellationToken cancellationToken);
}

public interface IFamilyRepository
{
    Task<Plan?> GetPlanByCodeAsync(string planCode, CancellationToken cancellationToken);

    Task<Plan?> GetPlanByIdAsync(int planId, CancellationToken cancellationToken);

    Task<Family?> GetByIdAsync(Guid familyId, CancellationToken cancellationToken);

    Task<bool> ExistsByJoinCodeAsync(string joinCode, CancellationToken cancellationToken);

    Task<bool> UserOwnsActiveFamilyAsync(Guid userId, CancellationToken cancellationToken);

    Task AddFamilyGraphAsync(Family family, Subscription subscription, FamilyMember familyMember, CancellationToken cancellationToken);

    /// <summary>Adds a new user, their family, its trial subscription and the FamilyAdmin membership in one transaction.</summary>
    Task AddFamilyWithNewAdminAsync(User adminUser, Family family, Subscription subscription, FamilyMember adminMember, CancellationToken cancellationToken);

    Task UpdateAsync(Family family, CancellationToken cancellationToken);
}

public interface IFamilyMemberRepository
{
    Task<FamilyMember?> GetByIdAsync(Guid memberId, CancellationToken cancellationToken);

    Task<FamilyMember?> GetByIdForFamilyAsync(Guid id, long familyId, CancellationToken cancellationToken);

    Task<FamilyMember?> GetActiveByFamilyAndUserAsync(Guid familyId, Guid userId, CancellationToken cancellationToken);

    Task<FamilyMember?> GetPrimaryActiveMembershipForUserAsync(Guid userId, CancellationToken cancellationToken);

    Task<IReadOnlyCollection<FamilyMember>> ListActiveByFamilyAsync(Guid familyId, CancellationToken cancellationToken);

    Task<int> CountActiveByRoleAsync(Guid familyId, UserRole role, CancellationToken cancellationToken);

    Task AddAsync(FamilyMember familyMember, CancellationToken cancellationToken);

    Task AddWithRoleProfileAsync(FamilyMember familyMember, ChildProfile? childProfile, TeacherProfile? teacherProfile, CancellationToken cancellationToken);

    Task UpdateWithRoleProfileAsync(FamilyMember familyMember, ChildProfile? childProfile, TeacherProfile? teacherProfile, CancellationToken cancellationToken);

    Task UpdateAsync(FamilyMember familyMember, CancellationToken cancellationToken);
}

public interface ISubscriptionRepository
{
    Task<Subscription?> GetByFamilyIdAsync(Guid familyId, CancellationToken cancellationToken);
}
