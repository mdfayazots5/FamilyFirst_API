// FF-174 one-off tool: gives existing accounts a temporary 6-digit PIN.
//
// Run:   dotnet run --project API/Tools/PinHashTool
// It asks for each mobile number and a temporary PIN (the PIN is typed hidden and is never printed or saved), then
// prints one SQL UPDATE per user containing ONLY the salted PBKDF2 hash. Nothing is written to a file or a database;
// run the printed statements yourself in the Supabase SQL editor, then share each temporary PIN with its owner.
// Each user changes it after the first sign-in (the once-a-day limit is clear for the first change).
//
// Never commit the printed statements together with the PINs; the statements hold hashes only.
using System.Text;
using FamilyFirst.Application.Common.Models;
using FamilyFirst.Application.Common.Security;

Console.WriteLine("FamilyFirst temporary PIN tool (FF-174). Leave the mobile number empty to finish.");
Console.WriteLine();

var statements = new List<string>();

while (true)
{
    Console.Write("Mobile number (10 digits or +91...): ");
    var phoneInput = Console.ReadLine()?.Trim();
    if (string.IsNullOrEmpty(phoneInput))
    {
        break;
    }

    if (!IndianPhoneNumber.IsValid(phoneInput))
    {
        Console.WriteLine("  Not a valid Indian mobile number. Skipped.");
        continue;
    }

    var phone = IndianPhoneNumber.Normalize(phoneInput);

    var pin = ReadHidden("  Temporary 6-digit PIN (hidden): ");
    if (!IsAcceptable(pin))
    {
        Console.WriteLine("  PIN must be exactly 6 digits, not all the same digit, not 123456 or 654321. Skipped.");
        continue;
    }

    var again = ReadHidden("  Type the PIN again (hidden): ");
    if (again != pin)
    {
        Console.WriteLine("  The two PINs differ. Skipped.");
        continue;
    }

    var hash = PinHasher.Hash(pin);
    statements.Add(
        "UPDATE dbo.\"tblUser\" SET \"PinHash\" = '" + hash + "', \"PasswordHash\" = NULL, \"PinChangedAt\" = NULL, " +
        "\"FailedLoginAttemptCount\" = 0, \"LockoutUntil\" = NULL " +
        "WHERE \"PhoneNumber\" = '" + phone + "' AND \"IsDeleted\" = false;");
    Console.WriteLine("  Added " + phone + ".");
}

if (statements.Count == 0)
{
    Console.WriteLine("Nothing to print.");
    return;
}

Console.WriteLine();
Console.WriteLine("-- Run in the Supabase SQL editor. Each statement must report 1 row updated.");
Console.WriteLine("BEGIN;");
foreach (var statement in statements)
{
    Console.WriteLine(statement);
}

Console.WriteLine("COMMIT;");

static bool IsAcceptable(string pin) =>
    pin.Length == 6
    && pin.All(char.IsAsciiDigit)
    && pin.Distinct().Count() > 1
    && pin is not ("123456" or "654321");

static string ReadHidden(string prompt)
{
    Console.Write(prompt);
    var buffer = new StringBuilder();
    while (true)
    {
        var key = Console.ReadKey(intercept: true);
        if (key.Key == ConsoleKey.Enter)
        {
            Console.WriteLine();
            return buffer.ToString();
        }

        if (key.Key == ConsoleKey.Backspace)
        {
            if (buffer.Length > 0)
            {
                buffer.Length--;
            }

            continue;
        }

        if (!char.IsControl(key.KeyChar))
        {
            buffer.Append(key.KeyChar);
        }
    }
}
