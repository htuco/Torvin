namespace Torvin.Model.Responses;

// Isti oblik za korisnika i admina. Slika nikad nije u odgovoru: ImageUrl vodi na /news/{id}/image, a parametar v se
// mijenja sa svakom izmjenom objave, pa klijent ne prikazuje staru sliku iz keša. IsPublished je false dok je objava zakazana
public sealed record NewsResponse(
    int Id,
    string Title,
    string Content,
    string ImageUrl,
    DateTime PublishedAt,
    bool IsPublished,
    string AuthorName,
    string? AuthorPhotoKey,
    bool IsAuthorSystemAdmin) : IHasId;
