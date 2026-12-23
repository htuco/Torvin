using System.Net;
using System.Net.Http.Json;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Torvin.Services.Assistant;
using Torvin.Services.Configuration;

namespace Torvin.Tests;

public class AiClientTests
{
    private sealed class StubHandler(Func<int, HttpResponseMessage> respond) : HttpMessageHandler
    {
        public int Calls { get; private set; }
        public string? Body { get; private set; }
        public string? Authorization { get; private set; }
        public List<(string Url, string? Authorization)> Requests { get; } = [];

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,
            CancellationToken cancellationToken)
        {
            Body = await request.Content!.ReadAsStringAsync(cancellationToken);
            Authorization = request.Headers.Authorization?.ToString();
            Requests.Add((request.RequestUri!.ToString(), Authorization));
            return respond(++Calls);
        }
    }

    private static HttpResponseMessage Ok(string content) => new(HttpStatusCode.OK)
    {
        Content = JsonContent.Create(new { choices = new[] { new { message = new { role = "assistant", content } } } }),
    };

    private static AiClient Client(StubHandler handler, string key = "tajni-kljuc", string? fallbackUrl = null) =>
        new(new HttpClient(handler) { BaseAddress = new Uri("http://ai-test/v1/") },
            Options.Create(new AiOptions
            {
                ApiKey = key,
                Model = "test-model",
                FallbackBaseUrl = fallbackUrl,
                FallbackModel = fallbackUrl is null ? null : "lokalni-model",
            }), NullLogger<AiClient>.Instance);

    private static Task<string?> CompleteAsync(AiClient client) => client.CompleteAsync([new AiMessage("user", "Zdravo")]);

    [Fact]
    public async Task SendsModelMessagesAndKey_AndReturnsAnswer()
    {
        var handler = new StubHandler(_ => Ok("Pozdrav"));

        Assert.Equal("Pozdrav", await CompleteAsync(Client(handler)));

        Assert.Equal("Bearer tajni-kljuc", handler.Authorization);
        Assert.Contains("\"model\":\"test-model\"", handler.Body);
        Assert.DoesNotContain("temperature", handler.Body);
        Assert.Contains("\"role\":\"user\"", handler.Body);
    }

    [Fact]
    public async Task ServerError_IsRetriedOnce()
    {
        var handler = new StubHandler(call => call == 1 ? new(HttpStatusCode.BadGateway) : Ok("Pozdrav"));

        Assert.Equal("Pozdrav", await CompleteAsync(Client(handler)));
        Assert.Equal(2, handler.Calls);
    }

    [Theory]
    [InlineData(HttpStatusCode.Unauthorized, 1)]
    [InlineData(HttpStatusCode.ServiceUnavailable, 2)]
    public async Task Failure_ReturnsNull(HttpStatusCode status, int calls)
    {
        var handler = new StubHandler(_ => new HttpResponseMessage(status));

        Assert.Null(await CompleteAsync(Client(handler)));
        Assert.Equal(calls, handler.Calls);
    }

    [Fact]
    public async Task Timeout_ReturnsNull_WithoutRetry()
    {
        var handler = new StubHandler(_ => throw new TaskCanceledException());

        Assert.Null(await CompleteAsync(Client(handler)));
        Assert.Equal(1, handler.Calls);
    }

    [Fact]
    public async Task PrimaryFailure_UsesFallback_WithoutKey()
    {
        var handler = new StubHandler(call => call == 1 ? new(HttpStatusCode.Unauthorized) : Ok("Lokalno"));

        Assert.Equal("Lokalno", await CompleteAsync(Client(handler, fallbackUrl: "http://lokalni/v1")));

        Assert.Equal(("http://lokalni/v1/chat/completions", null), handler.Requests[1]);
        Assert.Contains("\"model\":\"lokalni-model\"", handler.Body);
        Assert.Contains("\"temperature\":0.2", handler.Body);
    }

    [Fact]
    public async Task ExhaustedQuota_IsRetried_ThenFallbackAnswers()
    {
        var handler = new StubHandler(call => call < 3 ? new(HttpStatusCode.TooManyRequests) : Ok("Lokalno"));

        Assert.Equal("Lokalno", await CompleteAsync(Client(handler, fallbackUrl: "http://lokalni/v1")));
        Assert.Equal(3, handler.Calls);
    }

    [Fact]
    public async Task BothFail_ReturnsNull()
    {
        var handler = new StubHandler(_ => new HttpResponseMessage(HttpStatusCode.NotFound));

        Assert.Null(await CompleteAsync(Client(handler, fallbackUrl: "http://lokalni/v1")));
        Assert.Equal(2, handler.Calls);
    }

    [Fact]
    public async Task PrimaryTimeout_UsesFallback()
    {
        var handler = new StubHandler(call => call == 1 ? throw new TaskCanceledException() : Ok("Lokalno"));

        Assert.Equal("Lokalno", await CompleteAsync(Client(handler, fallbackUrl: "http://lokalni/v1")));
    }

    [Fact]
    public async Task WithoutKey_OnlyFallbackIsCalled()
    {
        var handler = new StubHandler(_ => Ok("Lokalno"));

        Assert.Equal("Lokalno", await CompleteAsync(Client(handler, key: "", fallbackUrl: "http://lokalni/v1/")));
        Assert.Equal("http://lokalni/v1/chat/completions", Assert.Single(handler.Requests).Url);
    }

    [Fact]
    public async Task PrimarySuccess_DoesNotCallFallback()
    {
        var handler = new StubHandler(_ => Ok("Glavni"));

        Assert.Equal("Glavni", await CompleteAsync(Client(handler, fallbackUrl: "http://lokalni/v1")));
        Assert.Equal(1, handler.Calls);
    }

    [Fact]
    public async Task WithoutKey_NothingIsSent()
    {
        var handler = new StubHandler(_ => Ok("Pozdrav"));

        Assert.Null(await CompleteAsync(Client(handler, key: "")));
        Assert.Equal(0, handler.Calls);
    }
}
