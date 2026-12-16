using System.ComponentModel.DataAnnotations;

namespace Torvin.Services.Configuration;

public sealed class StandingOrderSchedulerOptions
{
    [Range(ConfigRules.MinSchedulerIntervalSeconds, ConfigRules.MaxSchedulerIntervalSeconds,
        ErrorMessage = EnvVars.StandingOrderIntervalSeconds + " mora biti broj sekundi između {1} i {2}.")]
    public int IntervalSeconds { get; set; }
}
