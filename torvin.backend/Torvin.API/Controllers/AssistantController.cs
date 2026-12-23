using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Razgovor prijavljenog korisnika s asistentom. Korisnik se uzima iz tokena, pa nema pristupa tuđem razgovoru
[ApiController]
[Route("assistant")]
[Authorize(Roles = AppRoles.User)]
public sealed class AssistantController(IAssistantService assistantService) : ControllerBase
{
    [HttpPost("messages")]
    public Task<AssistantAnswerResponse> Ask(AssistantQuestionRequest request, CancellationToken cancellationToken) =>
        assistantService.AskAsync(request, cancellationToken);

    [HttpGet("messages")]
    public Task<PagedResult<ChatMessageResponse>> Get([FromQuery] BaseSearchObject search,
        CancellationToken cancellationToken) =>
        assistantService.GetMineAsync(search, cancellationToken);

    [HttpDelete("conversation")]
    public async Task<IActionResult> CloseConversation(CancellationToken cancellationToken)
    {
        await assistantService.CloseConversationAsync(cancellationToken);
        return NoContent();
    }
}
