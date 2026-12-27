using Microsoft.Extensions.Options;
using RabbitMQ.Client;
using Torvin.Services.Configuration;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Jedna konekcija za sve consumere Workera, a svaki consumer otvara svoj kanal. Otvara se pri prvom traženju
public sealed class RabbitMqConnectionProvider(IOptions<RabbitMqOptions> options,
    ILogger<RabbitMqConnectionProvider> logger) : IAsyncDisposable
{
    private readonly SemaphoreSlim _lock = new(1, 1);
    private IConnection? _connection;

    public async Task<IConnection> GetAsync(CancellationToken cancellationToken)
    {
        await _lock.WaitAsync(cancellationToken);
        try
        {
            // Konekcija s automatskim oporavkom ostaje ista i kad se broker restartuje
            return _connection ??= await OpenAsync(cancellationToken);
        }
        finally
        {
            _lock.Release();
        }
    }

    // Bez ovih zapisa bi Worker poslije prekida samo utihnuo, a iz loga se ne bi vidjelo zašto
    private async Task<IConnection> OpenAsync(CancellationToken cancellationToken)
    {
        var connection = await RabbitMqConnectionFactory.Create(options.Value, "torvin-worker")
            .CreateConnectionAsync(cancellationToken);
        connection.ConnectionShutdownAsync += (_, reason) =>
        {
            if (reason.Initiator != ShutdownInitiator.Application)
            {
                logger.LogError("Veza s RabbitMQ-om je prekinuta: {Reason}. Worker čeka da se obnovi.", reason.ReplyText);
            }

            return Task.CompletedTask;
        };
        connection.RecoverySucceededAsync += (_, _) =>
        {
            logger.LogInformation("Veza s RabbitMQ-om je obnovljena.");
            return Task.CompletedTask;
        };
        connection.ConnectionRecoveryErrorAsync += (_, error) =>
        {
            logger.LogWarning(error.Exception, "Obnova veze s RabbitMQ-om nije uspjela, pokušava se ponovo.");
            return Task.CompletedTask;
        };
        return connection;
    }

    public async ValueTask DisposeAsync()
    {
        if (_connection is not null)
        {
            await _connection.DisposeAsync();
        }

        _lock.Dispose();
    }
}
