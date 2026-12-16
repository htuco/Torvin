using System.ComponentModel.DataAnnotations;

namespace Torvin.Services.Configuration;

// Težine signala i prag detekcije anomalija. Skor je ponderisani prosjek signala, pa težine ne moraju imati zbir 1, ali
// bar jedna mora biti veća od 0
public sealed class AnomalyOptions : IValidatableObject
{
    [Range(0d, 1d, ErrorMessage = EnvVars.AnomalyWeightAmount + ConfigRules.ZeroToOne)]
    public decimal WeightAmount { get; set; }

    [Range(0d, 1d, ErrorMessage = EnvVars.AnomalyWeightFrequency + ConfigRules.ZeroToOne)]
    public decimal WeightFrequency { get; set; }

    [Range(0d, 1d, ErrorMessage = EnvVars.AnomalyWeightTime + ConfigRules.ZeroToOne)]
    public decimal WeightTime { get; set; }

    [Range(0d, 1d, ErrorMessage = EnvVars.AnomalyWeightRecipient + ConfigRules.ZeroToOne)]
    public decimal WeightRecipient { get; set; }

    [Range(0.01d, 1d, ErrorMessage = EnvVars.AnomalyThreshold + " mora biti broj između 0,01 i 1.")]
    public decimal Threshold { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (WeightAmount + WeightFrequency + WeightTime + WeightRecipient <= 0)
        {
            yield return new ValidationResult("Bar jedna težina anomalije (ANOMALY_WEIGHT_*) mora biti veća od 0.");
        }
    }
}
