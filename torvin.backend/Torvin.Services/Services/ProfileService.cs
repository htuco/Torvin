using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Images;
using Torvin.Services.Security;

namespace Torvin.Services.Services;

public sealed record ProfilePhoto(byte[] Data, string ContentType);

public interface IProfileService
{
    Task<ProfileResponse> GetAsync(CancellationToken cancellationToken = default);

    Task<ProfileResponse> UpdateAsync(ProfileUpdateRequest request, CancellationToken cancellationToken = default);

    Task<ProfileResponse> SetPhotoAsync(IFormFile? image, CancellationToken cancellationToken = default);

    Task<ProfileResponse> DeletePhotoAsync(CancellationToken cancellationToken = default);

    Task<ProfilePhoto> GetPhotoAsync(CancellationToken cancellationToken = default);
}

// Profil prijavljenog korisnika (upute §2): ID se uzima samo iz tokena, pa tuđi profil nije dostupan
public sealed class ProfileService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    // Ista granica kao za sliku obavijesti (NEWS_IMAGE_MAX_BYTES)
    IOptions<NewsImageOptions> imageOptions,
    ILogger<ProfileService> logger) : IProfileService
{
    public const string PhotoNotFound = "Nemate profilnu sliku.";

    public async Task<ProfileResponse> GetAsync(CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var user = await context.Users.AsNoTracking()
            .Where(u => u.Id == userId)
            .Select(u => new
            {
                u.FirstName,
                u.LastName,
                u.Username,
                u.Email,
                u.PhoneNumber,
                HasPhoto = u.ProfileImage != null,
                u.ModifiedAt,
            })
            .FirstAsync(cancellationToken);
        return new ProfileResponse(user.FirstName, user.LastName, user.Username, user.Email, user.PhoneNumber,
            user.HasPhoto ? $"/me/photo?v={user.ModifiedAt.Ticks}" : null);
    }

    public async Task<ProfileResponse> UpdateAsync(ProfileUpdateRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var user = await context.Users.FirstAsync(u => u.Id == userId, cancellationToken);
        user.FirstName = request.FirstName.Trim();
        user.LastName = request.LastName.Trim();
        user.PhoneNumber = string.IsNullOrWhiteSpace(request.PhoneNumber) ? null : request.PhoneNumber.Trim();
        await SaveAsync(cancellationToken);
        logger.LogInformation("Korisnik {UserId} je izmijenio profil.", userId);
        return await GetAsync(cancellationToken);
    }

    public async Task<ProfileResponse> SetPhotoAsync(IFormFile? image, CancellationToken cancellationToken = default)
    {
        var (data, contentType) = await ImageUpload.ReadAsync(image, imageOptions.Value.MaxBytes, cancellationToken);
        await SavePhotoAsync(data, contentType, cancellationToken);
        return await GetAsync(cancellationToken);
    }

    public async Task<ProfileResponse> DeletePhotoAsync(CancellationToken cancellationToken = default)
    {
        await SavePhotoAsync(null, null, cancellationToken);
        return await GetAsync(cancellationToken);
    }

    public async Task<ProfilePhoto> GetPhotoAsync(CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var photo = await context.Users.AsNoTracking()
            .Where(u => u.Id == userId && u.ProfileImage != null)
            .Select(u => new ProfilePhoto(u.ProfileImage!, u.ProfileImageContentType!))
            .FirstOrDefaultAsync(cancellationToken);
        return photo ?? throw new NotFoundException(PhotoNotFound);
    }

    // Nova lozinka ili prijava u istom trenutku mijenja red korisnika, pa upis profila padne umjesto da pregazi to stanje
    private async Task SaveAsync(CancellationToken cancellationToken)
    {
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new BusinessException(AuthService.AccountChangedMeanwhile);
        }
    }

    private async Task SavePhotoAsync(byte[]? data, string? contentType, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        var user = await context.Users.FirstAsync(u => u.Id == userId, cancellationToken);
        user.ProfileImage = data;
        user.ProfileImageContentType = contentType;
        await SaveAsync(cancellationToken);
        logger.LogInformation("Korisnik {UserId} je promijenio profilnu sliku.", userId);
    }
}
