using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Torvin.Services.Configuration;

namespace Torvin.Tests;

public class OptionsValidationTests
{
    private static ServiceProvider BuildProvider(Dictionary<string, string?> variables, Action<IServiceCollection> register)
    {
        var services = new ServiceCollection();
        services.AddSingleton<IConfiguration>(new ConfigurationBuilder().AddInMemoryCollection(variables).Build());
        register(services);
        return services.BuildServiceProvider();
    }

    [Fact]
    public void MissingVariables_ErrorNamesVariables()
    {
        using var provider = BuildProvider([], services => services.AddRabbitMqOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<RabbitMqOptions>>().Value);

        Assert.Contains("RABBITMQ_HOST nije zadan.", exception.Message);
        Assert.Contains("RABBITMQ_PORT", exception.Message);
        Assert.Contains("RABBITMQ_USER nije zadan.", exception.Message);
        Assert.Contains("RABBITMQ_PASSWORD nije zadan.", exception.Message);
    }

    [Fact]
    public void MissingDatabaseVariables_ErrorNamesVariables()
    {
        using var provider = BuildProvider([], services => services.AddDatabaseOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<DatabaseOptions>>().Value);

        Assert.Contains("DB_HOST nije zadan.", exception.Message);
        Assert.Contains("DB_PORT", exception.Message);
        Assert.Contains("DB_NAME nije zadan.", exception.Message);
        Assert.Contains("DB_USER nije zadan.", exception.Message);
        Assert.Contains("SQL_SA_PASSWORD nije zadan.", exception.Message);
    }

    [Theory]
    [InlineData("http://localhost:11434/v1", null)]
    [InlineData(null, "gemma3:4b")]
    public void HalfConfiguredAiFallback_IsRejected(string? url, string? model)
    {
        var variables = new Dictionary<string, string?>
        {
            ["AI_BASE_URL"] = "http://ai-test/v1",
            ["AI_MODEL"] = "test-model",
            ["AI_TIMEOUT_SECONDS"] = "30",
            ["AI_DAILY_MESSAGE_LIMIT"] = "30",
            ["AI_FALLBACK_BASE_URL"] = url,
            ["AI_FALLBACK_MODEL"] = model,
        };
        using var provider = BuildProvider(variables, services => services.AddAiOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<AiOptions>>().Value);

        Assert.Contains("AI_FALLBACK_BASE_URL i AI_FALLBACK_MODEL se postavljaju zajedno.", exception.Message);
    }

    [Fact]
    public void ShortJwtKey_ErrorDoesNotContainValue()
    {
        var variables = new Dictionary<string, string?>
        {
            ["JWT_KEY"] = "tajni-kljuc",
            ["JWT_ISSUER"] = "torvin",
            ["JWT_AUDIENCE"] = "torvin",
            ["JWT_EXPIRES_MINUTES"] = "60",
        };
        using var provider = BuildProvider(variables, services => services.AddJwtOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<JwtOptions>>().Value);

        Assert.Contains("JWT_KEY mora imati najmanje 32 znaka.", exception.Message);
        Assert.DoesNotContain("tajni-kljuc", exception.Message);
    }

    [Fact]
    public void ShortReceiveCodeKey_ErrorDoesNotContainValue()
    {
        using var provider = BuildProvider(new Dictionary<string, string?> { ["RECEIVE_CODE_KEY"] = "kratak-qr-kljuc" },
            services => services.AddReceiveCodeOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<ReceiveCodeOptions>>().Value);

        Assert.Contains("RECEIVE_CODE_KEY mora imati najmanje 32 znaka.", exception.Message);
        Assert.DoesNotContain("kratak-qr-kljuc", exception.Message);
    }

    [Fact]
    public void InvalidPort_ErrorNamesVariableWithoutValue()
    {
        var variables = new Dictionary<string, string?>
        {
            ["SMTP_HOST"] = "mailpit",
            ["SMTP_PORT"] = "nije-broj",
            ["SMTP_FROM"] = "torvin@torvin.local",
        };
        using var provider = BuildProvider(variables, services => services.AddSmtpOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<SmtpOptions>>().Value);

        Assert.Contains("SMTP_PORT mora biti broj između 1 i 65535.", exception.Message);
        Assert.DoesNotContain("nije-broj", exception.Message);
    }

    [Fact]
    public void SmtpWithoutCredentials_IsValid()
    {
        var variables = new Dictionary<string, string?>
        {
            ["SMTP_HOST"] = "mailpit",
            ["SMTP_PORT"] = "1025",
            ["SMTP_FROM"] = "torvin@torvin.local",
        };
        using var provider = BuildProvider(variables, services => services.AddSmtpOptions());

        var options = provider.GetRequiredService<IOptions<SmtpOptions>>().Value;

        Assert.Equal(1025, options.Port);
        Assert.Equal("", options.User);
        Assert.False(options.UseSsl);
    }

    [Fact]
    public void InvalidApiPort_ErrorNamesVariableWithoutValue()
    {
        using var provider = BuildProvider(
            new Dictionary<string, string?> { [EnvVars.ApiPort] = "70000" },
            services => services.AddApiOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<ApiOptions>>().Value);

        Assert.Contains("API_PORT mora biti broj između 1 i 65535.", exception.Message);
        Assert.DoesNotContain("70000", exception.Message);
    }

    [Fact]
    public void CorsOrigins_AreSplitAndTrimmed()
    {
        var variables = new Dictionary<string, string?> { ["CORS_ORIGINS"] = "http://localhost:5000, http://localhost:3000" };
        using var provider = BuildProvider(variables, services => services.AddCorsOptions());

        var options = provider.GetRequiredService<IOptions<CorsOptions>>().Value;

        Assert.Equal(["http://localhost:5000", "http://localhost:3000"], options.Origins);
    }

