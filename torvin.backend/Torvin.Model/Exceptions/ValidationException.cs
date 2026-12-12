namespace Torvin.Model.Exceptions;

public sealed class ValidationException(IReadOnlyDictionary<string, string[]> errors)
    : Exception(DefaultMessage)
{
    public const string DefaultMessage = "Podaci nisu ispravni.";

    public IReadOnlyDictionary<string, string[]> Errors { get; } = errors;

    // Greška jednog polja, prikazuje se ispod tog polja na klijentu
    public static ValidationException ForField(string field, string message) =>
        new(new Dictionary<string, string[]> { [field] = [message] });
}
