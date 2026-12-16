namespace Torvin.Model.Messages;

// Cilj štednje je prvi put dostignut. Worker iz baze čita vlasnika, naziv i iznos, pa poruka nosi samo cilj
public sealed record SavingsGoalReached(
    Guid MessageId,
    int SavingsGoalId) : IMessage;
