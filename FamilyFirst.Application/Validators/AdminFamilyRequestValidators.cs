using FamilyFirst.Application.Common.Models;
using FamilyFirst.Application.DTOs.Admin;
using FamilyFirst.Application.Services.Interfaces;
using FluentValidation;

namespace FamilyFirst.Application.Validators;

public sealed class AdminCreateFamilyRequestValidator : AbstractValidator<AdminCreateFamilyRequest>
{
    public AdminCreateFamilyRequestValidator(IRegexRuleProvider? rules = null)
    {
        RuleFor(request => request.FamilyName).SetValidator(new FamilyNameValidator(rules, "CreateFamily"));
        RuleFor(request => request.City).SetValidator(new CityValidator(rules, "CreateFamily"));
        RuleFor(request => request.AdminName).SetValidator(new FullNameValidator(rules, "AddMember"));

        RuleFor(request => request.AdminPhoneNumber)
            .NotEmpty()
            .Must(value => DatabaseRegex.Matches(rules, "AddMember", "PhoneNumber", value, IndianPhoneNumber.Pattern)
                && IndianPhoneNumber.IsValid(value))
            .WithMessage(IndianPhoneNumber.ValidationMessage);

        RuleFor(request => request.Pin)
            .NotEmpty()
            .Must(pin => PinValidator.IsValid(rules, "SetPin", pin))
            .WithMessage(PinValidator.StrongPinMessage);
    }
}
