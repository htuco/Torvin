using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Enums;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Notifications;

namespace Torvin.Services.Messaging;

// Odluka o zahtjevu za poništenje ide na dva reda: ReversalDecided (Worker piše notifikacije) i email podnosiocu s
// obrazloženjem (isti obrazac kao AuthEmails: tekst sastavlja API, Worker ga šalje). Zovu ga odobravanje u
// TransactionService i odbijanje u ReversalRequestService, oba poslije snimanja
public static class ReversalDecisionMessages
{
    // Odluka je već snimljena, pa greška reda ne smije adminu javiti da odluka nije uspjela. Ostaje u logu. Svaka objava
    // ima svoj pokušaj: pad jedne ne preskače drugu, a log kaže tačno koja nije otišla
    public static async Task PublishAsync(TorvinDbContext context, IMessagePublisher publisher, ILogger logger,
        int reversalRequestId, CancellationToken cancellationToken)
    {
        EmailRequested email;
        ReversalRequestStatus status;
        try
        {
            var decision = await context.ReversalRequests.AsNoTracking()
                .Where(r => r.Id == reversalRequestId)
                .Select(r => new
                {
                    r.Status,
                    r.DecisionReason,
                    r.RequestedByUser.Email,
                    r.RequestedByUser.FirstName,
                    r.Transaction.ReferenceNumber,
                    r.Transaction.Amount,
                    CurrencyCode = r.Transaction.Currency.Code,
                })
                .SingleAsync(cancellationToken);
            status = decision.Status;
            email = Email(decision.Email, decision.FirstName, decision.ReferenceNumber,
                NotificationTemplates.Amount(decision.Amount, decision.CurrencyCode), decision.Status,
                decision.DecisionReason);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Podaci za odluku o zahtjevu za poništenje {ReversalRequestId} nisu pročitani, ništa nije objavljeno.",
                reversalRequestId);
            return;
        }

        try
        {
            await publisher.PublishAsync(QueueNames.ReversalDecided,
                new ReversalDecided(Guid.NewGuid(), reversalRequestId, status), cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Odluka o zahtjevu za poništenje {ReversalRequestId} nije objavljena na red.",
                reversalRequestId);
        }

        try
        {
            await publisher.PublishAsync(QueueNames.Email, email, cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Mail o odluci za zahtjev za poništenje {ReversalRequestId} nije objavljen na red.",
                reversalRequestId);
        }
    }

    private static EmailRequested Email(string to, string firstName, string referenceNumber, string amount,
        ReversalRequestStatus status, string? decisionReason)
    {
        var approved = status == ReversalRequestStatus.Approved;
        var decisionLines = approved
            ? $"Vaš zahtjev za poništenje transakcije {referenceNumber} je odobren. Iznos {amount} je vraćen na vašu karticu."
            : $"""
                Vaš zahtjev za poništenje transakcije {referenceNumber} ({amount}) je odbijen.
                Obrazloženje: {decisionReason}
                Transakcija ostaje kakva je bila.
                """;
        var body = $"""
            Pozdrav {firstName},

            {decisionLines}

            Torvin
            """;
        return new EmailRequested(Guid.NewGuid(), to,
            approved ? "Torvin: zahtjev za poništenje odobren" : "Torvin: zahtjev za poništenje odbijen", body);
    }
}
