namespace Torvin.Model.Responses;

// Broj nepročitanih notifikacija za badge, koji klijent osvježava pollingom
public sealed record UnreadCountResponse(int Count);
