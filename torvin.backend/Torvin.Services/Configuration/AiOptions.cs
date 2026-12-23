using System.ComponentModel.DataAnnotations;

namespace Torvin.Services.Configuration;

public sealed class AiOptions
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
}