    [Fact]
    public void MissingCorsOrigins_ErrorNamesVariable()
    {
        using var provider = BuildProvider([], services => services.AddCorsOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<CorsOptions>>().Value);

        Assert.Contains("CORS_ORIGINS nije zadan.", exception.Message);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("5")]
    [InlineData("7200")]
    [InlineData("minuta")]
    public void InvalidSchedulerInterval_ErrorNamesVariable(string? value)
    {
        var variables = new Dictionary<string, string?> { ["STANDING_ORDER_INTERVAL_SECONDS"] = value };
        using var provider = BuildProvider(variables, services => services.AddStandingOrderSchedulerOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<StandingOrderSchedulerOptions>>().Value);

        Assert.Contains("STANDING_ORDER_INTERVAL_SECONDS mora biti broj sekundi između 10 i 3600.", exception.Message);
    }

    [Fact]
    public void SchedulerInterval_IsRead()
    {
        var variables = new Dictionary<string, string?> { ["STANDING_ORDER_INTERVAL_SECONDS"] = "60" };
        using var provider = BuildProvider(variables, services => services.AddStandingOrderSchedulerOptions());

        Assert.Equal(60, provider.GetRequiredService<IOptions<StandingOrderSchedulerOptions>>().Value.IntervalSeconds);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("5")]
    public void InvalidNewsSchedulerInterval_ErrorNamesVariable(string? value)
    {
        var variables = new Dictionary<string, string?> { ["NEWS_INTERVAL_SECONDS"] = value };
        using var provider = BuildProvider(variables, services => services.AddNewsSchedulerOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<NewsSchedulerOptions>>().Value);

        Assert.Contains("NEWS_INTERVAL_SECONDS mora biti broj sekundi između 10 i 3600.", exception.Message);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("1000")]
    [InlineData("20000000")]
    public void InvalidNewsImageMaxBytes_ErrorNamesVariable(string? value)
    {
        var variables = new Dictionary<string, string?> { ["NEWS_IMAGE_MAX_BYTES"] = value };
        using var provider = BuildProvider(variables, services => services.AddNewsImageOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<NewsImageOptions>>().Value);

        Assert.Contains("NEWS_IMAGE_MAX_BYTES mora biti broj bajtova između 102400 i 10485760.", exception.Message);
    }

    [Fact]
    public void NewsImageMaxBytes_IsRead()
    {
        var variables = new Dictionary<string, string?> { ["NEWS_IMAGE_MAX_BYTES"] = "2097152" };
        using var provider = BuildProvider(variables, services => services.AddNewsImageOptions());

        Assert.Equal(2097152, provider.GetRequiredService<IOptions<NewsImageOptions>>().Value.MaxBytes);
    }

    [Fact]
    public void MissingAnomalyVariables_ErrorNamesVariables()
    {
        using var provider = BuildProvider([], services => services.AddAnomalyOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<AnomalyOptions>>().Value);

        Assert.Contains("ANOMALY_WEIGHT_AMOUNT mora biti broj između 0 i 1", exception.Message);
        Assert.Contains("ANOMALY_WEIGHT_RECIPIENT", exception.Message);
        Assert.Contains("ANOMALY_THRESHOLD", exception.Message);
    }

    // Decimalne granice: -0,4 i 1,4 nisu težine (int granice bi ih zaokružile na 0 i 1)
    [Theory]
    [InlineData("-0.4")]
    [InlineData("1.4")]
    public void AnomalyWeightOutsideZeroToOne_IsRejected(string value)
    {
        var variables = new Dictionary<string, string?>
        {
            ["ANOMALY_WEIGHT_AMOUNT"] = value,
            ["ANOMALY_WEIGHT_FREQUENCY"] = "0.20",
            ["ANOMALY_WEIGHT_TIME"] = "0.15",
            ["ANOMALY_WEIGHT_RECIPIENT"] = "0.25",
            ["ANOMALY_THRESHOLD"] = "0.55",
        };
        using var provider = BuildProvider(variables, services => services.AddAnomalyOptions());

        var exception = Assert.Throws<OptionsValidationException>(
            () => provider.GetRequiredService<IOptions<AnomalyOptions>>().Value);

        Assert.Contains("ANOMALY_WEIGHT_AMOUNT mora biti broj između 0 i 1", exception.Message);
    }

    [Fact]
    public void AnomalyOptions_AreRead_AndAllZeroWeightsAreRejected()
    {
        var variables = new Dictionary<string, string?>
        {
            ["ANOMALY_WEIGHT_AMOUNT"] = "0.40",
            ["ANOMALY_WEIGHT_FREQUENCY"] = "0.20",
            ["ANOMALY_WEIGHT_TIME"] = "0.15",
            ["ANOMALY_WEIGHT_RECIPIENT"] = "0.25",
            ["ANOMALY_THRESHOLD"] = "0.55",
        };
        using var provider = BuildProvider(variables, services => services.AddAnomalyOptions());
        var zero = variables.ToDictionary(v => v.Key, v => v.Key == "ANOMALY_THRESHOLD" ? v.Value : "0");
        using var zeroProvider = BuildProvider(zero, services => services.AddAnomalyOptions());

        var options = provider.GetRequiredService<IOptions<AnomalyOptions>>().Value;
        var exception = Assert.Throws<OptionsValidationException>(
            () => zeroProvider.GetRequiredService<IOptions<AnomalyOptions>>().Value);

        Assert.Equal((0.40m, 0.55m), (options.WeightAmount, options.Threshold));
        Assert.Contains("Bar jedna težina anomalije", exception.Message);
    }
}
