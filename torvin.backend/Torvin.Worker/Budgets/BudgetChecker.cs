using Microsoft.EntityFrameworkCore;
using Torvin.Model.Enums;
using Torvin.Services.Budgets;
using Torvin.Services.Database;
using Torvin.Services.Notifications;

namespace Torvin.Worker.Budgets;

// Provjera budžeta za jednu transakciju: budžet pošiljaoca za kategoriju, valutu i mjesec transakcije, potrošnja tog
// mjeseca i stanje. Upozorenje ide samo kad stanje pređe razinu za koju je vlasnik već upozoren (Budget.WarnedState),
// pa ista ili ponovljena poruka ne pravi drugo. Nova razina i notifikacija se snimaju zajedno
public sealed class BudgetChecker(TorvinDbContext context, ILogger<BudgetChecker> logger)
{
    // Vraća false samo kad transakcija ne postoji (poruka ide u red neisporučenih)
    public async Task<bool> CheckAsync(int transactionId, Guid messageId, CancellationToken cancellationToken)
    {
        var transaction = await context.Transactions.AsNoTracking()
            .Where(t => t.Id == transactionId)
            .Select(t => new
            {
                t.SenderUserId,
                t.TransactionCategoryId,
                t.CurrencyId,
                t.CreatedAt,
                TypeCode = t.TransactionType.Code,
            })
            .FirstOrDefaultAsync(cancellationToken);
        if (transaction is null)
        {
            logger.LogError("Poruka {MessageId}: transakcija {TransactionId} ne postoji, poruka ide u red neisporučenih.",
                messageId, transactionId);
            return false;
        }

        // Bez kategorije, ili nije trošak (npr. prenos između mojih kartica): nema budžeta za provjeru
        if (transaction.TransactionCategoryId is not { } categoryId || !BudgetMath.SpendingTypes.Contains(transaction.TypeCode))
        {
            return true;
        }

        var (year, month) = BudgetMath.MonthOf(transaction.CreatedAt);
        var budget = await context.Budgets.Include(b => b.TransactionCategory).Include(b => b.Currency)
            .FirstOrDefaultAsync(b => b.UserId == transaction.SenderUserId && b.TransactionCategoryId == categoryId
                && b.CurrencyId == transaction.CurrencyId && b.Year == year && b.Month == month, cancellationToken);
        if (budget is null)
        {
            return true;
        }

        var (from, to) = BudgetMath.MonthRangeUtc(year, month);
        var spent = await BudgetMath.Spending(context, transaction.SenderUserId, from, to)
            .Where(t => t.TransactionCategoryId == categoryId && t.CurrencyId == budget.CurrencyId)
            .SumAsync(t => t.Amount, cancellationToken);
        var state = BudgetMath.StateOf(spent, budget.LimitAmount);
        if (state == BudgetState.Ok || budget.WarnedState >= state)
        {
            return true;
        }

        var spentText = NotificationTemplates.Amount(spent, budget.Currency.Code);
        var limitText = NotificationTemplates.Amount(budget.LimitAmount, budget.Currency.Code);
        var draft = state == BudgetState.Over
            ? NotificationTemplates.BudgetOver(budget.UserId, budget.Id, budget.TransactionCategory.Name, spentText, limitText)
            : NotificationTemplates.BudgetNear(budget.UserId, budget.Id, budget.TransactionCategory.Name,
                BudgetMath.Percent(spent, budget.LimitAmount), spentText, limitText);

        // WarnedState je concurrency token: od dvije istovremene obrade samo jedna podiže razinu. Druga dobija grešku,
        // ponavlja se i tada vidi novu razinu
        budget.WarnedState = state;
        context.Notifications.Add(draft.ToNotification(messageId));
        await context.SaveChangesAsync(cancellationToken);

        logger.LogInformation("Budžet {BudgetId}: stanje {State} za {Year}-{Month}, upozorenje poslano (poruka {MessageId}).",
            budget.Id, state, year, month, messageId);
        return true;
    }
}
