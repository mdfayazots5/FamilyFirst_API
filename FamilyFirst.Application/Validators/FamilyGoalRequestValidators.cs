using FamilyFirst.Application.DTOs.FamilyGoals;
using FluentValidation;

namespace FamilyFirst.Application.Validators;

/// <summary>
/// Field limits keep the goal metadata JSON inside tblCalendarEvent.Description (NVARCHAR(1024)).
/// </summary>
public static class FamilyGoalLimits
{
    public const int TitleMaxLength = 100;
    public const int DescriptionMaxLength = 400;
    public const int UnitMaxLength = 30;
    public const int RewardMaxLength = 100;
    public const int MaxValue = 1_000_000;
}

public sealed class CreateFamilyGoalRequestValidator : AbstractValidator<CreateFamilyGoalRequest>
{
    public CreateFamilyGoalRequestValidator()
    {
        RuleFor(request => request.Title)
            .NotEmpty()
            .MaximumLength(FamilyGoalLimits.TitleMaxLength);

        RuleFor(request => request.Description)
            .MaximumLength(FamilyGoalLimits.DescriptionMaxLength);

        RuleFor(request => request.TargetValue)
            .InclusiveBetween(1, FamilyGoalLimits.MaxValue);

        RuleFor(request => request.CurrentValue)
            .InclusiveBetween(0, FamilyGoalLimits.MaxValue)
            .When(request => request.CurrentValue.HasValue);

        RuleFor(request => request.Unit)
            .NotEmpty()
            .MaximumLength(FamilyGoalLimits.UnitMaxLength);

        RuleFor(request => request.Reward)
            .MaximumLength(FamilyGoalLimits.RewardMaxLength);

        RuleFor(request => request.Deadline)
            .NotEqual(default(DateOnly))
            .WithMessage("Deadline is required.");
    }
}

public sealed class UpdateFamilyGoalRequestValidator : AbstractValidator<UpdateFamilyGoalRequest>
{
    public UpdateFamilyGoalRequestValidator()
    {
        RuleFor(request => request.Title)
            .NotEmpty()
            .MaximumLength(FamilyGoalLimits.TitleMaxLength)
            .When(request => request.Title is not null);

        RuleFor(request => request.Description)
            .MaximumLength(FamilyGoalLimits.DescriptionMaxLength);

        RuleFor(request => request.TargetValue)
            .InclusiveBetween(1, FamilyGoalLimits.MaxValue)
            .When(request => request.TargetValue.HasValue);

        RuleFor(request => request.CurrentValue)
            .InclusiveBetween(0, FamilyGoalLimits.MaxValue)
            .When(request => request.CurrentValue.HasValue);

        RuleFor(request => request.Unit)
            .NotEmpty()
            .MaximumLength(FamilyGoalLimits.UnitMaxLength)
            .When(request => request.Unit is not null);

        RuleFor(request => request.Reward)
            .MaximumLength(FamilyGoalLimits.RewardMaxLength);
    }
}
