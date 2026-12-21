using System.ComponentModel.DataAnnotations;

namespace Torvin.Services.Configuration;

public sealed class NewsImageOptions
{
    [Range(ConfigRules.MinNewsImageBytes, ConfigRules.MaxNewsImageBytes,
        ErrorMessage = EnvVars.NewsImageMaxBytes + " mora biti broj bajtova između {1} i {2}.")]
    public int MaxBytes { get; set; }
}
