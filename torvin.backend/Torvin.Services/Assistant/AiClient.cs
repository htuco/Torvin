using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Torvin.Services.Configuration;

namespace Torvin.Services.Assistant;

public sealed record AiMessage(
    [property: JsonPropertyName("role")] string Role,
    [property: JsonPropertyName("content")] string Content);

public interface IAiClient
{
    // Vraća null kad odgovor nije dobijen (nema ključa, greška ili timeout servisa)
    Task<string?> CompleteAsync(IReadOnlyList<AiMessage> messages, CancellationToken cancellationToken = default);
}

// OpenAI-kompatibilan chat completions, pa se provajder mijenja samo kroz .env
public sealed class AiClient(HttpClient http, IOptions<AiOptions> options, ILogger<AiClient> logger) : IAiClient
{
    private const int Attempts = 2;
    private static readonly TimeSpan RetryDelay = TimeSpan.FromSeconds(1);

    public async Task<string?> CompleteAsync(IReadOnlyList<AiMessage> messages,
        CancellationToken cancellationToken = default)
    {
        var settings = options.Value;
        if (string.IsNullOrWhiteSpace(settings.ApiKey))
        {
            logger.LogWarning("AI ključ nije postavljen, asistent nije dostupan");
            return null;
        }

        for (var attempt = 1; ; attempt++)
        {
            try
            {
                using var request = new HttpRequestMessage(HttpMethod.Post, "chat/completions")
                {
                    Content = JsonContent.Create(new CompletionRequest(settings.Model, messages)),
                };
                request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", settings.ApiKey);
                using var response = await http.SendAsync(request, cancellationToken);

                if (response.IsSuccessStatusCode)
                {
                    var body = await response.Content.ReadFromJsonAsync<CompletionResponse>(cancellationToken);
                    var answer = body?.Choices?.FirstOrDefault()?.Message?.Content?.Trim();
                    return string.IsNullOrEmpty(answer) ? null : answer;
                }

                // Tijelo greške se ne loguje, jer može sadržavati dio upita
                logger.LogWarning("AI servis je vratio {StatusCode}", (int)response.StatusCode);
                var transient = response.StatusCode == HttpStatusCode.TooManyRequests
                    || (int)response.StatusCode >= 500;
                if (!transient || attempt == Attempts)
                {
                    return null;
                }
            }
            catch (HttpRequestException exception)
            {
                logger.LogWarning(exception, "AI servis nije dostupan");
                if (attempt == Attempts)
                {
                    return null;
                }
            }
            catch (JsonException exception)
            {
                logger.LogWarning(exception, "AI servis je vratio neispravan odgovor");
                return null;
            }
            // Timeout HttpClienta, a ne prekid zahtjeva od strane korisnika. Ne ponavlja se, da korisnik ne čeka duplo
            catch (TaskCanceledException exception) when (!cancellationToken.IsCancellationRequested)
            {
                logger.LogWarning(exception, "AI servis nije odgovorio na vrijeme");
                return null;
            }

            await Task.Delay(RetryDelay, cancellationToken);
        }
    }

    private sealed record CompletionRequest(
        [property: JsonPropertyName("model")] string Model,
        [property: JsonPropertyName("messages")] IReadOnlyList<AiMessage> Messages);

    private sealed record CompletionResponse(IReadOnlyList<Choice>? Choices);

    private sealed record Choice(AiMessage? Message);
}
