using FamilyFirst.Application.Common.Models;
using FamilyFirst.Application.DTOs.Auth;
using FamilyFirst.Application.Services.Interfaces;
using FluentValidation;

namespace FamilyFirst.Application.Validators;

public sealed class LoginWithPinRequestValidator : AbstractValidator<LoginWithPinRequest>
{
    public LoginWithPinRequestValidator(IRegexRuleProvider? rules = null)
    {
        RuleFor(request => request.PhoneNumber)
            .NotEmpty()
            .Must(IndianPhoneNumber.IsValid)
            .WithMessage(IndianPhoneNumber.ValidationMessage);

        RuleFor(request => request.CountryCode)
            .Must(value => string.IsNullOrWhiteSpace(value) || value.Trim() == IndianPhoneNumber.CountryCode)
            .WithMessage("Only Indian phone numbers (+91) are supported.");

        // Shape only (6 digits). Trivial PINs are refused when a PIN is set, not at sign-in.
        RuleFor(request => request.Pin)
            .NotEmpty()
            .Must(pin => PinValidator.IsSixDigits(rules, "VerifyPin", pin))
            .WithMessage(PinValidator.FormatMessage);
    }
}
