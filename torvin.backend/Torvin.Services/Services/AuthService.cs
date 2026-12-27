using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Messaging;
using Torvin.Services.Security;

namespace Torvin.Services.Services;

public interface IAuthService
{
    Task<LoginResponse> LoginAsync(LoginRequest request, CancellationToken cancellationToken = default);

    Task LogoutAsync(CancellationToken cancellationToken = default);

    Task<MessageResponse> RegisterAsync(RegisterRequest request, CancellationToken cancellationToken = default);

    Task VerifyEmailAsync(VerifyEmailRequest request, CancellationToken cancellationToken = default);

    Task ResendVerificationAsync(ResendVerificationRequest request, CancellationToken cancellationToken = default);

    Task ForgotPasswordAsync(ForgotPasswordRequest request, CancellationToken cancellationToken = default);

    Task ResetPasswordAsync(ResetPasswordRequest request, CancellationToken cancellationToken = default);

    Task<LoginResponse> ChangePasswordAsync(PasswordChangeRequest request, CancellationToken cancellationToken = default);
}

public sealed class AuthService(
    TorvinDbContext context,
    IJwtTokenService tokens,
    ITokenRevocationService revocation,
    ICurrentUserService currentUser,
    IEmailCodeService codes,
    IMessagePublisher publisher,
    IActiveUserCheck activeUsers,
    IAuditService audit,
    ILogger<AuthService> logger) : IAuthService
{
    public const int MaxFailedLogins = 5;
    public static readonly TimeSpan LockoutDuration = TimeSpan.FromMinutes(15);

    // Koliko posljednjih lozinki reset i promjena ne smiju ponoviti
    public const int PasswordHistoryDepth = 3;

    public const string AccountBlocked = "Račun je blokiran. Obratite se podršci.";

    // Ista poruka za nepostojeći račun i pogrešnu lozinku, da odgovor ne otkriva koji računi postoje
    public const string InvalidCredentials = "Pogrešno korisničko ime ili lozinka.";

    // Ista poruka za nepostojeći email, pogrešan, istekao i iskorišten kod
    public const string InvalidCode = "Kod nije ispravan ili je istekao. Zatražite novi kod.";

    public const string EmailNotConfirmed = "Email nije potvrđen. Kod za potvrdu je poslan na vaš email.";
    public const string UsernameTaken = "Korisničko ime je zauzeto.";
    public const string EmailTaken = "Email je već registrovan.";
    public const string PasswordContainsIdentity = "Lozinka ne smije sadržati korisničko ime ni email.";
    public const string PasswordRecentlyUsed = "Nova lozinka ne smije biti jedna od zadnje tri.";
    public const string CurrentPasswordWrong = "Trenutna lozinka nije ispravna.";
    public const string AccountChangedMeanwhile = "Račun je u međuvremenu promijenjen. Pokušajte ponovo.";
    public const string PasswordChangedMeanwhile = "Lozinka je u međuvremenu promijenjena. Prijavite se ponovo.";
    public const string TooManyPasswordAttempts = "Previše pogrešnih pokušaja. Pokušajte ponovo kasnije.";
    public const string Registered = "Registracija je uspjela. Poslali smo kod za potvrdu na vaš email.";

    // Lozinka se provjerava i za nepostojeći račun, da trajanje odgovora ne otkrije koji računi postoje
    private static readonly Lazy<string> DummyPasswordHash = new(() => PasswordHasher.Hash(Guid.NewGuid().ToString()));

    // Svaki konflikt znači da je drugi zahtjev uspio upisati, pa petlja uvijek napreduje
    private const int MaxConcurrencyRetries = 20;

    public async Task<LoginResponse> LoginAsync(LoginRequest request, CancellationToken cancellationToken = default)
    {
        // Korisnička imena i emailovi se čuvaju malim slovima
        var login = request.Login.Trim().ToLowerInvariant();
        var user = await context.Users
            .Include(u => u.Role)
            .FirstOrDefaultAsync(u => u.Username == login || u.Email == login, cancellationToken);

        if (user is null)
        {
            PasswordHasher.Verify(request.Password, DummyPasswordHash.Value);
            throw new BusinessException(InvalidCredentials);
        }

        var passwordHash = await context.UserPasswords
            .AsNoTracking()
            .Where(p => p.UserId == user.Id)
            .OrderByDescending(p => p.CreatedAt)
            .ThenByDescending(p => p.Id)
            .Select(p => p.PasswordHash)
            .FirstOrDefaultAsync(cancellationToken);
        var passwordIsValid = passwordHash is not null && PasswordHasher.Verify(request.Password, passwordHash);

        // Zaključan račun s pogrešnom lozinkom daje istu poruku kao nepostojeći, pa se zaključavanje
        // ne može iskoristiti za provjeru da li račun postoji
        var now = DateTime.UtcNow;
        if (user.LockoutEndAt > now)
        {
            if (!passwordIsValid)
            {
                throw new BusinessException(InvalidCredentials);
            }

            var minutes = (int)Math.Ceiling((user.LockoutEndAt.Value - now).TotalMinutes);
            throw new ForbiddenException(
                $"Račun je privremeno zaključan zbog previše pogrešnih pokušaja. Pokušajte ponovo za {minutes} min.");
        }

        if (!passwordIsValid)
        {
            await RegisterFailedLoginAsync(user, now, cancellationToken);
            throw new BusinessException(InvalidCredentials);
        }

        // Ispravna lozinka briše pogrešne pokušaje. Uspješna prijava to snima zajedno s vremenom prijave, a odbijena
        // (blokiran, nepotvrđen, pogrešna aplikacija) samo brisanje
        var hadFailures = user.FailedLoginCount != 0 || user.LockoutEndAt is not null;
        try
        {
            // Ove provjere idu tek poslije lozinke, da se stanje računa ne otkriva bez ispravne lozinke
            if (!user.IsActive)
            {
                throw new ForbiddenException(AccountBlocked);
            }

            if (!user.EmailConfirmed)
            {
                await SendNewRegistrationCodeAsync(user, cancellationToken);
                throw new ForbiddenException(EmailNotConfirmed);
            }

            EnsureAppMatchesRole(request.App!.Value, user.Role.Name);
        }
        catch (ForbiddenException) when (hadFailures)
        {
            await UpdateLoginStateAsync(user, ResetFailures, cancellationToken);
            throw;
        }

        await UpdateLoginStateAsync(user, u =>
        {
            ResetFailures(u);
            u.LastLoginAt = now;
        }, cancellationToken, InvalidCredentials);

        var token = tokens.Issue(user.Id, user.Role.Name, user.TokenVersion, user.MustChangePassword);
        logger.LogInformation("Korisnik {UserId} se prijavio u aplikaciju {App}.", user.Id, request.App);
        return new LoginResponse(token.Token, token.ExpiresAt, user.Role.Name, user.FirstName, user.LastName,
            user.MustChangePassword);
    }

    public Task LogoutAsync(CancellationToken cancellationToken = default) =>
        revocation.RevokeAsync(currentUser.TokenId, currentUser.UserId, currentUser.TokenExpiresAt, cancellationToken);

    public async Task<MessageResponse> RegisterAsync(RegisterRequest request, CancellationToken cancellationToken = default)
    {
        // Korisnička imena i emailovi se čuvaju malim slovima, kao što ih prijava i traži
        var username = Normalize(request.Username);
        var email = Normalize(request.Email);
        await context.EnsureUsernameAndEmailFreeAsync(username, email, cancellationToken);
        EnsurePasswordHasNoIdentity(request.Password, username, email, "password");

        // Rola se nikad ne čita iz requesta: svaka registracija je običan korisnik (upute §5)
        var user = new User
        {
            FirstName = request.FirstName.Trim(),
            LastName = request.LastName.Trim(),
            Username = username,
            Email = email,
            PhoneNumber = string.IsNullOrWhiteSpace(request.PhoneNumber) ? null : request.PhoneNumber.Trim(),
            Role = await context.Roles.SingleAsync(r => r.Name == AppRoles.User, cancellationToken),
            EmailConfirmed = false,
        };
        context.Users.Add(user);
        context.UserPasswords.Add(new UserPassword { User = user, PasswordHash = PasswordHasher.Hash(request.Password) });
        var code = await codes.CreateAsync(user, EmailTokenPurpose.Registration, cancellationToken);

        // Račun i audit s njegovim ID-em su dva snimanja jedne akcije
        await using (var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            try
            {
                await context.SaveChangesAsync(cancellationToken);
            }
            catch (DbUpdateException)
            {
                // Dvije istovremene registracije istog imena ili emaila: druga naiđe na unique indeks
                context.ChangeTracker.Clear();
                await context.EnsureUsernameAndEmailFreeAsync(username, email, cancellationToken);
                throw;
            }

            audit.Add(AuditActions.UserRegistered, nameof(User), user.Id, user.Id, null, null, null);
            await context.SaveChangesAsync(cancellationToken);
            await dbTransaction.CommitAsync(cancellationToken);
        }

        // Mail se traži tek kad je korisnik snimljen, da Worker ne šalje kod za račun koji ne postoji
        await PublishRegistrationCodeAsync(user, code, cancellationToken);
        logger.LogInformation("Registrovan je korisnik {UserId}.", user.Id);
        return new MessageResponse(Registered);
    }

    // Korisnik i kod su već snimljeni, pa greška reda ne smije javiti da zahtjev nije uspio. Novi kod korisnik može
    // tražiti poslije pauze, a greška ostaje u logu
    private async Task PublishRegistrationCodeAsync(User user, string code, CancellationToken cancellationToken)
    {
        try
        {
            await publisher.PublishAsync(QueueNames.Email, AuthEmails.Registration(user, code), cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Kod za potvrdu emaila korisnika {UserId} nije objavljen na red.", user.Id);
        }
    }

    public async Task VerifyEmailAsync(VerifyEmailRequest request, CancellationToken cancellationToken = default)
    {
        var token = await codes.FindValidAsync(request.Email, request.Code, EmailTokenPurpose.Registration, cancellationToken)
            ?? throw new BusinessException(InvalidCode);

        token.User.EmailConfirmed = true;
        await UseCodeAsync(token, cancellationToken);

        logger.LogInformation("Korisnik {UserId} je potvrdio email.", token.UserId);
    }

    public async Task ResendVerificationAsync(ResendVerificationRequest request,
        CancellationToken cancellationToken = default)
    {
        // Kao kod zaboravljene lozinke: odgovor je isti za svaki email, pa se ovdje ništa ne baca
        var email = Normalize(request.Email);
        var user = await context.Users.FirstOrDefaultAsync(u => u.Email == email, cancellationToken);
        if (user is null || !user.IsActive || user.EmailConfirmed)
        {
            return;
        }

        await SendNewRegistrationCodeAsync(user, cancellationToken);
    }

    // Prije isteka pauze se ne šalje ništa, pa važi kod iz posljednjeg maila
    private async Task SendNewRegistrationCodeAsync(User user, CancellationToken cancellationToken)
    {
        if (!await codes.CanSendAsync(user.Id, EmailTokenPurpose.Registration, cancellationToken))
        {
            logger.LogInformation("Korisnik {UserId} je tražio novi kod za potvrdu prije isteka pauze.", user.Id);
            return;
        }

        var code = await codes.CreateAsync(user, EmailTokenPurpose.Registration, cancellationToken);
        await context.SaveChangesAsync(cancellationToken);
        await PublishRegistrationCodeAsync(user, code, cancellationToken);
        logger.LogInformation("Nepotvrđen korisnik {UserId} je dobio novi kod za potvrdu.", user.Id);
    }

    public async Task ForgotPasswordAsync(ForgotPasswordRequest request, CancellationToken cancellationToken = default)
    {
        // Odgovor je isti za postojeći i nepostojeći email, pa se ovdje ništa ne baca
        var email = Normalize(request.Email);
        var user = await context.Users.FirstOrDefaultAsync(u => u.Email == email, cancellationToken);
        if (user is null || !user.IsActive)
        {
            return;
        }

        if (!await codes.CanSendAsync(user.Id, EmailTokenPurpose.PasswordReset, cancellationToken))
        {
            logger.LogInformation("Korisnik {UserId} je tražio novi kod za reset prije isteka pauze.", user.Id);
            return;
        }

        var code = await codes.CreateAsync(user, EmailTokenPurpose.PasswordReset, cancellationToken);
        await context.SaveChangesAsync(cancellationToken);
        try
        {
            await publisher.PublishAsync(QueueNames.Email, AuthEmails.PasswordReset(user, code), cancellationToken);
        }
        // Greška bi dala 500 samo za postojeći račun i tako otkrila koji email postoji. Korisnik poslije pauze
        // može tražiti novi kod, a greška ostaje u logu
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Kod za reset korisnika {UserId} nije objavljen na red.", user.Id);
            return;
        }

        logger.LogInformation("Korisnik {UserId} je dobio kod za reset lozinke.", user.Id);
    }

    public async Task ResetPasswordAsync(ResetPasswordRequest request, CancellationToken cancellationToken = default)
    {
        var token = await codes.FindValidAsync(request.Email, request.Code, EmailTokenPurpose.PasswordReset, cancellationToken)
            ?? throw new BusinessException(InvalidCode);
        var user = token.User;

        // Provjere lozinke idu tek uz ispravan kod, da odgovor ne otkrije korisničko ime vlasnika emaila.
        // Odbijena lozinka ne troši kod, pa korisnik može odmah pokušati s drugom
        EnsurePasswordHasNoIdentity(request.NewPassword, user.Username, user.Email, "newPassword");
        await EnsureNotRecentlyUsedAsync(user.Id, request.NewPassword, cancellationToken);

        context.UserPasswords.Add(new UserPassword { UserId = user.Id, PasswordHash = PasswordHasher.Hash(request.NewPassword) });
        user.FailedLoginCount = 0;
        user.LockoutEndAt = null;
        // Kod je stigao na ovaj email, pa je i vlasništvo emaila dokazano
        user.EmailConfirmed = true;
        user.MustChangePassword = false;
        user.TokenVersion++;
        audit.Add(AuditActions.PasswordReset, nameof(User), user.Id, user.Id, null, null, "Nova lozinka preko koda s emaila.");

        await UseCodeAsync(token, cancellationToken);

        activeUsers.Forget(user.Id);

        logger.LogInformation("Korisnik {UserId} je promijenio lozinku preko koda za reset.", user.Id);
    }

    // Potroši kod zajedno s izmjenama računa koje je pozivalac već postavio
    private async Task UseCodeAsync(EmailToken token, CancellationToken cancellationToken)
    {
        bool used;
        try
        {
            used = await codes.UseAsync(token, cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            // Lozinka ili stanje prijave su promijenjeni između čitanja i upisa. Kod nije potrošen
            throw new BusinessException(AccountChangedMeanwhile);
        }

        if (!used)
        {
            throw new BusinessException(InvalidCode);
        }
    }

    // Stara lozinka se uvijek provjerava, a pogrešna se broji kao pogrešna prijava, da ukraden token ne može
    // pogađati lozinku bez ograničenja
    public async Task<LoginResponse> ChangePasswordAsync(PasswordChangeRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var user = await context.Users.Include(u => u.Role).FirstAsync(u => u.Id == userId, cancellationToken);
        var now = DateTime.UtcNow;
        if (user.LockoutEndAt > now)
        {
            throw new BusinessException(TooManyPasswordAttempts);
        }

        var currentHash = await context.UserPasswords.AsNoTracking()
            .Where(p => p.UserId == userId)
            .OrderByDescending(p => p.CreatedAt)
            .ThenByDescending(p => p.Id)
            .Select(p => p.PasswordHash)
            .FirstOrDefaultAsync(cancellationToken);
        if (currentHash is null || !PasswordHasher.Verify(request.CurrentPassword, currentHash))
        {
            await RegisterFailedLoginAsync(user, now, cancellationToken);
            throw ValidationException.ForField("currentPassword", CurrentPasswordWrong);
        }

        EnsurePasswordHasNoIdentity(request.NewPassword, user.Username, user.Email, "newPassword");
        await EnsureNotRecentlyUsedAsync(userId, request.NewPassword, cancellationToken);

        context.UserPasswords.Add(new UserPassword { UserId = userId, PasswordHash = PasswordHasher.Hash(request.NewPassword) });
        audit.Add(AuditActions.PasswordChanged, nameof(User), userId, userId, null, null, null);
        await UpdateLoginStateAsync(user, u =>
        {
            ResetFailures(u);
            u.MustChangePassword = false;
            u.TokenVersion++;
        }, cancellationToken, PasswordChangedMeanwhile);
        activeUsers.Forget(userId);

        var token = tokens.Issue(user.Id, user.Role.Name, user.TokenVersion, user.MustChangePassword);
        logger.LogInformation("Korisnik {UserId} je promijenio lozinku.", userId);
        return new LoginResponse(token.Token, token.ExpiresAt, user.Role.Name, user.FirstName, user.LastName,
            user.MustChangePassword);
    }

    private async Task EnsureNotRecentlyUsedAsync(int userId, string password, CancellationToken cancellationToken)
    {
        var recentHashes = await context.UserPasswords.AsNoTracking()
            .Where(p => p.UserId == userId)
            .OrderByDescending(p => p.CreatedAt)
            .ThenByDescending(p => p.Id)
            .Take(PasswordHistoryDepth)
            .Select(p => p.PasswordHash)
            .ToListAsync(cancellationToken);
        if (recentHashes.Any(hash => PasswordHasher.Verify(password, hash)))
        {
            throw ValidationException.ForField("newPassword", PasswordRecentlyUsed);
        }
    }

    private static string Normalize(string value) => value.Trim().ToLowerInvariant();

    // Lozinka koja sadrži korisničko ime ili dio emaila prije @ se lako pogađa
    private static void EnsurePasswordHasNoIdentity(string password, string username, string email, string field)
    {
        var lowered = password.ToLowerInvariant();
        var localPart = email.Split('@')[0];
        if (lowered.Contains(username) || (localPart.Length >= 3 && lowered.Contains(localPart)))
        {
            throw ValidationException.ForField(field, PasswordContainsIdentity);
        }
    }

    private async Task RegisterFailedLoginAsync(User user, DateTime now, CancellationToken cancellationToken)
    {
        await UpdateLoginStateAsync(user, u =>
        {
            u.FailedLoginCount++;
            if (u.FailedLoginCount >= MaxFailedLogins)
            {
                u.FailedLoginCount = 0;
                u.LockoutEndAt = now + LockoutDuration;
            }
        }, cancellationToken);

        if (user.LockoutEndAt > now)
        {
            logger.LogWarning("Račun {UserId} je zaključan poslije {Attempts} pogrešnih lozinki.", user.Id, MaxFailedLogins);
        }
    }

    // Brojač je concurrency token: kad dva zahtjeva istovremeno mijenjaju stanje prijave, drugi upis padne,
    // stanje se pročita ponovo i izmjena primijeni na svježe vrijednosti, pa se nijedan pokušaj ne izgubi.
    // Upis koji se oslanja na provjerenu lozinku zadaje passwordChanged: kad je lozinka u međuvremenu promijenjena, ne
    // ponavlja se nego odbija s tom porukom
    private async Task UpdateLoginStateAsync(User user, Action<User> apply, CancellationToken cancellationToken,
        string? passwordChanged = null)
    {
        var version = user.TokenVersion;
        for (var attempt = 1; ; attempt++)
        {
            apply(user);
            try
            {
                await context.SaveChangesAsync(cancellationToken);
                return;
            }
            catch (DbUpdateConcurrencyException) when (attempt < MaxConcurrencyRetries)
            {
                await context.Entry(user).ReloadAsync(cancellationToken);
                if (passwordChanged is not null && user.TokenVersion != version)
                {
                    throw new BusinessException(passwordChanged);
                }
            }
        }
    }

    private static void ResetFailures(User user)
    {
        user.FailedLoginCount = 0;
        user.LockoutEndAt = null;
    }

    // Desktop je samo za administratore, a mobilna samo za korisnike (prijava teme §4)
    private static void EnsureAppMatchesRole(ClientApp app, string role)
    {
        if (app == ClientApp.Desktop && !AppRoles.IsAdministrator(role))
        {
            throw new ForbiddenException("Desktop aplikacija je namijenjena samo administratorima.");
        }

        if (app == ClientApp.Mobile && AppRoles.IsAdministrator(role))
        {
            throw new ForbiddenException("Mobilna aplikacija je namijenjena korisnicima. Administratori koriste desktop aplikaciju.");
        }
    }
}
