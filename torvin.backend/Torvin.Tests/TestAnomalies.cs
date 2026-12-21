using Microsoft.Extensions.Options;
using Torvin.Services.Anomalies;
using Torvin.Services.Configuration;

namespace Torvin.Tests;

// Detektor s istim težinama i pragom kao u .env.example
internal static class TestAnomalies
{
    public static AnomalyOptions Options() => new()
    {
        WeightAmount = 0.40m,
        WeightFrequency = 0.20m,
        WeightTime = 0.15m,
        WeightRecipient = 0.25m,
        Threshold = 0.55m,
    };

    public static AnomalyDetector Detector(AnomalyOptions? options = null) =>
        new(Microsoft.Extensions.Options.Options.Create(options ?? Options()));
}
