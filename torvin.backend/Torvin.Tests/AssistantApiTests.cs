using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Responses;
using Torvin.Services.Database;

namespace Torvin.Tests;

// Asistent kroz HTTP: role, validacija i jasna poruka kad AI ključ nije postavljen
[Collection(ApiCollection.Name)]
public class AssistantApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web) { Converters = { new JsonStringEnumConverter() } };

    public Task InitializeAsync() => factory.SeedUsersAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private async Task<HttpClient> ClientAsync(string? username, string app)
    {
        var client = factory.CreateClient();
        if (username is null)
        {
            return client;
        }

        var login = await client.PostAsJsonAsync("/auth/login", new { login = username, password = TestUsers.Password, app });
        login.EnsureSuccessStatusCode();
        var token = (await login.Content.ReadFromJsonAsync<LoginResponse>())!.Token;
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return client;
    }

    [Fact]
    public async Task Anonymous_GetsUnauthorized_AndAdminForbidden()
    {
        var anonymous = await ClientAsync(null, "Mobile");
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");

        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/assistant/messages")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await admin.GetAsync("/assistant/messages")).StatusCode);
    }

    [Theory]
    [InlineData("", "Unesite pitanje.")]
    [InlineData("Zdravo", "Asistent trenutno nije dostupan. Pokušajte kasnije.")]
    public async Task Question_IsValidated_AndMissingKeyIsNotServerError(string question, string message)
    {
        var client = await ClientAsync(ApiFactory.UserUsername, "Mobile");

        var response = await client.PostAsJsonAsync("/assistant/messages", new { question });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var error = await response.Content.ReadFromJsonAsync<ErrorResponse>(Json);
        Assert.Contains(message, question.Length == 0 ? error!.Errors!["question"][0] : error!.Message);
    }
}
