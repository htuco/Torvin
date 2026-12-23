using Torvin.Model.Constants;
using Torvin.Services.Database.Entities;

namespace Torvin.Services.Services;

public static class TransactionVisibility
{
    // Neuspjeli prenos vidi samo pošiljalac: primaocu novac nikad nije stigao
    public static IQueryable<Transaction> VisibleTo(this IQueryable<Transaction> transactions, int userId) =>
        transactions.Where(t => t.SenderUserId == userId
            || (t.ReceiverUserId == userId && t.TransactionStatus.Code != TransactionStatusCodes.Failed));
}
