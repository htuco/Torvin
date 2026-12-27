# Torvin

Digitalni novčanik: virtualne kartice, slanje novca, zahtjevi za novac, trajni nalozi, štednja, budžet i AI asistent.
Korisnici rade na mobilnoj, a administratori na desktop aplikaciji. Stvarnog plaćanja nema, novac postoji samo u sistemu.

Seminarski rad iz predmeta Razvoj softvera II, FIT Mostar. Autor: Hamza Tuco, IB230181.

## Pokretanje

Trebaju Docker Desktop, Android emulator i Windows s najmanje 16 GB RAM-a (8 GB ako se ne pali emulator).

1. Kloniraj repo i u njegov root raspakuj `.env-tajne.zip` (šifra je na DLWMS-u), da nastane fajl `.env`.
   Bez ZIP-a posluži i `cp .env.example .env`; tada sve radi osim AI asistenta.
2. U rootu repoa pokreni `docker compose up -d --build`. Prvi put traje nekoliko minuta.
3. Iz GitHub Releasea preuzmi `fit-build-YYYY-MM-DD.zip` i raspakuj ga.
   - **Desktop:** pokreni `Release/torvin_desktop.exe`.
   - **Mobilna:** prevuci `app-release.apk` na upaljen emulator. Ako je stara verzija već instalirana, prvo je obriši.

Bazu ne treba praviti ni puniti. API je pri prvom startu sam napravi i upiše račune i podatke za svaki ekran.

## Računi

Lozinka je svuda `test`.

| Aplikacija | Korisničko ime | Za šta |
|---|---|---|
| Desktop | `desktop` | administrator |
| Desktop | `systemadmin` | administrator sistema: uz sve ostalo dodaje i administratore |
| Mobilna | `mobile` | korisnik s punom historijom, najbolji za pregled |
| Mobilna | `korisnik1`, `korisnik2`, `korisnik3` | korisnici za ručno testiranje, 1.000 KM na kartici |
| Mobilna | `elmir.babovic@edu.fit.ba` | prof. dr. Elmir Babović, 1.000 KM na kartici |
| Mobilna | `denis.music@edu.fit.ba` | prof. dr. Denis Mušić, 1.000 KM na kartici |
| Mobilna | `amel.music@edu.fit.ba` | asis. Amel Musić, 1.000 KM na kartici |
| Mobilna | `adil.joldic@edu.fit.ba` | asis. Adil Joldić, 1.000 KM na kartici |

## Šta probati

1. **Slanje novca:** kao `korisnik1` pošalji iznos korisniku `korisnik2`, pa se prijavi kao on. Uplata i obavijest su tu.
2. **Nova kartica:** broj `4111111111111111` i bilo koji budući datum. Kod za aktivaciju stiže u Mailpit.
3. **Poništenje:** kao `mobile` otvori poslanu transakciju i zatraži poništenje, pa ga na desktopu odobri ili odbij.
4. **Anomalije:** na desktopu pregledaj sumnjive transakcije koje je sistem sam označio.
5. **Izvještaji:** na desktopu napravi PDF izvještaj, a na mobilnoj PDF izvod kartice.

## Adrese

| Šta | Adresa | Pristup |
|---|---|---|
| API (Swagger) | `http://localhost:5080/swagger` | token iz `POST /auth/login` |
| Mailpit (svi poslani mailovi) | `http://localhost:8025` | bez prijave |
| RabbitMQ | `http://localhost:15672` | `RABBITMQ_USER` i `RABBITMQ_PASSWORD` iz `.env` |
| SQL Server, baza `230181` | `localhost,1401` | `sa` i `SQL_SA_PASSWORD` iz `.env` |

## Ako nešto ne radi

- **Aplikacija ne vidi server:** `docker compose ps` treba pokazati pet servisa. Port API-ja mora ostati `5080`.
- **API ili Worker se ne diže:** `docker compose logs api worker` ispiše koja varijabla fali u `.env`.
- **Sve ispočetka:** `docker compose down -v`, pa korak 2. Briše bazu i napuni je ponovo.

## Kako je napravljeno

Flutter, .NET 10, SQL Server i RabbitMQ. API obrađuje zahtjeve, a Worker sve u pozadini: mailove, obavijesti, trajne
naloge i detekciju anomalija.

```mermaid
flowchart LR
    M["Mobilna (Flutter)<br/>korisnik"] -->|HTTP + JWT| API["Torvin.API"]
    D["Desktop (Flutter)<br/>administrator"] -->|HTTP + JWT| API
    API --> DB[("SQL Server<br/>baza 230181")]
    API -->|poruke| MQ[["RabbitMQ"]]
    MQ --> W["Torvin.Worker"]
    W -->|zakazivači objavljuju| MQ
    W --> DB
    W -->|SMTP| MAIL["Mailpit / SMTP"]
    API -->|pitanja asistentu| AI["AI servis"]
```

Svaka ruta traži prijavu, osim onih bez kojih prijava nije moguća: prijava, registracija, potvrda emaila i reset lozinke.

| Dokument | Sadržaj |
|---|---|
| [Tehnička dokumentacija](docs/tehnicka-dokumentacija.md) | pokretanje iz koda, rute, pravila i sigurnost |
| [Anomalije i AI asistent](recommender-dokumentacija.md) | kako rade i zašto |
| [ERD](docs/Torvin%20-%20ERD.pdf) | model baze |
| [Dnevnik razvoja](docs/JOURNAL.md) | tok rada |
