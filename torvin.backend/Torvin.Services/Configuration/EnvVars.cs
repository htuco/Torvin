namespace Torvin.Services.Configuration;

// Imena env varijabli na jednom mjestu: čitanje i poruke grešaka koriste iste konstante
public static class EnvVars
{
    public const string DbHost = "DB_HOST";
    public const string DbPort = "DB_PORT";
    public const string DbName = "DB_NAME";
    public const string DbUser = "DB_USER";
    public const string SqlSaPassword = "SQL_SA_PASSWORD";

    public const string JwtKey = "JWT_KEY";
    public const string JwtIssuer = "JWT_ISSUER";
    public const string JwtAudience = "JWT_AUDIENCE";
    public const string JwtExpiresMinutes = "JWT_EXPIRES_MINUTES";

    public const string ReceiveCodeKey = "RECEIVE_CODE_KEY";

    public const string RabbitMqHost = "RABBITMQ_HOST";
    public const string RabbitMqPort = "RABBITMQ_PORT";
    public const string RabbitMqUser = "RABBITMQ_USER";
    public const string RabbitMqPassword = "RABBITMQ_PASSWORD";

    public const string SmtpHost = "SMTP_HOST";
    public const string SmtpPort = "SMTP_PORT";
    public const string SmtpUser = "SMTP_USER";
    public const string SmtpPassword = "SMTP_PASSWORD";
    public const string SmtpUseSsl = "SMTP_USE_SSL";
    public const string SmtpFrom = "SMTP_FROM";

    public const string StandingOrderIntervalSeconds = "STANDING_ORDER_INTERVAL_SECONDS";

    public const string NewsImageMaxBytes = "NEWS_IMAGE_MAX_BYTES";
    public const string NewsIntervalSeconds = "NEWS_INTERVAL_SECONDS";

    public const string AnomalyWeightAmount = "ANOMALY_WEIGHT_AMOUNT";
    public const string AnomalyWeightFrequency = "ANOMALY_WEIGHT_FREQUENCY";
    public const string AnomalyWeightTime = "ANOMALY_WEIGHT_TIME";
    public const string AnomalyWeightRecipient = "ANOMALY_WEIGHT_RECIPIENT";
    public const string AnomalyThreshold = "ANOMALY_THRESHOLD";

    public const string AiBaseUrl = "AI_BASE_URL";
    public const string AiApiKey = "AI_API_KEY";
    public const string AiModel = "AI_MODEL";
    public const string AiTimeoutSeconds = "AI_TIMEOUT_SECONDS";
    public const string AiDailyMessageLimit = "AI_DAILY_MESSAGE_LIMIT";
    public const string AiFallbackBaseUrl = "AI_FALLBACK_BASE_URL";
    public const string AiFallbackModel = "AI_FALLBACK_MODEL";

    public const string CorsOrigins = "CORS_ORIGINS";
    public const string ApiPort = "API_PORT";

    // Varijable frameworka koje čitamo
    public const string AspNetCoreEnvironment = "ASPNETCORE_ENVIRONMENT";
    public const string DotnetEnvironment = "DOTNET_ENVIRONMENT";
    public const string AspNetCoreUrls = "ASPNETCORE_URLS";
    public const string AspNetCoreHttpPorts = "ASPNETCORE_HTTP_PORTS";
}
