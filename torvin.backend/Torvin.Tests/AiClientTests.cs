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

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,
            CancellationToken cancellationToken)
        {
            Body = await request.Content!.ReadAsStringAsync(cancellationToken);
            Authorization = request.Headers.Authorization?.ToString();
            return respond(++Calls);
        }
    }

    private static HttpResponseMessage Ok(string content) => new(HttpStatusCode.OK)
    {
        Content = JsonContent.Create(new { choices = new[] { new { message = new { role = "assistant", content } } } }),
    };

    private static AiClient Client(StubHandler handler, string key = "tajni-kljuc") =>
        new(new HttpClient(handler) { BaseAddress = new Uri("http://ai-test/v1/") },
            Options.Create(new AiOptions { ApiKey = key, Model = "test-model" }), NullLogger<AiClient>.Instance);

    private static Task<string?> CompleteAsync(AiClient client) => client.CompleteAsync([new AiMessage("user", "Zdravo")]);

    [Fact]
    public async Task SendsModelMessagesAndKey_AndReturnsAnswer()
    {
        var handler = new StubHandler(_ => Ok("Pozdrav"));

        Assert.Equal("Pozdrav", await CompleteAsync(Client(handler)));

        Assert.Equal("Bearer tajni-kljuc", handler.Authorization);
        Assert.Contains("\"model\":\"test-model\"", handler.Body);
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
    public async Task WithoutKey_NothingIsSent()
    {
        var handler = new StubHandler(_ => Ok("Pozdrav"));

        Assert.Null(await CompleteAsync(Client(handler, key: "")));
        Assert.Equal(0, handler.Calls);
    }
}
