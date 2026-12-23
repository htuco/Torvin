using System.ComponentModel.DataAnnotations;

namespace Torvin.Services.Configuration;

public sealed class AiOptions : IValidatableObject
{
    [Required(ErrorMessage = EnvVars.AiBaseUrl + " je obavezna.")]
    [Url(ErrorMessage = EnvVars.AiBaseUrl + " mora biti http ili https adresa.")]
    public string BaseUrl { get; set; } = "";

    // Smije biti prazan: sistem se pokreće i bez ključa, a asistent tada javlja da nije dostupan
    public string ApiKey { get; set; } = "";

    [Required(ErrorMessage = EnvVars.AiModel + " je obavezna.")]
    public string Model { get; set; } = "";

    [Range(1, 120, ErrorMessage = EnvVars.AiTimeoutSeconds + " mora biti broj sekundi između {1} i {2}.")]
    public int TimeoutSeconds { get; set; }

    [Range(1, 1000, ErrorMessage = EnvVars.AiDailyMessageLimit + " mora biti broj poruka između {1} i {2}.")]
    public int DailyMessageLimit { get; set; }

    // Rezervni servis (npr. lokalni model) se pita samo kad glavni ne odgovori. Bez njega ostaje samo glavni
    [Url(ErrorMessage = EnvVars.AiFallbackBaseUrl + " mora biti http ili https adresa.")]
    public string? FallbackBaseUrl { get; set; }

    public string? FallbackModel { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (FallbackBaseUrl is null != FallbackModel is null)
        {
            yield return new ValidationResult(
                $"{EnvVars.AiFallbackBaseUrl} i {EnvVars.AiFallbackModel} se postavljaju zajedno.");
        }
    }
}
