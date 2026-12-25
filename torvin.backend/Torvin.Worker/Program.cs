using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Messaging;
using Torvin.Services.Notifications;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Worker.Anomalies;
using Torvin.Worker.Budgets;
using Torvin.Worker.Cards;
using Torvin.Worker.Consumers;
using Torvin.Worker.Email;
using Torvin.Worker.NewsScheduling;
using Torvin.Worker.StandingOrders;

DotEnvLoader.LoadIfDevelopment();

var builder = Host.CreateApplicationBuilder(args);

builder.Services.AddDatabaseOptions();
builder.Services.AddRabbitMqOptions();
builder.Services.AddSmtpOptions();
builder.Services.AddStandingOrderSchedulerOptions();
builder.Services.AddAnomalyOptions();
builder.Services.AddNewsSchedulerOptions();

builder.Services.AddTorvinDatabase();

builder.Services.AddSingleton<RabbitMqConnectionProvider>();
builder.Services.AddSingleton<RetryPolicy>();
builder.Services.AddSingleton<IMessagePublisher, RabbitMqPublisher>();

builder.Services.AddSingleton<IEmailSender, SmtpEmailSender>();
builder.Services.AddSingleton<EmailMessageHandler>();
builder.Services.AddHostedService<EmailConsumer>();

// Handleri koji pišu u bazu su scoped: consumer pravi novi scope za svaku poruku
builder.Services.AddScoped<NotificationWriter>();
builder.Services.AddScoped<TransactionCompletedHandler>();
builder.Services.AddScoped<CardStatusChangedHandler>();
builder.Services.AddScoped<MoneyRequestStatusChangedHandler>();
builder.Services.AddScoped<ReversalDecidedHandler>();
builder.Services.AddScoped<StandingOrderCancelledHandler>();
builder.Services.AddScoped<SavingsGoalReachedHandler>();
builder.Services.AddScoped<BudgetChecker>();
builder.Services.AddScoped<AnomalyChecker>();
builder.Services.AddScoped<TransactionAnomalyHandler>();
builder.Services.AddScoped<TransactionBudgetHandler>();
builder.Services.AddScoped<TransactionCategorizedHandler>();
builder.Services.AddScoped<NewsPublishedHandler>();
builder.Services.AddHostedService<TransactionCompletedConsumer>();
builder.Services.AddHostedService<CardStatusChangedConsumer>();
builder.Services.AddHostedService<MoneyRequestStatusChangedConsumer>();
builder.Services.AddHostedService<ReversalDecidedConsumer>();
builder.Services.AddHostedService<StandingOrderCancelledConsumer>();
builder.Services.AddHostedService<SavingsGoalReachedConsumer>();
builder.Services.AddHostedService<TransactionBudgetConsumer>();
builder.Services.AddHostedService<TransactionCategorizedConsumer>();
builder.Services.AddHostedService<TransactionAnomalyConsumer>();
builder.Services.AddHostedService<NewsPublishedConsumer>();
builder.Services.AddHostedService<NewsScheduler>();

// Izvršenje trajnih naloga ide kroz isto knjiženje kao API (TransactionService). Njegov konstruktor traži prijavljenog
// korisnika, kojeg u Workeru nema: izvršenje naloga ga ne čita, a pristupnik HTTP konteksta ovdje vraća null
builder.Services.AddHttpContextAccessor();
builder.Services.AddScoped<ICurrentUserService, CurrentUserService>();
builder.Services.AddScoped<IAuditService, AuditService>();
builder.Services.AddScoped<ITransactionService, TransactionService>();
builder.Services.AddScoped<StandingOrderDueHandler>();
builder.Services.AddHostedService<StandingOrderDueConsumer>();
builder.Services.AddHostedService<StandingOrderScheduler>();

// Istek kartice ide kroz isti prelaz kao API (CardService), samo što je akter sistem, a ne korisnik
builder.Services.AddScoped<IEmailCodeService, EmailCodeService>();
builder.Services.AddScoped<ICardService, CardService>();
builder.Services.AddScoped<CardExpiryDueHandler>();
builder.Services.AddHostedService<CardExpiryDueConsumer>();
builder.Services.AddHostedService<CardExpiryScheduler>();

using var host = builder.Build();

// StartAsync pokreće i provjeru Options, pa se start loguje tek kad je konfiguracija ispravna
await host.StartAsync();
host.Services.GetRequiredService<ILogger<Program>>().LogInformation("Torvin.Worker je pokrenut.");
await host.WaitForShutdownAsync();
