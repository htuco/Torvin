using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using Torvin.Model.Responses;
using Torvin.Services.Images;

namespace Torvin.Tests;

// Obavijesti kroz cijeli API: multipart upload s provjerom magic bytes, admin rute samo za admina, a lista bez slike
[Collection(ApiCollection.Name)]
public class NewsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    public Task InitializeAsync() => factory.SeedUsersAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private static async Task<string> TokenAsync(HttpClient client, string username, string app)
    {
        var response = await client.PostAsJsonAsync("/auth/login", new { login = username, password = TestUsers.Password, app });
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<LoginResponse>())!.Token;
    }

    private static HttpRequestMessage Request(HttpMethod method, string path, string? token, HttpContent? content = null)
    {
        var request = new HttpRequestMessage(method, path) { Content = content };
        if (token is not null)
        {
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        }

        return request;
    }

    private static MultipartFormDataContent Form(string title, byte[] image, string contentType, string fileName)
    {
        var file = new ByteArrayContent(image);
        file.Headers.ContentType = new MediaTypeHeaderValue(contentType);
        return new MultipartFormDataContent
        {
            { new StringContent(title), "title" },
            { new StringContent("Tekst obavijesti"), "content" },
            { file, "image", fileName },
        };
    }

    [Fact]
    public async Task FakeImage_TextNamedPng_Is400WithImageError()
    {
        using var client = factory.CreateClient();
        var token = await TokenAsync(client, ApiFactory.AdminUsername, "Desktop");

        var response = await client.SendAsync(Request(HttpMethod.Post, "/admin/news", token,
            Form("Lažna slika", TestImages.Text(), "image/png", "lazna.png")));

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var error = await response.Content.ReadFromJsonAsync<ErrorResponse>();
        Assert.Equal(ImageUpload.ImageInvalid, Assert.Single(error!.Errors![ImageUpload.Field]));
    }

    // Desktop šalje lokalni termin kao UTC sa Z, pa ga server ne smije pomjeriti za zonu računara
    [Fact]
    public async Task ScheduledNews_PublishedAtWithZ_KeepsTheSameInstant()
    {
        using var client = factory.CreateClient();
        var token = await TokenAsync(client, ApiFactory.AdminUsername, "Desktop");
        var publishedAt = DateTime.UtcNow.Date.AddDays(3).AddHours(8);
        var form = Form("Zakazana", TestImages.Png(), "image/png", "slika.png");
        form.Add(new StringContent(publishedAt.ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'")), "publishedAt");

        var response = await client.SendAsync(Request(HttpMethod.Post, "/admin/news", token, form));

        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var news = (await response.Content.ReadFromJsonAsync<NewsResponse>())!;
        Assert.Equal(publishedAt, news.PublishedAt.ToUniversalTime());
        Assert.False(news.IsPublished);
    }

    [Fact]
    public async Task AdminRoutes_AreOnlyForAdmin()
    {
        using var client = factory.CreateClient();
        var token = await TokenAsync(client, ApiFactory.UserUsername, "Mobile");

        Assert.Equal(HttpStatusCode.Forbidden, (await client.SendAsync(Request(HttpMethod.Get, "/admin/news", token))).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.SendAsync(Request(HttpMethod.Get, "/news", null))).StatusCode);
    }

    [Fact]
    public async Task CreatedNews_ListHasImageUrlWithoutImage_AndImageIsServedWithItsType()
    {
        using var client = factory.CreateClient();
        var adminToken = await TokenAsync(client, ApiFactory.AdminUsername, "Desktop");
        var userToken = await TokenAsync(client, ApiFactory.UserUsername, "Mobile");
        var title = $"API {Guid.NewGuid():N}";

        var created = await client.SendAsync(Request(HttpMethod.Post, "/admin/news", adminToken,
            Form(title, TestImages.Png(), "image/png", "slika.png")));
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        var news = (await created.Content.ReadFromJsonAsync<NewsResponse>())!;

        var list = await client.SendAsync(Request(HttpMethod.Get, $"/news?fts={title}", userToken));
        var json = await list.Content.ReadAsStringAsync();
        Assert.Contains($"\"imageUrl\":\"/news/{news.Id}/image?v=", json);
        Assert.DoesNotContain("\"image\":", json);

        var image = await client.SendAsync(Request(HttpMethod.Get, news.ImageUrl, userToken));
        Assert.Equal(HttpStatusCode.OK, image.StatusCode);
        Assert.Equal("image/png", image.Content.Headers.ContentType?.MediaType);
        Assert.Equal(TestImages.Png(), await image.Content.ReadAsByteArrayAsync());

        var deleted = await client.SendAsync(Request(HttpMethod.Delete, $"/admin/news/{news.Id}", adminToken));
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
        Assert.Equal(HttpStatusCode.NotFound,
            (await client.SendAsync(Request(HttpMethod.Get, $"/news/{news.Id}", userToken))).StatusCode);
    }
}
