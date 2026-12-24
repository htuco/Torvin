using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Podatak korisnika korišten za odgovor: vrsta ("Kartica", "Transakcija") i opis. Id je za otvaranje zapisa u aplikaciji:
// ne prikazuje se i ne ide modelu, a starije sačuvane poruke ga nemaju
public sealed record AssistantSource(string Type, string Description, int? Id = null);

public sealed record ChatMessageResponse(
    ChatMessageRole Role,
    string Content,
    IReadOnlyList<AssistantSource> Sources,
    DateTime CreatedAt);

public sealed record AssistantAnswerResponse(string Answer, IReadOnlyList<AssistantSource> Sources, DateTime CreatedAt);
