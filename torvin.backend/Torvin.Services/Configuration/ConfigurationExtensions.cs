using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace Torvin.Services.Configuration;

public static class ConfigurationExtensions
{
    public static IServiceCollection AddDatabaseOptions(this IServiceCollection services) =>
        services.AddEnvOptions<DatabaseOptions>((o, c) =>
        {
            o.Host = c[EnvVars.DbHost] ?? "";
            o.Port = ReadInt(c, EnvVars.DbPort);
            o.Name = c[EnvVars.DbName] ?? "";
            o.User = c[EnvVars.DbUser] ?? "";
            o.Password = c[EnvVars.SqlSaPassword] ?? "";
        });

    public static IServiceCollection AddJwtOptions(this IServiceCollection services) =>
        services.AddEnvOptions<JwtOptions>((o, c) =>
        {
            o.Key = c[EnvVars.JwtKey] ?? "";
            o.Issuer = c[EnvVars.JwtIssuer] ?? "";
            o.Audience = c[EnvVars.JwtAudience] ?? "";
            o.ExpiresMinutes = ReadInt(c, EnvVars.JwtExpiresMinutes);
        });

    public static IServiceCollection AddReceiveCodeOptions(this IServiceCollection services) =>
        services.AddEnvOptions<ReceiveCodeOptions>((o, c) =>
        {
            o.Key = c[EnvVars.ReceiveCodeKey] ?? "";
        });

    public static IServiceCollection AddRabbitMqOptions(this IServiceCollection services) =>
        services.AddEnvOptions<RabbitMqOptions>((o, c) =>
        {
            o.Host = c[EnvVars.RabbitMqHost] ?? "";
            o.Port = ReadInt(c, EnvVars.RabbitMqPort);
            o.User = c[EnvVars.RabbitMqUser] ?? "";
            o.Password = c[EnvVars.RabbitMqPassword] ?? "";
        });

    public static IServiceCollection AddSmtpOptions(this IServiceCollection services) =>
        services.AddEnvOptions<SmtpOptions>((o, c) =>
        {
            o.Host = c[EnvVars.SmtpHost] ?? "";
            o.Port = ReadInt(c, EnvVars.SmtpPort);
            o.User = c[EnvVars.SmtpUser] ?? "";
            o.Password = c[EnvVars.SmtpPassword] ?? "";
            o.UseSsl = bool.TryParse(c[EnvVars.SmtpUseSsl], out var useSsl) && useSsl;
            o.From = c[EnvVars.SmtpFrom] ?? "";
        });

    public static IServiceCollection AddStandingOrderSchedulerOptions(this IServiceCollection services) =>
        services.AddEnvOptions<StandingOrderSchedulerOptions>((o, c) =>
        {
            o.IntervalSeconds = ReadInt(c, EnvVars.StandingOrderIntervalSeconds);
        });

    public static IServiceCollection AddNewsSchedulerOptions(this IServiceCollection services) =>
        services.AddEnvOptions<NewsSchedulerOptions>((o, c) =>
        {
            o.IntervalSeconds = ReadInt(c, EnvVars.NewsIntervalSeconds);
        });

    public static IServiceCollection AddNewsImageOptions(this IServiceCollection services) =>
        services.AddEnvOptions<NewsImageOptions>((o, c) =>
        {
            o.MaxBytes = ReadInt(c, EnvVars.NewsImageMaxBytes);
        });

    // Nepostavljena ili neispravna težina je -1, pa je hvata [Range] s porukom koja imenuje varijablu
    public static IServiceCollection AddAnomalyOptions(this IServiceCollection services) =>
        services.AddEnvOptions<AnomalyOptions>((o, c) =>
        {
            o.WeightAmount = ReadDecimal(c, EnvVars.AnomalyWeightAmount);
            o.WeightFrequency = ReadDecimal(c, EnvVars.AnomalyWeightFrequency);
            o.WeightTime = ReadDecimal(c, EnvVars.AnomalyWeightTime);
            o.WeightRecipient = ReadDecimal(c, EnvVars.AnomalyWeightRecipient);
            o.Threshold = ReadDecimal(c, EnvVars.AnomalyThreshold);
        });

    public static IServiceCollection AddAiOptions(this IServiceCollection services) =>
        services.AddEnvOptions<AiOptions>((o, c) =>
        {
            o.BaseUrl = c[EnvVars.AiBaseUrl] ?? "";
            o.ApiKey = c[EnvVars.AiApiKey] ?? "";
            o.Model = c[EnvVars.AiModel] ?? "";
            o.TimeoutSeconds = ReadInt(c, EnvVars.AiTimeoutSeconds);
            o.DailyMessageLimit = ReadInt(c, EnvVars.AiDailyMessageLimit);
            o.FallbackBaseUrl = ReadOptional(c, EnvVars.AiFallbackBaseUrl);
            o.FallbackModel = ReadOptional(c, EnvVars.AiFallbackModel);
        });

    public static IServiceCollection AddApiOptions(this IServiceCollection services) =>
        services.AddEnvOptions<ApiOptions>((o, c) =>
        {
            o.Port = ReadInt(c, EnvVars.ApiPort);
        });

    public static IServiceCollection AddCorsOptions(this IServiceCollection services) =>
        services.AddEnvOptions<CorsOptions>((o, c) =>
        {
            o.Origins = (c[EnvVars.CorsOrigins] ?? "")
                .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        });

    // Varijable su ravna imena iz .env, pa se čitaju ručno, a ne kroz sekcije appsettings.json
    private static IServiceCollection AddEnvOptions<TOptions>(
        this IServiceCollection services, Action<TOptions, IConfiguration> bind)
        where TOptions : class
    {
        services.AddOptions<TOptions>()
            .Configure<IConfiguration>((options, configuration) => bind(options, configuration))
            .ValidateDataAnnotations()
            .ValidateOnStart();
        return services;
    }

    private static string? ReadOptional(IConfiguration configuration, string key) =>
        string.IsNullOrWhiteSpace(configuration[key]) ? null : configuration[key];

    // Neispravan broj postaje 0, pa ga hvata [Range] s porukom koja imenuje varijablu, bez vrijednosti
    private static int ReadInt(IConfiguration configuration, string name) =>
        int.TryParse(configuration[name], out var value) ? value : 0;

    // Decimalna tačka bez obzira na kulturu sistema (0.55), a neispravna vrijednost postaje -1
    private static decimal ReadDecimal(IConfiguration configuration, string name) =>
        decimal.TryParse(configuration[name], System.Globalization.NumberStyles.Number,
            System.Globalization.CultureInfo.InvariantCulture, out var value) ? value : -1;
}
