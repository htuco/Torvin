using Microsoft.Extensions.DependencyInjection;
using Torvin.Services.Reports;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Services;

public static class ServiceExtensions
{
    public static IServiceCollection AddTorvinServices(this IServiceCollection services)
    {
        services.AddHttpContextAccessor();
        services.AddMemoryCache();

        services.AddSingleton<IJwtTokenService, JwtTokenService>();
        services.AddSingleton<IReceiveCodeSigner, ReceiveCodeSigner>();
        services.AddScoped<ICurrentUserService, CurrentUserService>();
        services.AddScoped<ITokenRevocationService, TokenRevocationService>();
        services.AddScoped<IActiveUserCheck, ActiveUserCheck>();
        services.AddScoped<IEmailCodeService, EmailCodeService>();
        services.AddScoped<IAuthService, AuthService>();

        services.AddSingleton<ReferenceDataCache>();
        services.AddScoped<ICardTypeService, CardTypeService>();
        services.AddScoped<ICardStatusService, CardStatusService>();
        services.AddScoped<ICurrencyService, CurrencyService>();
        services.AddScoped<ITransactionTypeService, TransactionTypeService>();
        services.AddScoped<ITransactionStatusService, TransactionStatusService>();
        services.AddScoped<ITransactionCategoryService, TransactionCategoryService>();
        services.AddScoped<IRoleService, RoleService>();
        services.AddScoped<IAuditService, AuditService>();
        services.AddScoped<ICardService, CardService>();
        services.AddScoped<ITransactionService, TransactionService>();
        services.AddScoped<IMoneyRequestService, MoneyRequestService>();
        services.AddScoped<IReversalRequestService, ReversalRequestService>();
        services.AddScoped<IStandingOrderService, StandingOrderService>();
        services.AddScoped<ISavingsGoalService, SavingsGoalService>();
        services.AddScoped<IBudgetService, BudgetService>();
        services.AddScoped<IAnomalyService, AnomalyService>();
        services.AddScoped<IRecipientService, RecipientService>();
        services.AddScoped<IFavoriteRecipientService, FavoriteRecipientService>();
        services.AddScoped<IReceiveCodeService, ReceiveCodeService>();
        services.AddScoped<IDashboardService, DashboardService>();
        services.AddScoped<IAdminDashboardService, AdminDashboardService>();
        services.AddScoped<IUserService, UserService>();
        services.AddScoped<IReportService, ReportService>();
        services.AddScoped<INotificationService, NotificationService>();
        services.AddScoped<INewsService, NewsService>();
        return services;
    }
}
