using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Podatak korisnika korišten za odgovor: vrsta ("Kartica", "Transakcija") i opis bez internih ID-eva
public sealed record AssistantSource(string Type, string Description);

public sealed record ChatMessageResponse(
    ChatMessageRole Role,
    string Content,
    IReadOnlyList<AssistantSource> Sources,
    DateTime CreatedAt);

public sealed record AssistantAnswerResponse(string Answer, IReadOnlyList<AssistantSource> Sources, DateTime CreatedAt);
