using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Deaktivacija i nova lozinka idu kroz ExecuteUpdate, a zaštita odluka čita audit trag, pa se provjeravaju na SQL Serveru
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class SystemAdministratorSqlServerTests(SqlServerFixture database)
{
    private const string Reason = "Više ne radi u timu.";

    private sealed class FixedCurrentUser(User user, string role) : ICurrentUserService
    {
        public int UserId => user.Id;
        public string Role => role;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static string Name(string prefix) => $"{prefix}.{Guid.NewGuid():N}"[..30];

    private static AuditService Audit(TorvinDbContext context) => new(context, new HttpContextAccessor());

    private static ActiveUserCheck Active(TorvinDbContext context) => new(context, new MemoryCache(new MemoryCacheOptions()));

    private static AdministratorService Administrators(TorvinDbContext context, User actor, IActiveUserCheck? active = null) =>
        new(context, new FixedCurrentUser(actor, AppRoles.SystemAdmin), active ?? Active(context), new FakeMessagePublisher(),
            Audit(context), NullLogger<AdministratorService>.Instance);

    private static AuthService Auth(TorvinDbContext context, User user, FakeMessagePublisher? publisher = null) => new(context,
        new JwtTokenService(Options.Create(AuthServiceTests.Jwt)),
        new TokenRevocationService(context, new MemoryCache(new MemoryCacheOptions())),
        new FixedCurrentUser(user, AppRoles.Admin), new EmailCodeService(context), publisher ?? new FakeMessagePublisher(),
        Active(context), Audit(context), NullLogger<AuthService>.Instance);

    private sealed class BeforeSave(Func<Task> action) : SaveChangesInterceptor
    {
        public override async ValueTask<InterceptionResult<int>> SavingChangesAsync(DbContextEventData eventData,
            InterceptionResult<int> result, CancellationToken cancellationToken = default)
        {
            await action();
            return result;
        }
    }

    private static CardService Cards(TorvinDbContext context, User actor, string role) =>
        new(context, new FixedCurrentUser(actor, role), new EmailCodeService(context), new FakeMessagePublisher(),
            Audit(context), NullLogger<CardService>.Instance);

    private static UserService Users(TorvinDbContext context, User actor, string role)
    {
        var current = new FixedCurrentUser(actor, role);
        var publisher = new FakeMessagePublisher();
        return new UserService(context, current, Cards(context, actor, role),
            new TransactionService(context, current, publisher, Audit(context), NullLogger<TransactionService>.Instance),
            Active(context), publisher, Audit(context), NullLogger<UserService>.Instance);
    }

    private static async Task<(User System, User Admin, User User)> AddPeopleAsync(TorvinDbContext context) => (
        await TestUsers.AddAsync(context, Name("sys"), AppRoles.SystemAdmin),
        await TestUsers.AddAsync(context, Name("adm"), AppRoles.Admin),
        await TestUsers.AddAsync(context, Name("usr"), AppRoles.User));

    [Fact]
    public async Task ResetPassword_ReplacesPassword_InvalidatesTokens_AndUnlocks()
    {
        await using var context = database.CreateContext();
        var (system, admin, _) = await AddPeopleAsync(context);
        admin.LockoutEndAt = DateTime.UtcNow.AddMinutes(10);
        await context.SaveChangesAsync();
        var active = Active(context);
        Assert.True(await active.IsActiveAsync(admin.Id, admin.TokenVersion));

        var result = await Administrators(context, system, active).ResetPasswordAsync(admin.Id);

        Assert.False(await active.IsActiveAsync(admin.Id, admin.TokenVersion));
        await using var check = database.CreateContext();
        var saved = await check.Users.SingleAsync(u => u.Id == admin.Id);
        Assert.True(saved.MustChangePassword);
        Assert.Null(saved.LockoutEndAt);
        Assert.Equal(admin.TokenVersion + 1, saved.TokenVersion);
        var hash = await check.UserPasswords.Where(p => p.UserId == admin.Id).OrderByDescending(p => p.Id)
            .Select(p => p.PasswordHash).FirstAsync();
        Assert.True(PasswordHasher.Verify(result.TemporaryPassword, hash));
        var audit = await check.AuditLogs.SingleAsync(a => a.Action == AuditActions.AdministratorPasswordReset
            && a.EntityId == admin.Id);
        Assert.Equal(system.Id, audit.ActorUserId);
        Assert.DoesNotContain(result.TemporaryPassword, audit.Description);
    }

    // Promjena vlastite lozinke je već provjerila staru, a prije njenog upisa administrator sistema postavi novu. Stara
    // sesija tada ne smije dobiti važeći token. Brojač pogrešnih prijava mijenja put kojim se konflikt otkrije
    [Theory]
    [InlineData(0)]
    [InlineData(2)]
    public async Task PasswordChangeStartedBeforeReset_IsRejected_AndResetWins(int failedLogins)
    {
        User system, admin;
        await using (var setup = database.CreateContext())
        {
            (system, admin, _) = await AddPeopleAsync(setup);
            admin.FailedLoginCount = failedLogins;
            await setup.SaveChangesAsync();
        }

        AdministratorPasswordResponse? reset = null;
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            reset = await Administrators(other, system).ResetPasswordAsync(admin.Id);
        });
        await using (var context = database.CreateContext(competing))
        {
            var exception = await Assert.ThrowsAsync<BusinessException>(() => Auth(context, admin).ChangePasswordAsync(
                new PasswordChangeRequest
                {
                    CurrentPassword = TestUsers.Password, NewPassword = "Druga.Lozinka1", ConfirmPassword = "Druga.Lozinka1",
                }));
            Assert.Equal(AuthService.PasswordChangedMeanwhile, exception.Message);
        }

        await using var check = database.CreateContext();
        Assert.True(await check.Users.Where(u => u.Id == admin.Id).Select(u => u.MustChangePassword).SingleAsync());
        var login = await Auth(check, admin).LoginAsync(new LoginRequest
        {
            Login = admin.Username, Password = reset!.TemporaryPassword, App = ClientApp.Desktop,
        });
        Assert.True(login.MustChangePassword);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(2)]
    public async Task LoginWithOldPasswordStartedBeforeReset_IsRejected(int failedLogins)
    {
        User system, admin;
        await using (var setup = database.CreateContext())
        {
            (system, admin, _) = await AddPeopleAsync(setup);
            admin.FailedLoginCount = failedLogins;
            await setup.SaveChangesAsync();
        }

        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Administrators(other, system).ResetPasswordAsync(admin.Id);
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() => Auth(context, admin).LoginAsync(new LoginRequest
        {
            Login = admin.Username, Password = TestUsers.Password, App = ClientApp.Desktop,
        }));

        Assert.Equal(AuthService.InvalidCredentials, exception.Message);
    }

    [Fact]
    public async Task ResetByCode_ClearsTemporaryPassword_AndConflictIsBusinessError()
    {
        await using var setup = database.CreateContext();
        var (system, admin, _) = await AddPeopleAsync(setup);
        var publisher = new FakeMessagePublisher();
        await Administrators(setup, system).ResetPasswordAsync(admin.Id);
        await Auth(setup, admin, publisher).ForgotPasswordAsync(new ForgotPasswordRequest { Email = admin.Email });
        var request = new ResetPasswordRequest
        {
            Email = admin.Email, Code = AuthFlowTestHelpers.LastCode(publisher),
            NewPassword = "Treca.Lozinka1", ConfirmPassword = "Treca.Lozinka1",
        };

        // Prvo snimanje je samo brojač pokušaja koda, a drugo mijenja korisnika, pa se reset ubacuje pred njega
        var saves = 0;
        var competing = new BeforeSave(async () =>
        {
            if (++saves == 2)
            {
                await using var other = database.CreateContext();
                await Administrators(other, system).ResetPasswordAsync(admin.Id);
            }
        });
        await using (var context = database.CreateContext(competing))
        {
            Assert.Equal(AuthService.AccountChangedMeanwhile, (await Assert.ThrowsAsync<BusinessException>(
                () => Auth(context, admin).ResetPasswordAsync(request))).Message);
        }

        await using var retry = database.CreateContext();
        await Auth(retry, admin).ResetPasswordAsync(request);
        await using var check = database.CreateContext();
        Assert.False(await check.Users.Where(u => u.Id == admin.Id).Select(u => u.MustChangePassword).SingleAsync());
    }

    [Fact]
    public async Task DeactivateAndActivate_AuditOnce_AndSecondAttemptIsRejected()
    {
        await using var context = database.CreateContext();
        var (system, admin, _) = await AddPeopleAsync(context);
        var service = Administrators(context, system);

        Assert.False((await service.DeactivateAsync(admin.Id, new UserBlockRequest { Reason = Reason })).IsActive);
        var again = await Assert.ThrowsAsync<BusinessException>(
            () => service.DeactivateAsync(admin.Id, new UserBlockRequest { Reason = Reason }));
        Assert.Equal(AdministratorService.AlreadyInactive, again.Message);

        Assert.True((await service.ActivateAsync(admin.Id)).IsActive);
        Assert.Equal(AdministratorService.AlreadyActive,
            (await Assert.ThrowsAsync<BusinessException>(() => service.ActivateAsync(admin.Id))).Message);

        await using var check = database.CreateContext();
        var actions = await check.AuditLogs.Where(a => a.EntityType == nameof(User) && a.EntityId == admin.Id)
            .OrderBy(a => a.Id).Select(a => a.Action).ToListAsync();
        Assert.Equal([AuditActions.UserDeactivated, AuditActions.UserActivated], actions);
    }

    [Fact]
    public async Task SystemAdministratorAccount_IsProtected_AndUserIsNotAnAdministrator()
    {
        await using var context = database.CreateContext();
        var (system, _, user) = await AddPeopleAsync(context);
        var service = Administrators(context, system);

        foreach (var action in new Func<int, Task>[]
        {
            id => service.ResetPasswordAsync(id),
            id => service.DeactivateAsync(id, new UserBlockRequest { Reason = Reason }),
            id => service.ActivateAsync(id),
        })
        {
            Assert.Equal(AdministratorService.SystemAdminIsProtected,
                (await Assert.ThrowsAsync<BusinessException>(() => action(system.Id))).Message);
            await Assert.ThrowsAsync<NotFoundException>(() => action(user.Id));
        }
    }

    [Fact]
    public async Task CardBlockedBySystemAdministrator_IsChangedOnlyByHim()
    {
        await using var context = database.CreateContext();
        var (system, admin, user) = await AddPeopleAsync(context);
        var card = await TestCards.AddAsync(context, user, 0m, last4: "7070");
        var statuses = await context.CardStatuses.ToDictionaryAsync(s => s.Code, s => s.Id);
        CardStatusChangeRequest To(string code) => new() { CardStatusId = statuses[code], Reason = "Provjera računa." };

        var blocked = await Cards(context, system, AppRoles.SystemAdmin).ChangeStatusAsync(card.Id, To(CardStatusCodes.Blocked));
        Assert.True(blocked.IsBlockedByAdmin);
        Assert.True(blocked.IsBlockedBySystemAdmin);

        foreach (var code in new[] { CardStatusCodes.Active, CardStatusCodes.Lost, CardStatusCodes.Blocked })
        {
            var exception = await Assert.ThrowsAsync<ForbiddenException>(
                () => Cards(context, admin, AppRoles.Admin).ChangeStatusAsync(card.Id, To(code)));
            Assert.Equal(CardService.BlockedBySystemAdmin, exception.Message);
        }

        // Vlasnika zaustavlja ista zaštita kao i kod običnog administratora
        await Assert.ThrowsAsync<BusinessException>(() => Cards(context, user, AppRoles.User).UnblockAsync(card.Id));

        await Cards(context, system, AppRoles.SystemAdmin).ChangeStatusAsync(card.Id, To(CardStatusCodes.Active));
        // Obrnuto smije: blokadu administratora skida administrator sistema
        var byAdmin = await Cards(context, admin, AppRoles.Admin).ChangeStatusAsync(card.Id, To(CardStatusCodes.Blocked));
        Assert.False(byAdmin.IsBlockedBySystemAdmin);
        var active = await Cards(context, system, AppRoles.SystemAdmin).ChangeStatusAsync(card.Id, To(CardStatusCodes.Active));
        Assert.Equal(CardStatusCodes.Active, active.CardStatusCode);
    }

    [Fact]
    public async Task UserBlockedBySystemAdministrator_IsActivatedOnlyByHim()
    {
        await using var context = database.CreateContext();
        var (system, admin, user) = await AddPeopleAsync(context);
        var request = new UserBlockRequest { Reason = "Sumnja na zloupotrebu." };

        var card = await TestCards.AddAsync(context, user, 0m, last4: "7171");
        var activeId = await context.CardStatuses.Where(s => s.Code == CardStatusCodes.Active).Select(s => s.Id).SingleAsync();

        var detail = await Users(context, system, AppRoles.SystemAdmin).BlockAsync(user.Id, request);
        Assert.True(detail.IsBlockedBySystemAdmin);
        // Kartica blokirana uz račun ima istu zaštitu kao i račun
        await Assert.ThrowsAsync<ForbiddenException>(() => Cards(context, admin, AppRoles.Admin).ChangeStatusAsync(card.Id,
            new CardStatusChangeRequest { CardStatusId = activeId, Reason = "Provjera računa." }));
        var exception = await Assert.ThrowsAsync<ForbiddenException>(
            () => Users(context, admin, AppRoles.Admin).ActivateAsync(user.Id));
        Assert.Equal(UserService.BlockedBySystemAdmin, exception.Message);
        await Users(context, system, AppRoles.SystemAdmin).ActivateAsync(user.Id);

        detail = await Users(context, admin, AppRoles.Admin).BlockAsync(user.Id, request);
        Assert.False(detail.IsBlockedBySystemAdmin);
        await Users(context, system, AppRoles.SystemAdmin).ActivateAsync(user.Id);
        await using var check = database.CreateContext();
        Assert.True(await check.Users.Where(u => u.Id == user.Id).Select(u => u.IsActive).SingleAsync());
    }

    [Fact]
    public async Task TwoAdministratorsWithSameUsernameAtOnce_SecondGetsFieldError()
    {
        await using var setup = database.CreateContext();
        var (system, _, _) = await AddPeopleAsync(setup);
        var username = Name("dup");
        AdministratorInsertRequest Request(string email) => new()
        {
            FirstName = "Ana", LastName = "Anić", Username = username, Email = $"{email}@torvin.local",
        };

        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Administrators(other, system).CreateAsync(Request(Name("a")));
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<ValidationException>(
            () => Administrators(context, system).CreateAsync(Request(Name("b"))));

        Assert.Equal(AuthService.UsernameTaken, Assert.Single(exception.Errors["username"]));
    }
}
