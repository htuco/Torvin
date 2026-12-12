using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Services.Database;
using Torvin.Services.Services;

namespace Torvin.Tests;

public class AuditServiceTests
{
    private static async Task<TorvinDbContext> NewContextAsync()
    {
        var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        return context;
    }

    private static void AddBlock(AuditService service) =>
        service.Add(AuditActions.CardBlocked, "Card", 7, null, new { Status = "Active" }, new { Status = "Blocked" },
            "Korisnik je blokirao karticu.");

    // Zapis ulazi u bazu tek sa snimanjem servisa akcije, pa neuspjela akcija ne ostavlja trag
    [Fact]
    public async Task Add_DoesNotSave_UntilCallerSaves()
    {
        await using var context = await NewContextAsync();
        var service = new AuditService(context, new HttpContextAccessor());

        AddBlock(service);

        // AsNoTracking čita bazu, a ne objekte dodane u context
        Assert.Equal(0, await context.AuditLogs.AsNoTracking().CountAsync());

        await context.SaveChangesAsync();
        var saved = await context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal(("Card", 7, "Korisnik je blokirao karticu."), (saved.EntityType, saved.EntityId, saved.Description));
    }

    [Fact]
    public async Task Add_KeepsPropertyNamesAsWritten_AndTakesCorrelationIdOfTheRequest()
    {
        await using var context = await NewContextAsync();
        var httpContext = new DefaultHttpContext();
        httpContext.Items[AuditService.CorrelationIdItem] = "zahtjev-42";
        var service = new AuditService(context, new HttpContextAccessor { HttpContext = httpContext });

        AddBlock(service);
        await context.SaveChangesAsync();

        var saved = await context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal("""{"Status":"Active"}""", saved.OldValues);
        Assert.Equal("""{"Status":"Blocked"}""", saved.NewValues);
        Assert.Equal("zahtjev-42", saved.CorrelationId);
    }

    // Van HTTP zahtjeva (npr. Worker) nema ID-a zahtjeva, a vrijednosti mogu izostati
    [Fact]
    public async Task Add_WithoutRequestOrValues_LeavesThemEmpty()
    {
        await using var context = await NewContextAsync();
        var service = new AuditService(context, new HttpContextAccessor());

        service.Add(AuditActions.UserDeactivated, "User", 3, null, null, null, null);
        await context.SaveChangesAsync();

        var saved = await context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Null(saved.CorrelationId);
        Assert.Null(saved.OldValues);
        Assert.Null(saved.NewValues);
    }
}
