using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;

namespace Torvin.Tests;

// Transakcija upisana direktno u bazu, bez pomjeranja balansa, u traženom tipu, statusu i vremenu (za testove
// poništenja). Interceptor ne prepisuje zadan CreatedAt
internal static class TestTransactions
{
    public static async Task<Transaction> AddAsync(TorvinDbContext context, Card fromCard, Card toCard, decimal amount,
        string typeCode = TransactionTypeCodes.Transfer, string statusCode = TransactionStatusCodes.Completed,
        DateTime? createdAt = null)
    {
        var transaction = new Transaction
        {
            ReferenceNumber = $"TRV-{Guid.NewGuid():N}"[..20],
            SenderUserId = fromCard.UserId,
            ReceiverUserId = toCard.UserId,
            SenderCardId = fromCard.Id,
            ReceiverCardId = toCard.Id,
            Amount = amount,
            CurrencyId = fromCard.CurrencyId,
            TransactionTypeId = await context.TransactionTypes.Where(t => t.Code == typeCode).Select(t => t.Id).SingleAsync(),
            TransactionStatusId = await context.TransactionStatuses.Where(s => s.Code == statusCode).Select(s => s.Id)
                .SingleAsync(),
            CreatedAt = createdAt ?? DateTime.UtcNow.AddDays(-1),
        };
        context.Transactions.Add(transaction);
        await context.SaveChangesAsync();
        return transaction;
    }
}
