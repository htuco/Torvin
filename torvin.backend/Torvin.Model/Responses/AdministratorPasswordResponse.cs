namespace Torvin.Model.Responses;

// Privremena lozinka postoji samo u ovom odgovoru: u bazi je hash, a u email, log i audit ne ide
public sealed record AdministratorPasswordResponse(AdministratorResponse Administrator, string TemporaryPassword);
