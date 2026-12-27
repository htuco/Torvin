using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Validation;

// Isto pravilo kao u formama: domena mora imati tačku. Ugrađeni EmailAddress prima i "a@b"
[AttributeUsage(AttributeTargets.Property)]
public sealed class EmailFormatAttribute() : RegularExpressionAttribute(@"^[^@\s]+@[^@\s]+\.[^@\s]+$")
{
    public const string InvalidEmail = "Email nije u ispravnom formatu (npr. ime@domena.ba).";

    public override string FormatErrorMessage(string name) => InvalidEmail;
}
