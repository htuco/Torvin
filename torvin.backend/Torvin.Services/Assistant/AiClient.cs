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
    // Mali lokalni modeli uz podrazumijevanu temperaturu izmišljaju podatke. Glavnom servisu se ne zadaje
    private const double FallbackTemperature = 0.2;
    private static readonly TimeSpan RetryDelay = TimeSpan.FromSeconds(1);

    public async Task<string?> CompleteAsync(IReadOnlyList<AiMessage> messages,
        CancellationToken cancellationToken = default)
    {
        var settings = options.Value;
        string? answer = null;
        if (string.IsNullOrWhiteSpace(settings.ApiKey))
        {
            logger.LogWarning("AI ključ nije postavljen");
        }
        else
        {
            answer = await SendAsync("glavni", "chat/completions", settings.Model, settings.ApiKey, temperature: null, messages,
                cancellationToken);
        }

        if (answer is not null || settings.FallbackBaseUrl is null)
        {
            return answer;
        }

        // Puna adresa, i namjerno bez ključa: ključ glavnog servisa ne ide nikome drugom
        return await SendAsync("rezervni", settings.FallbackBaseUrl.TrimEnd('/') + "/chat/completions", settings.FallbackModel!,
            apiKey: null, FallbackTemperature, messages, cancellationToken);
    }

    private async Task<string?> SendAsync(string service, string url, string model, string? apiKey,
        double? temperature, IReadOnlyList<AiMessage> messages,
        CancellationToken cancellationToken)
    {
        for (var attempt = 1; ; attempt++)
        {
            try
            {
                using var request = new HttpRequestMessage(HttpMethod.Post, url)
                {
                    Content = JsonContent.Create(new CompletionRequest(model, messages, temperature)),
                };
                if (apiKey is not null)
                {
                    request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiKey);
                }

                using var response = await http.SendAsync(request, cancellationToken);

                if (response.IsSuccessStatusCode)
                {
                    var body = await response.Content.ReadFromJsonAsync<CompletionResponse>(cancellationToken);
                    var answer = body?.Choices?.FirstOrDefault()?.Message?.Content?.Trim();
                    return string.IsNullOrEmpty(answer) ? null : answer;
                }

                // Tijelo greške se ne loguje, jer može sadržavati dio upita
                logger.LogWarning("AI servis ({Service}) je vratio {StatusCode}", service, (int)response.StatusCode);
                var transient = response.StatusCode == HttpStatusCode.TooManyRequests
                    || (int)response.StatusCode >= 500;
                if (!transient || attempt == Attempts)
                {
                    return null;
                }
            }
            catch (HttpRequestException exception)
            {
                logger.LogWarning(exception, "AI servis ({Service}) nije dostupan", service);
                if (attempt == Attempts)
                {
                    return null;
                }
            }
            catch (JsonException exception)
            {
                logger.LogWarning(exception, "AI servis ({Service}) je vratio neispravan odgovor", service);
                return null;
            }
            // Timeout HttpClienta, a ne prekid zahtjeva od strane korisnika. Ne ponavlja se, da korisnik ne čeka duplo
            catch (TaskCanceledException exception) when (!cancellationToken.IsCancellationRequested)
            {
                logger.LogWarning(exception, "AI servis ({Service}) nije odgovorio na vrijeme", service);
                return null;
            }

            await Task.Delay(RetryDelay, cancellationToken);
        }
    }

    private sealed record CompletionRequest(
        [property: JsonPropertyName("model")] string Model,
        [property: JsonPropertyName("messages")] IReadOnlyList<AiMessage> Messages,
        [property: JsonPropertyName("temperature"), JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
        double? Temperature);

    private sealed record CompletionResponse(IReadOnlyList<Choice>? Choices);

    private sealed record Choice(AiMessage? Message);
}
