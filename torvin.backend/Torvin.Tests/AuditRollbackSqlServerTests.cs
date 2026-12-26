using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Dodavanje šifarnika snima dvaput (zapis pa trag), a baza u memoriji nema transakcije, pa se vraćanje provjerava ovdje
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class AuditRollbackSqlServerTests(SqlServerFixture database)
{
    private sealed class Admin(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.Admin;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    // Obori snimanje traga, koje dolazi poslije snimanja samog zapisa
    private sealed class FailOnAudit : SaveChangesInterceptor
    {
        public override ValueTask<InterceptionResult<int>> SavingChangesAsync(DbContextEventData eventData,
            InterceptionResult<int> result, CancellationToken cancellationToken = default) =>
            eventData.Context!.ChangeTracker.Entries<AuditLog>().Any()
                ? throw new InvalidOperationException("Trag nije snimljen.")
                : ValueTask.FromResult(result);
    }

    [Fact]
    public async Task ReferenceInsert_IsRolledBack_WhenAuditFails()
    {
        var name = $"Kategorija {Guid.NewGuid():N}"[..40];
        await using (var setup = database.CreateContext())
        {
            var admin = await TestUsers.AddAsync(setup, $"rbk.{Guid.NewGuid():N}"[..30], AppRoles.Admin);
            await using var context = database.CreateContext(new FailOnAudit());
            var service = new TransactionCategoryService(context, new ReferenceDataCache(new MemoryCache(new MemoryCacheOptions())),
                new Admin(admin.Id), new AuditService(context, new HttpContextAccessor()),
                NullLogger<TransactionCategoryService>.Instance);

            await Assert.ThrowsAsync<InvalidOperationException>(
                () => service.InsertAsync(new TransactionCategoryRequest { Name = name }));
        }

        await using var check = database.CreateContext();
        Assert.False(await check.TransactionCategories.AnyAsync(c => c.Name == name));
    }
}
