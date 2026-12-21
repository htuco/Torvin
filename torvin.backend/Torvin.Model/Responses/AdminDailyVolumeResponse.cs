namespace Torvin.Model.Responses;

// Jedan lokalni dan grafikona: uspješan promet u osnovnoj valuti i broj takvih transakcija
public sealed record AdminDailyVolumeResponse(DateOnly Date, decimal Amount, int Count);
