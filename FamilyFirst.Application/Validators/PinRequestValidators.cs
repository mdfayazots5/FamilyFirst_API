using FamilyFirst.Application.Services.Interfaces;
using FamilyFirst.Application.DTOs.Auth;
using FluentValidation;

namespace FamilyFirst.Application.Validators;

public sealed class SetPinRequestValidator : AbstractValidator<SetPinRequest>
{
    public SetPinRequestValidator(IRegexRuleProvider? rules = null)
    {
        RuleFor(request => request.Pin)
            .NotEmpty()
            .Must(pin => PinValidator.IsValid(rules, "SetPin", pin))
            .WithMessage(PinValidator.StrongPinMessage);
    }
}

internal static class PinValidator
{
    public const string FormatMessage = "PIN must be exactly 6 numeric digits.";

    public const string StrongPinMessage =
        "PIN must be exactly 6 numeric digits, not all the same digit, and not 123456 or 654321.";

    private static readonly HashSet<string> BannedPins = new(StringComparer.Ordinal) { "123456", "654321" };

    /// <summary>Six digits (the rule is read from the database when present; this is the fallback).</summary>
    public static bool IsSixDigits(IRegexRuleProvider? rules, string method, string? pin)
    {
        return pin is not null
            && pin.Length == 6
            && DatabaseRegex.Matches(rules, method, "Pin", pin, @"\A\d{6}\z");
    }

    /// <summary>A PIN that may be set: six digits, not all the same digit, not a plain sequence.</summary>
    public static bool IsValid(IRegexRuleProvider? rules, string method, string? pin)
    {
        return IsSixDigits(rules, method, pin)
            && pin!.Distinct().Count() > 1
            && !BannedPins.Contains(pin);
    }
}

public sealed class SetMemberPinRequestValidator : AbstractValidator<FamilyFirst.Application.DTOs.Family.SetMemberPinRequest>
{
    public SetMemberPinRequestValidator(IRegexRuleProvider? rules = null)
    {
        RuleFor(request => request.Pin)
            .NotEmpty()
            .Must(pin => PinValidator.IsValid(rules, "SetPin", pin))
            .WithMessage(PinValidator.StrongPinMessage);
    }
}
