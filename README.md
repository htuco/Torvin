# Torvin

Torvin je platforma za upravljanje digitalnim novčanikom: virtualne kartice, interni transferi
između korisnika, zahtjevi za novac, trajni nalozi, štednja, budžet po kategorijama i AI asistent
za korisničku podršku (asistent Vin u mobilnoj aplikaciji, uz stranicu čestih pitanja). Platforma ne radi stvarno plaćanje. Balans postoji samo unutar sistema.

Seminarski rad iz predmeta Razvoj softvera II, FIT.
Autor: Hamza Tuco, IB230181.

- **Mobilna aplikacija** (Flutter) je za korisnike.
- **Desktop aplikacija** (Flutter, Windows) je za administratore.
- **Backend** se sastoji od REST API-ja i zasebnog Worker servisa povezanih preko RabbitMQ-a,
  nad SQL Server bazom.

## Brzi start

1. Pokreni Docker Desktop, raspakuj `.env-tajne.zip` u root repoa (za razvoj je dovoljno `cp .env.example .env`).
2. `docker compose up -d --build`, pa sačekaj da `docker compose ps` pokaže pet servisa.
3. Desktop: `Release/torvin_desktop.exe` iz predatog ZIP-a. Mobilna: `app-release.apk` prevučen u Android emulator.

| Aplikacija | Korisničko ime | Lozinka |
|---|---|---|
| Desktop, administrator | `desktop` | `test` |
| Desktop, administrator sistema | `systemadmin` | `test` |
| Mobilna, korisnik | `mobile` | `test` |
| Mobilna, nastavnik | `ime.prezime@edu.fit.ba` ([spisak](#pristupni-podaci)) | `test` |
| Mobilna, za ručno testiranje | `korisnik1`, `korisnik2`, `korisnik3` | `test` |
| SQL Server (`localhost,1401`, baza `230181`) | `sa` | `SQL_SA_PASSWORD` iz `.env` |

Bazu ne treba praviti ni puniti: pri prvom startu API sam primijeni migracije i upiše sve ove račune i demo podatke.

Za dodavanje kartice treba broj s ispravnom kontrolnom cifrom, npr. `4111111111111111` (Visa) ili `5555555555554444`
(Mastercard), i bilo koji budući datum isteka. Kod za potvrdu stiže u Mailpit, `http://localhost:8025`.

## Arhitektura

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

API obrađuje zahtjeve, a sve pozadinsko (email, notifikacije, detekcija anomalija, trajni nalozi, upozorenja) radi
Worker, iz poruka koje objave API ili njegovi zakazivači (trajni nalozi, istek kartica i zakazane obavijesti).

## Preduslovi

| Za šta | Treba |
|---|---|
| Backend | Docker Desktop (.NET SDK 10 samo za rad bez Dockera) |
| Mobilna | Flutter 3.50.4 i Android emulator, a za release APK i JDK 21 (dolazi uz Android Studio) |
| Desktop | Flutter 3.50.4 na Windowsu (Visual Studio s "Desktop development with C++") |

Predaja ima gotove buildove u GitHub Releaseu, pa Flutter treba samo za pokretanje iz koda.

### Koliko jak računar treba

| | Najmanje | Preporučeno |
|---|---|---|
| Backend i desktop aplikacija | 8 GB RAM-a | 16 GB |
| Backend, desktop i Android emulator | 16 GB RAM-a | 16 GB, uz zatvorene druge teške programe |
| Slobodan disk | 10 GB za Docker image fajlove i build, i još oko 10 GB za Android emulator | |

Izmjereno na Windowsu 11 sa 16 GB RAM-a: svih pet kontejnera zajedno drži oko 1,1 GB, desktop aplikacija oko 150 MB, a
emulator s 2 GB dodijeljene memorije stvarno zauzme oko 3,6 GB. Ako memorije nema dovoljno, u Device Manageru smanji RAM
emulatora na 2 GB i zatvori browser i Android Studio dok emulator radi.

## Pokretanje

### Backend (Docker)

Treba Docker Desktop (na Macu s Apple Siliconom uključena Rosetta, jer SQL Server image postoji
samo za amd64).

Konfiguracija se čita samo iz `.env` u rootu repoa. U predatom radu je u `.env-tajne.zip` (šifra je na DLWMS-u): raspakuj
ga u root, da nastane `.env`. Za razvoj je dovoljno `cp .env.example .env`. Zatim:

```bash
docker compose up -d --build
docker compose ps
```

Podiže se pet servisa: `sqlserver`, `rabbitmq`, `mailpit`, `api` i `worker`. Prvi start traje
nekoliko minuta jer se povlače imagei. API čeka da baza i RabbitMQ budu spremni.

| Šta | Adresa |
|---|---|
| API (Swagger) | `http://localhost:5080/swagger` |
| RabbitMQ UI | `http://localhost:15672` (port `RABBITMQ_UI_PORT`, korisnik i lozinka iz `.env`) |
| Mailpit (pregled poslanih mailova) | `http://localhost:8025` (port `MAILPIT_UI_PORT`) |
| SQL Server | `localhost,1401`, korisnik `sa`, lozinka iz `.env` |

Zaustavljanje: `docker compose down`. Baza ostaje sačuvana u volumeu `sqlserver-data`, a briše je
tek `docker compose down -v`.

API se na bazu spaja kao `sa` (`DB_USER`), jer SQL Server kontejner ima samo tog korisnika, pa je lozinka zapisana samo
jednom (`SQL_SA_PASSWORD`). Kontejner ima samopotpisan certifikat, pa veza koristi `TrustServerCertificate`.

### Backend (lokalno, bez Dockera)

Treba .NET SDK 10 i fajl `.env` u rootu repoa (`cp .env.example .env`). API i Worker ga u Development okruženju
učitaju sami. Baza, RabbitMQ i Mailpit mogu ostati u Dockeru (`docker compose up -d sqlserver rabbitmq mailpit`),
jer su vrijednosti u `.env` napisane za `localhost`.

```bash
cd torvin.backend
dotnet tool restore                    # dotnet-ef iz dotnet-tools.json, za migracije
dotnet run --project Torvin.API
dotnet run --project Torvin.Worker
dotnet test Torvin.slnx                # traži upaljen Docker (SQL Server testovi)
dotnet test Torvin.slnx --filter "Category!=SqlServer"   # brzo, bez Dockera
```

Većina testova radi nad bazom u memoriji. Testovi koji trebaju pravi SQL Server (prenosi novca, istovremenost, agregacije; `Category=SqlServer`) ga sami podignu
u Dockeru (Testcontainers, isti image kao u `docker-compose.yml`), jer baza u memoriji nema transakcije ni provjeru
istovremenih izmjena. Bez upaljenog Dockera ti testovi padaju.

API pri startu sam primijeni migracije i kreira bazu `230181` ako ne postoji, pa baza mora biti
podignuta prije API-ja. Ako varijabla fali, aplikacija ne starta i ispiše koje varijable nedostaju. Swagger je na
`http://localhost:5080/swagger`. Port se zadaje varijablom `API_PORT` u `.env` (preporučeno 5080, jer port 5000 na macOS-u
često zauzima AirPlay prijemnik).

`.env.example` postavlja `ASPNETCORE_ENVIRONMENT=Development` i za Docker, da bi Swagger bio dostupan za pregled API-ja.
Ni tada klijent ne dobija stack trace: `ExceptionMiddleware` za svaku neočekivanu grešku vraća istu poruku u svakom
okruženju, a detalji idu samo u log.

### Mobilna aplikacija

```bash
cd torvin.frontend/torvin_mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5080
```

`10.0.2.2` je adresa računara iz Android emulatora, a za iOS simulator i desktop je `localhost`. Release APK smije zvati API preko `http`
(`usesCleartextTraffic` u `AndroidManifest.xml`), jer lokalni API nema TLS. Bez `API_BASE_URL` aplikacija pri startu
javlja grešku.

Mobilna ima prijavu, registraciju s potvrdom emaila (kod stiže u Mailpit, `http://localhost:8025`), zaboravljenu
lozinku i reset. Novi kod za potvrdu stiže pri pokušaju prijave nepotvrđenim računom. Prijava radi samo za korisnike,
a administrator dobija poruku da koristi desktop aplikaciju.

Aplikacija ima donju traku s četiri taba: Početna, Kartice, Transakcije i Obavijesti. Svaki tab pamti ekran na kojem
je korisnik stao, a ponovni dodir na aktivan tab vraća na njegov prvi ekran. Android "Nazad" na prvom ekranu
ostalih tabova vodi na Početnu.

Početna jednim pozivom (`GET /dashboard`) pokazuje pozdrav, ukupan balans po valuti (oko sakriva iznose), brze akcije
(Pošalji, Dodaj karticu, QR za primanje na aktivnoj kartici, glavnoj kad je aktivna), otvorene kartice, zadnjih 5
transakcija i "Usluge" (zahtjevi za novac, trajni nalozi, omiljeni primaoci i PDF izvod). Povlačenje nadolje je osvježava, a osvježi se i sama poslije slanja
novca i svake promjene kartice. Bez ijedne kartice nudi samo dodavanje kartice. Akcija koja nije moguća (slanje i QR
bez aktivne kartice, dodavanje na pet otvorenih) je siva, a ispod piše zašto.

Kartica ukupnog balansa je prva strana karusela, a iza nje su do tri najnovije novosti (`GET /news?pageSize=3`);
strane se same mijenjaju svakih 10 sekundi (dodir odgađa, a uz isključeno kretanje na uređaju stoje), a dodir na novost
otvara detalje. Ako novosti nema ili se ne učitaju, ostaje samo balans.

Kartice (tab Kartice): snop koji se raširi dugmetom ili povlačenjem i lista s filterom po statusu, detalji sa zadnje tri promjene na kartici ("Sve" otvara Transakcije s filterom te kartice), dodavanje
(tip, valuta, broj, mjesec i godina isteka, pa kod iz emaila), blokiranje uz potvrdu, deblokiranje, prijava gubitka
ili krađe, QR kod za primanje i prebacivanje iznosa na svoju drugu karticu iste valute. Za prebacivanje korisnik `mobile`
prvo deblokira karticu "Posao". Akcija koja za status kartice nije moguća je onemogućena, a ispod piše zašto. Za probu
dodavanja radi testni broj `4111111111111111`. Polje forme javlja grešku tek kad ga korisnik promijeni, a sva polja se
provjere pri slanju.

Novac se šalje s Početne ("Pošalji") ili iz taba Transakcije: kartica (samo aktivne, uz dostupan balans), iznos
(`1.245,00`: tačka za hiljade, zarez za decimale, uz brze sume 20/50/100/200), primalac i napomena. Primalac se bira
iz reda omiljenih, pretragom (od 3 znaka) ili skeniranjem QR koda, koji popuni primaoca i iznos iz koda. Prije slanja
dijalog pokazuje sažetak, a poslije slanja ekran potvrde pokazuje iznos, primaoca i broj reference. Bez aktivne
kartice forma se ne otvara. QR za primanje (detalji kartice) može nositi iznos, sam se obnovi kad istekne i dijeli se kao slika. Skeniranje traži dozvolu kamere, a bez
nje ekran objašnjava kako je dati.

Historija (tab Transakcije) ima pretragu (ime, napomena, referenca), smjer, period, karticu i iznos od–do, grupisana
je po danu i učitava sljedeću stranicu pri skrolanju. Dodir na transakciju (i u historiji kartice) otvara detalje:
datum, tip, smjer, kartice (zadnje 4 cifre), napomenu, kategoriju i referencu, uz "Dodaj u omiljene". "Omiljeni
primaoci" (Usluge na Početnoj) imaju pretragu, a dodir otvara kontakt karticu: slanje novca, zahtjev za novac toj osobi,
izmjena nadimka i uklanjanje uz potvrdu.
Materialovi tekstovi (izbor datuma, Nazad) su na bosanskom. Period prati lokalni dan, kao i grupisanje historije:
transakcija iz 00:30 po našem vremenu je u tom danu, i u filteru i pod zaglavljem dana.

### Desktop aplikacija

```bash
cd torvin.frontend/torvin_desktop
flutter pub get
flutter run -d windows --dart-define=API_BASE_URL=http://localhost:5080
```

Za predaju se pravi Windows build, a na Macu se može razvijati i s `-d macos`. Desktop prijava radi samo za
administratore. Token se čuva u sigurnom skladištu sistema (Windows Credential Manager, macOS Keychain), a kad istekne ili
bude opozvan, aplikacija se vrati na prijavu.

### Pokretanje iz Releasea

1. Podigni backend (gore). `API_PORT` mora ostati `5080`, jer je ta adresa ugrađena u buildove.
2. Raspakuj `fit-build-YYYY-MM-DD.zip`.
3. Android: u pokrenutom emulatoru obriši staru verziju aplikacije, pa prevuci `app-release.apk` na njega.
4. Windows: pokreni `Release/torvin_desktop.exe`.

Prijava je s korisnicima iz sljedećeg poglavlja.

### Windows i Android build

Release build se pravi u GitHub Actions, jer Windows build traži Windows mašinu. Workflow `build-release` se pokreće
ručno (Actions → build-release → Run workflow) i daje dva artefakta: `windows-release` (sadržaj foldera `Release/`, s
`torvin_desktop.exe`, API na `http://localhost:5080`) i `android-apk` (`app-release.apk`, API na `http://10.0.2.2:5080`). Za telefon na USB kablu
pri pokretanju upiši `http://localhost:5080`, pa prije otvaranja aplikacije pokreni `adb reverse tcp:5080 tcp:5080`.
Prvi Windows build preuzima biblioteku pdfium (ispis izvještaja), pa traži internet.
Svaki pull request prolazi workflow `ci`: build backenda bez upozorenja, svi testovi backenda (i oni nad SQL Serverom,
jer runner ima Docker), te `flutter analyze` i `flutter test` za sva tri Flutter projekta.

## Pristupni podaci

Testni korisnici nastaju seedom baze pri prvom startu API-ja:

| Aplikacija | Korisničko ime | Lozinka |
|---|---|---|
| Desktop | `desktop` | `test` |
| Mobilna | `mobile` | `test` |
| Desktop, administrator sistema | `systemadmin` | `test` |

Računi za pregled rada u mobilnoj aplikaciji. Prijava ide emailom ili korisničkim imenom (dio prije `@`), a svaki ima aktivnu
karticu s 1.000 KM, pa se novac može odmah slati s jednog na drugi:

| Korisnik | Email | Lozinka |
|---|---|---|
| Elmir Babović | `elmir.babovic@edu.fit.ba` | `test` |
| Denis Mušić | `denis.music@edu.fit.ba` | `test` |
| Amel Musić | `amel.music@edu.fit.ba` | `test` |
| Adil Joldić | `adil.joldic@edu.fit.ba` | `test` |
| Za ručno testiranje | `korisnik1@torvin.local`, `korisnik2@torvin.local`, `korisnik3@torvin.local` | `test` |

Administrator sistema radi sve što i administrator (`desktop`), a uz to dodaje i deaktivira administratore. Ako ga baza nema,
dobije ga pri startu API-ja i kad već ima druge podatke (osim ako je ime `systemadmin` već zauzeto; tada start upiše upozorenje u log). Baza koja
već ima administratora sistema pod drugim imenom ga zadržava.

Seed upisuje i još sedam izmišljenih korisnika (lozinka `test`, jedan blokiran), kartice u svim statusima, oko 100
transakcija kroz zadnjih 100 dana (i nekoliko današnjih), zahtjeve za novac i poništenja u svim stanjima, trajne naloge, štednju,
budžete, notifikacije i obavijesti sa slikama. Datumi su računati od trenutka seedanja, pa "ovaj mjesec"
uvijek ima podatke. Seed se pokreće samo kad u bazi nema korisnika, a ispočetka ga vraća
`docker compose down -v && docker compose up -d --build`.

## Prijava i sigurnost

Prijava ide preko `POST /auth/login` s korisničkim imenom ili emailom, lozinkom i aplikacijom (`Desktop` ili
`Mobile`). Desktop prima samo administratore, a mobilna samo korisnike. Odgovor sadrži JWT koji važi
`JWT_EXPIRES_MINUTES` minuta. U Swaggeru se token zalijepi jednom preko dugmeta **Authorize**.

- Svaki controller je zaštićen (`[Authorize]`). Anonimne su samo akcije auth toka, jer bez njih korisnik ne
  može doći do prijave:

  | Endpoint | Zašto je anonimno |
  |---|---|
  | `POST /auth/login` | korisnik još nema token |
  | `POST /auth/register` | korisnik još nema račun |
  | `POST /auth/verify-email` | dio registracije: bez potvrđenog emaila prijava nije moguća |
  | `POST /auth/resend-verification` | novi kod za potvrdu, dok se korisnik još ne može prijaviti |
  | `POST /auth/forgot-password` | korisnik bez lozinke ne može dobiti token |
  | `POST /auth/reset-password` | isto, a promjenu odobrava kod iz maila |

- `POST /auth/logout` opoziva token na serveru, pa isti token odmah dobija 401.
- Kad admin blokira korisnika, njegov postojeći token dobija 401 već na sljedećem zahtjevu, a nova prijava 403
  ("Račun je blokiran"). Uz svaki zahtjev server provjerava da li je račun aktivan; odgovor drži u kešu minut, a
  blokiranje i aktivacija ga brišu. Keš je u procesu API-ja, a API radi kao jedna instanca.
- Promjena i reset lozinke poništavaju sve ranije tokene računa (token nosi verziju koju server poredi).
- Novi administrator dobija privremenu lozinku. Dok je ne promijeni, njegov token smije pozvati samo `PUT /me/password` i
  `POST /auth/logout`, a sve ostalo vraća 403. To provjerava server (`PasswordChangeMiddleware`), a desktop dotle prikazuje samo
  ekran za novu lozinku.
- Registracija ne prima rolu: svaki novi račun je `User`, s nepotvrđenim emailom. Na email stiže šestocifreni
  kod koji važi 15 minuta. Prijava prije potvrde vraća 403 i šalje novi kod (najviše jednom u minuti).
- Zaboravljena lozinka uvijek vraća isti odgovor, i za email koji ne postoji. Kod za reset važi 30 minuta, a
  nova lozinka ne smije biti jedna od zadnje tri. Uspješan reset otključava račun.
- Kodovi su jednokratni, imaju najviše 5 pokušaja i u bazi su samo hashirani (PBKDF2, kao lozinke).
- Pokušaj unosa koda se snima odmah, prije provjere koda i odvojeno od same operacije (potvrda emaila, reset lozinke,
  aktivacija kartice). Brojač tako ostaje i kad operacija poslije padne, a paralelni zahtjevi ne dobiju više od 5
  pokušaja. Zato to snimanje namjerno nije u istoj transakciji s operacijom.
- Lozinka ima 8–100 znakova, veliko i malo slovo, broj i specijalni znak, bez korisničkog imena i emaila.
- Mailove šalje Worker: API objavi poruku u red `email`, a Worker je pošalje preko SMTP-a. Neuspjelo slanje
  se ponavlja poslije 1, 2, 4 i 8 sekundi, a onda poruka ide u red `email.dlq` (vidi se u RabbitMQ UI-ju).
  U razvoju svi mailovi stižu u Mailpit (`http://localhost:8025`). Cijeli tok je u `torvin.backend/Torvin.API/Torvin.API.http`.
- Poslije 5 pogrešnih lozinki zaredom račun je zaključan 15 minuta. Pogrešno ime i pogrešna lozinka imaju istu
  poruku, da odgovor ne otkriva koji računi postoje.
- Greške 401 i 403 imaju isto tijelo kao ostale greške API-ja (`{ "message": ... }`).

## Profil

| Ruta | Šta |
|---|---|
| `GET /me`, `PUT /me` | moji podaci; mijenjaju se ime, prezime i telefon, a korisničko ime i email ne |
| `PUT /me/password` | trenutna, nova i potvrda; nova ne smije biti jedna od zadnje tri, a odgovor je novi token. Admin je mijenja iz korisničkog menija na desktopu |
| `PUT/DELETE /me/photo` | moja profilna slika (i administrator, iz korisničkog menija na desktopu): JPEG, PNG ili WebP do `NEWS_IMAGE_MAX_BYTES`, sadržaj se provjerava po prvim bajtovima |
| `GET /photos/{key}` | slika bilo koje osobe; `photoKey` stiže u odgovoru uz njeno ime |

**Pristup slikama.** Svaka slika ima nasumičan ključ (32 znaka, `RandomNumberGenerator`), nov uz svaku novu sliku. Server ga šalje samo uz ime
osobe koju korisnik ionako vidi: u njegovoj transakciji, zahtjevu, nalogu, pretrazi primaoca i omiljenim. Ko osobu ne vidi, ne zna ni ključ,
pa se slike ne mogu skidati redom po ID-u, a pogrešan ključ daje 404. Liste nose samo ključ, nikad bajtove slike, i ne traže dodatan upit po
osobi. Aplikacije istu sliku učitaju jednom, a dok je nema prikazuju inicijale.

Mobilna: avatar na Početnoj otvara profil, gdje su i tema i odjava. Slika se snima kamerom ili bira iz galerije.

## AI asistent

Asistent radi preko bilo kojeg servisa s OpenAI kompatibilnim `chat/completions` API-jem. Adresa, model, ključ,
vrijeme čekanja i dnevni broj pitanja po korisniku su u `.env` (`AI_BASE_URL`, `AI_MODEL`, `AI_API_KEY`,
`AI_TIMEOUT_SECONDS`, `AI_DAILY_MESSAGE_LIMIT`). Bez `AI_API_KEY` sistem se normalno pokreće, a asistent odgovara da
trenutno nije dostupan.

Opcionalno, `AI_FALLBACK_BASE_URL` i `AI_FALLBACK_MODEL` zadaju rezervni servis koji se pita kad glavni ne odgovori
(nema ključa, greška ili isteklo vrijeme), npr. model pokrenut lokalno kroz [Ollamu](https://ollama.com). Dobija isti
upit kao glavni, a ključ glavnog servisa mu se ne šalje.

| Ruta | Šta radi |
|---|---|
| `POST /assistant/messages` | pitanje (najviše 500 znakova); vraća `answer` i `sources` (tip, opis i ID zapisa; ID služi da aplikacija otvori zapis i ne šalje se modelu) |
| `GET /assistant/messages` | tekući razgovor, najnovije prvo, uz `page`, `pageSize` i `fts` |
| `DELETE /assistant/conversation` | zatvara razgovor, sljedeće pitanje otvara novi |

Asistent samo objašnjava: ništa ne blokira, ne šalje i ne mijenja. Pitanja o ulaganju, kreditima i kamatama server
odbije sam, bez poziva modela. Podaci korisnika se šalju modelu samo kad ih pitanje traži:

| Kad | Šta se šalje |
|---|---|
| uvijek | uputa asistentu, pitanje i zadnjih 6 poruka tekućeg razgovora |
| pitanje o karticama | za kartice prijavljenog korisnika: zadnje 4 cifre, tip, status, valuta |
| pitanje o transakcijama | zadnjih 10 transakcija: datum, smjer, iznos s valutom, tip, status, referenca |
| pitanje o omiljenim primaocima | samo njihov broj; imena i slike mobilna učita sama i crta ih ispod odgovora |

Ne šalju se: ime, email, telefon, pun broj kartice, balans, imena primalaca i pošiljalaca, napomene, lozinke, tokeni
ni podaci drugih korisnika. Ono što korisnik sam upiše u pitanje šalje se takvo kakvo jeste.

## Referentni podaci

Svaka lista u API-ju je paginirana: `page` (od 1), `pageSize` (1–100, podrazumijevano 20) i `fts` za
pretragu po nazivu i kodu. Odgovor je `{ items, totalCount, page, pageSize }`, a `pageSize` iznad 100 vraća 400.
Šifarnici koje uređuje administrator primaju i `newestFirst=true` (najnoviji zapis prvi, za ekran uređivanja); bez njega
je redoslijed stalan, za padajuće liste.

| Ruta | Šta | Dodatni filter |
|---|---|---|
| `/card-types` | tipovi kartica | — |
| `/card-statuses` | statusi kartica | `code` |
| `/currencies` | valute | `code` |
| `/transaction-types` | tipovi transakcija | `code` |
| `/transaction-statuses` | statusi transakcija | `code` |
| `/transaction-categories` | kategorije transakcija | — |
| `/roles` | uloge | — |

- `GET` liste i `GET /{id}` su za svakog prijavljenog korisnika, jer pune padajuće liste u obje aplikacije.
  `POST`, `PUT /{id}` i `DELETE /{id}` su samo za administratora (ostali dobijaju 403).
- Statusi, tipovi transakcija i valute imaju kod (`code`). On se zadaje samo pri kreiranju i poslije se ne
  mijenja, jer se na njega veže logika. Sistemski statusi i tipovi (npr. `Active`, `Transfer`) se ne mogu
  obrisati. Administrator može dodati novi status ili tip, ali on nema ponašanje dok ga kod (prelazi statusa)
  ne uvede.
- Naziv je jedinstven u svakom šifarniku, a kod tamo gdje postoji.
- Zapis koji se koristi ne može se obrisati, a poruka kaže gdje se koristi, npr. "Valuta EUR se koristi i ne
  može se obrisati (kartice: 2, transakcije: 3)." Broje se i mekano obrisani budžeti i ciljevi štednje, jer
  red u bazi i dalje postoji.
- **Sistemske uloge** (`User`, `Admin` i `SystemAdmin`) se ne preimenuju i ne brišu, jer su prava u kodu vezana za njihove
  nazive. Administrator može dodati novu ulogu, urediti je i obrisati, ali ona nema prava dok ih kod ne uvede.
- Prva stranica bez pretrage i filtera (ono što puni dropdown) je keširana 10 minuta, a svaka izmjena preko
  API-ja odmah poništi keš tog šifarnika. Pretraga i `newestFirst=true` uvijek idu u bazu.

## Kartice

Korisnik (mobilna) radi samo sa svojim karticama, a tuđa kartica vraća 404, isto kao nepostojeća. Administrator
(desktop) vidi sve kartice, ručno mijenja status i dodaje sredstva. Cijeli tok je u `torvin.backend/Torvin.API/Torvin.API.http`.

| Ruta | Ko | Šta |
|---|---|---|
| `GET /cards` | korisnik | moje kartice, najnovija prva; filteri `cardStatusId`, `cardTypeId`, `currencyId`, `fts` (naziv, zadnje 4 cifre) |
| `GET /cards/{id}` | korisnik | detalji kartice |
| `GET /cards/{id}/movements` | korisnik | historija kartice, najnovija prva: transakcije i štednja zajedno; `fts` traži i po nazivu cilja |
| `POST /cards` | korisnik | nova kartica: tip, valuta, naziv, broj i datum isteka (`MM/GG`), status `Pending` |
| `POST /cards/{id}/verify` | korisnik | aktivacija kodom iz emaila |
| `POST /cards/{id}/resend-code` | korisnik | novi kod (najviše jednom u minuti) |
| `POST /cards/{id}/block`, `/unblock` | korisnik | blokiranje i deblokiranje |
| `POST /cards/{id}/report` | korisnik | prijava gubitka ili krađe (`Lost`, `Stolen`) uz napomenu |
| `POST /cards/{id}/default` | korisnik | primarna kartica, na koju stiže novac |
| `POST /cards/{id}/cancel` | korisnik | otkazivanje kartice na čekanju (`Pending` → `Closed`) |
| `POST /cards/{id}/move-balance` | korisnik | prenos na moju drugu aktivnu karticu iste valute (`toCardId`): s aktivne iznos (`amount`), a s izgubljene, ukradene ili istekle cijeli balans, bez iznosa |
| `GET /admin/cards` | admin | sve kartice; filteri statusa, tipa, valute, korisnika (`userId`), prijavljenih (`isReported`) i pretraga po vlasniku |
| `GET /admin/cards/{id}` | admin | detalji bilo koje kartice; historija statusa je u audit tragu (`entityType=Card`), a transakcije u `GET /admin/transactions?cardId=` |
| `PUT /admin/cards/{id}/status` | admin | ručna promjena statusa uz obavezan razlog |
| `POST /admin/cards/{id}/top-up` | admin | dopuna aktivne kartice (`amount`, obavezan `reason`), vraća transakciju tipa `TopUp` |

- **Dopuna je jedini ulaz novca u sistem.** Balans, transakcija "Dopuna" i audit zapis nastaju u jednoj DB transakciji, a
  vlasnik dobija jednu notifikaciju s razlogom. Kod dopune je vlasnik upisan i kao pošiljalac i kao primalac, bez kartice
  pošiljaoca, a u historiji, zbiru dana i izvodu je priliv. Ne ulazi u budžet, detekciju anomalija, poništenja ni promet na
  dashboardu, i ne može se poništiti.
- **Broj kartice se ne čuva.** Server provjerava 16 cifara, kontrolnu cifru (Luhn) i mrežu iz prvih cifara
  (Visa počinje s 4, Mastercard s 51–55 ili 2221–2720), a u bazi ostaju samo zadnje 4 cifre, mreža i datum
  isteka. CVV se ne traži. Platforma ne naplaćuje ništa s kartice; balans postoji samo unutar sistema.
- Datum isteka `08/29` znači da kartica važi do kraja avgusta 2029. Istekla kartica i datum dalje od 10 godina
  se odbijaju.
- Korisnik može imati najviše 5 kartica koje nisu prijavljene, istekle ni zatvorene, a ista kartica (mreža, zadnje 4
  cifre i istek) se ne može dodati dvaput. Valuta se bira pri dodavanju i ne mijenja se. Karticu na čekanju (npr.
  dodanu s pogrešnom valutom) vlasnik može otkazati: zatvara se, oslobađa mjesto, a istu karticu može ponovo dodati.
  Vlasnik ne zatvara aktivnu ni blokiranu karticu, jer na njoj može biti novca ili blokada administratora.
- Kod za aktivaciju važi 15 minuta, vezan je za tu karticu i ima najviše 5 pokušaja. Prva aktivirana kartica
  postaje podrazumijevana za primanje novca.
- **Prelazi statusa** su na jednom mjestu (`CardStateMachine`):

  | Iz | U | Ko |
  |---|---|---|
  | `Pending` | `Active` | korisnik, kodom iz emaila |
  | `Pending` | `Closed` | korisnik (otkazivanje) i admin (uz razlog) |
  | `Active` | `Blocked` | korisnik i admin |
  | `Blocked` | `Active` | korisnik (osim kad je blokirao admin) i admin |
  | `Blocked` | `Blocked` | admin preuzima blokadu koju je postavio korisnik |
  | `Active`, `Blocked` | `Lost`, `Stolen` | korisnik (osim kad je blokirao admin) i admin |
  | `Pending`, `Active`, `Blocked` | `Expired` | samo sistem (Worker), kad prođe datum isteka |
  | `Active`, `Blocked`, `Lost`, `Stolen`, `Expired` | `Closed` | samo admin, i samo uz balans 0 |

  Iz `Lost`, `Stolen`, `Expired` i `Closed` nema povratka, a nedozvoljen prelaz vraća 400 s razlogom ("Kartica prijavljena
  kao ukradena ne može se ponovo aktivirati.").
- **Istek kartice.** Kartica radi do kraja zadnjeg dana mjeseca isteka, po sarajevskom vremenu. Zakazivač Workera svaki dan
  u 00:05 (i odmah pri startu) za svaku isteklu karticu objavi poruku na red `card-expiry-due`, a consumer je prebaci u
  `Expired`: pauzira njene trajne naloge i vlasniku pošalje notifikaciju, sve u jednom snimanju. Balans vlasnik može
  prebaciti na svoju drugu karticu. Kartica koju je blokirao administrator ne ističe dok je on ne deblokira, jer bi vlasnik
  inače prebacivanjem balansa zaobišao blokadu. Primarna kartica ostaje primarna, kao i kad je blokirana, a uplate dok ne
  radi idu na drugu aktivnu karticu iste valute.
- **Prenos između svojih kartica** ide na drugu aktivnu karticu iste valute (pravilo je u `CardStateMachine`). S aktivne
  kartice vlasnik bira iznos, a s izgubljene, ukradene ili istekle prebacuje cijeli balans, pa novac na njoj nije zarobljen: ona
  ostaje u svom statusu s balansom 0 i admin je može zatvoriti. Transakcija je tipa "Prenos između mojih kartica", s istim
  knjiženjem kao prenos (jedna transakcija baze, audit, verzija reda kartice). Blokirana kartica se ne prebacuje, jer se
  može deblokirati. Odbija se: tuđa kartica, iznos preko balansa, iznos uz karticu s koje ide cijeli balans, ista kartica,
  ciljna koja nije aktivna ili je u drugoj valuti.
- Odgovor kartice ima `isBlockedByAdmin`: `true` kad je kartica blokirana, a posljednju blokadu je postavio
  administrator. Vlasnik je tada ne može sam deblokirati ni prijaviti (s prijavljene kartice bi prebacio balans i zaobišao
  blokadu), pa mobilna ta dugmad unaprijed onemogući. Admin je može deblokirati ili sam označiti kao izgubljenu. Oznaka se čita iz
  audit traga jednim upitom po stranici, i to samo za blokirane kartice. `isBlockedBySystemAdmin` kaže da je to bio administrator
  sistema, pa njen status ne mijenja ni običan administrator.
- Svaka promjena statusa ostaje u audit tragu (ko, kad, stari i novi status, razlog) i šalje poruku u red
  `card-status`, iz koje Worker pravi notifikaciju vlasniku (vidi Notifikacije).

## Transakcije

Korisnik (mobilna) šalje novac sa svoje aktivne kartice drugom korisniku i vidi svoju historiju. Tuđa transakcija
vraća 404. Cijeli tok je u `torvin.backend/Torvin.API/Torvin.API.http` (koraci 21–27).

| Ruta | Ko | Šta |
|---|---|---|
| `GET /recipients/search?fts=` | korisnik | primaoci po imenu, prezimenu, korisničkom imenu ili tačnom emailu; najmanje 3 znaka, najviše 10 rezultata |
| `POST /transactions` | korisnik | prenos: `fromCardId`, `toUserId`, `amount`, `note`, `transactionCategoryId` (opcionalno) |
| `GET /transactions` | korisnik | poslane i primljene, najnovije prve; filteri `dateFrom` (uključivo) i `dateTo` (isključivo) kao trenuci s zonom (`2026-12-03T23:00:00Z`), `transactionTypeId`, `transactionStatusId`, `cardId`, `amountFrom`, `amountTo`, `direction` (`Sent`, `Received`), `fts` (napomena, broj reference, druga strana) |
| `GET /transactions/{id}` | korisnik | detalji, iz pogleda pošiljaoca ili primaoca |

- **Valuta je valuta kartice pošiljaoca.** Nema konverzije: primalac mora imati aktivnu karticu u istoj valuti.
  Novac ide na njegovu podrazumijevanu karticu ako je aktivna i u toj valuti, inače na najstariju takvu karticu.
  Klijent nikad ne šalje ID tuđe kartice.
- **Provjere na serveru**, svaka s porukom ispod polja: kartica je moja i aktivna, primalac je drugi aktivan
  korisnik, iznos je između 0,01 i 100.000,00 s najviše dvije decimale (više decimala se odbija, ne zaokružuje),
  ima dovoljno sredstava, kategorija postoji. Blokiran račun ne može slati (403).
- **Sve ili ništa.** Skidanje s jedne kartice, dodavanje na drugu, zapis transakcije i audit zapis (stari i novi
  balans obje kartice) idu u jednoj transakciji baze. Ako bilo koji korak padne, ne ostaje ništa.
- **Dva istovremena prenosa** nad istom karticom ne mogu potrošiti isti balans: kartica ima verziju reda, pa drugi
  upis dobija poruku "Kartica je u međuvremenu promijenjena. Osvježite podatke i pokušajte ponovo.".
- Korisnik vidi broj reference (`TRV20261121004817`), a od tuđe kartice samo zadnje 4 cifre. Primalac ne vidi
  neuspjele prenose, jer se njemu ništa nije desilo.
- **Prenos između mojih kartica** je u historiji jednom. U historiji izvorne kartice je poslano, a ciljne primljeno; bez filtera kartice je poslano, a mobilna ga prikazuje
  bez predznaka, jer se ukupan balans ne mijenja.
- Poslije knjiženja API objavljuje događaj `TransactionCompleted` na fanout exchange `transaction-completed`.
  Svaki zainteresovani dio Workera ima svoj red vezan za njega. Prvi je `transaction-completed.notifications`
  (notifikacije, vidi dolje), a budžet i anomalije imaju
  `transaction-completed.budget` i `transaction-completed.anomalies`.

## Zahtjevi za novac

Korisnik (podnosilac) traži iznos od drugog korisnika (platioca). Platilac zahtjev prihvata ili odbija s razlogom, a
prihvaćen zahtjev plaća u posebnom koraku. Podnosilac može otkazati zahtjev dok nije plaćen ni odbijen, a isto može i administrator, uz razlog. Tuđi zahtjev
vraća 404. Tok je u `torvin.backend/Torvin.API/Torvin.API.http` (koraci 45–52).

| Ruta | Ko | Šta |
|---|---|---|
| `POST /money-requests` | podnosilac | `payerUserId`, `amount`, `currencyId`, `note` (opcionalno, do 200 znakova) |
| `GET /money-requests` | učesnik | poslani i primljeni, najnoviji prvi; filteri `direction` (`Sent` = moji zahtjevi, `Received` = traže od mene), `status`, `dateFrom`–`dateTo` (kao u historiji transakcija), `fts` (poruka, ime druge strane) |
| `GET /money-requests/{id}` | učesnik | detalji iz pogleda prijavljenog, s razlogom odbijanja i transakcijom plaćanja |
| `POST /money-requests/{id}/accept` | platilac | `Pending` → `Accepted` |
| `POST /money-requests/{id}/reject` | platilac | `Pending` → `Rejected`, `reason` obavezan (5–200 znakova) |
| `POST /money-requests/{id}/cancel` | podnosilac | `Pending` ili `Accepted` → `Cancelled` |
| `POST /money-requests/{id}/pay` | platilac | `Accepted` → `Paid`: `fromCardId`, odgovor 201 je nova transakcija |

- **Stanja i prelazi su na jednom mjestu** (`MoneyRequestStateMachine`): tabela dozvoljenih prelaza po strani i
  poruka zašto prelaz nije moguć ("Prihvaćen zahtjev se više ne može odbiti.", "Zahtjev se prvo mora prihvatiti.").
  Plaćen, odbijen i otkazan zahtjev se više ne mijenjaju. Plaćen zahtjev se vraća samo kroz poništenje transakcije.
- **Plaćanje je poseban korak**, pa prihvaćen zahtjev znači "platit ću". Zahtjev nema rok: prihvaćen a neplaćen
  zahtjev podnosilac može otkazati.
- **Pravila pri slanju:** ne sebi, iznos kao kod prenosa, platilac je drugi aktivan korisnik (ista poruka za
  nepostojeći ili blokiran račun), podnosilac ima aktivnu karticu u valuti zahtjeva (na nju stiže novac) i najviše
  jedan otvoren zahtjev (na čekanju ili prihvaćen) prema istoj osobi. Posljednje čuva i jedinstveni indeks u bazi,
  pa ni dva istovremena slanja ne prave duplikat. Blokiran račun ne može slati, prihvatati, odbijati, otkazivati ni
  plaćati zahtjeve (403).
- **Plaćanje je prenos** s platiočeve aktivne kartice u valuti zahtjeva na karticu podnosioca koju bira server (isto
  pravilo kao kod prenosa). Prenos, prelaz u `Paid`, veza na transakciju i audit idu u jednoj transakciji baze: bez
  dovoljno sredstava ne mijenja se ništa i zahtjev ostaje prihvaćen. Obje strane dobijaju obavijest o prenosu.
- **Druga strana dobija notifikaciju** za novi, prihvaćen, odbijen (s razlogom) i otkazan zahtjev: API poslije
  snimanja objavi `MoneyRequestStatusChanged` na red `money-request-status`, a Worker upiše notifikaciju (vidi dolje).
- **Dvije akcije nad istim zahtjevom u isto vrijeme** (dva plaćanja s različitih kartica, plaćanje i otkazivanje):
  status zahtjeva je kontrolna vrijednost pri upisu, pa druga akcija dobija "Zahtjev je u međuvremenu promijenjen.
  Osvježite podatke i pokušajte ponovo." umjesto dvostrukog plaćanja.

## Poništenja

Pošiljalac traži poništenje svoje transakcije i navodi razlog, a administrator ga na desktopu odobrava ili odbija.
Knjižena transakcija se nikad ne briše ni ne otkazuje: novac se vraća novom, korektivnom transakcijom. Tuđi zahtjev
vraća 404. Tok je u `torvin.backend/Torvin.API/Torvin.API.http` (koraci 53–64).

| Ruta | Ko | Šta |
|---|---|---|
| `POST /transactions/{id}/reversal-requests` | pošiljalac | `reason` obavezan (10–500 znakova), odgovor 201 je zahtjev `Pending` |
| `GET /reversal-requests` | korisnik | moji zahtjevi, najnoviji prvi; filteri `status`, `transactionId` (status poništenja u detaljima transakcije), `dateFrom`–`dateTo` (kao u historiji transakcija), `fts` (broj reference, razlog) |
| `POST /reversal-requests/{id}/cancel` | pošiljalac | `Pending` → `Cancelled` |
| `GET /admin/reversal-requests` | admin | svi zahtjevi; filteri kao gore, plus `userId` (podnosilac), a `fts` traži i po imenu podnosioca |
| `GET /admin/reversal-requests/{id}` | admin | detalj za master-details: zahtjev, originalna transakcija s obje strane, korektivna transakcija i ko je odlučio |
| `POST /admin/reversal-requests/{id}/approve` | admin | `Pending` → `Approved`: korektivna transakcija i povrat balansa; odgovor je osvježen detalj |
| `POST /admin/reversal-requests/{id}/reject` | admin | `Pending` → `Rejected`, `reason` obavezan (5–500 znakova); odgovor je osvježen detalj |

- **Stanja i prelazi su na jednom mjestu** (`ReversalRequestStateMachine`): odobrava i odbija samo admin, otkazuje
  samo podnosilac, i to samo dok zahtjev čeka. Odobren, odbijen i otkazan zahtjev se više ne mijenjaju.
- **Šta se može poništiti:** prenos drugom korisniku ili plaćen zahtjev za novac, uspješan i najviše 30 dana star.
  Ne mogu se poništiti prenos između mojih kartica, korektivna transakcija i trajni nalog. Primalac ne može tražiti
  poništenje (400). Transakcija ima najviše jedan zahtjev koji nije otkazan: odbijen je konačan, a poslije otkazanog
  može se poslati novi. To čuva i jedinstveni indeks u bazi, pa ni dva istovremena zahtjeva ne prave duplikat.
- **Odobravanje je sve ili ništa.** Korektivna transakcija (tip `Correction`, s vezom na original) skida iznos s
  kartice primaoca i vraća ga na karticu pošiljaoca, original prelazi u `Reversed`, a zahtjev u `Approved`, sve u
  jednoj transakciji baze. Ako primalac više nema dovoljno sredstava ili je jedna od kartica zatvorena, ne mijenja se
  ništa, admin dobija poruku ("Primalac nema dovoljno sredstava na kartici •••• 4181 za povrat."), a zahtjev čeka
  dalje i može se odbiti. Izgubljena ili ukradena kartica prima povrat, a vlasnik ga prebaci na drugu karticu.
- Korektivna transakcija se vidi u historiji obje strane ("Povrat za TRV..."), ali ne objavljuje
  `TransactionCompleted`: nije nova uplata, pa ne pravi obavijest o prenosu, a budžet je ne broji kao trošak.
- **Odluka obavještava obje strane.** Poslije snimanja API objavi `ReversalDecided` na red `reversal-decided`, a
  Worker upiše notifikacije (vidi dolje). Podnosilac dobija i email s odlukom i obrazloženjem (red `email`).
  Otkazivanje ne šalje ništa, jer nema druge strane. Ako red ne radi, odluka je već snimljena i admin dobija normalan
  odgovor, a greška ostaje u logu.
- **Dvije odluke o istom zahtjevu u isto vrijeme** (dva admina, ili odobravanje dok korisnik otkazuje): status
  zahtjeva je kontrolna vrijednost pri upisu, pa druga akcija dobija "Zahtjev je u međuvremenu promijenjen. Osvježite
  podatke i pokušajte ponovo." umjesto dvostrukog povrata. Blokiran račun ne može tražiti ni otkazivati (403).

## Trajni nalozi

Korisnik zakazuje jednokratni budući ili ponavljajući (dnevni, sedmični, mjesečni) prenos drugom korisniku. API ga
zakazuje, a izvršava ga Worker u 08:00 po sarajevskom vremenu.

| Ruta | Ko | Šta |
|---|---|---|
| `GET /standing-orders`, `GET /standing-orders/{id}` | korisnik | moji nalozi; filteri `status`, `frequency` |
| `POST /standing-orders`, `PUT /standing-orders/{id}` | korisnik | kreiranje i izmjena (primalac se ne mijenja) |
| `POST /standing-orders/{id}/pause`, `/resume`, `/cancel` | korisnik | pauza, nastavak, otkazivanje |
| `GET /standing-orders/{id}/executions` | korisnik | historija pokušaja; filter `status` (`Succeeded`, `Failed`), `fts` po razlogu neuspjeha |
| `GET /admin/standing-orders`, `/{id}`, `/{id}/executions` | admin | pregled naloga i pokušaja (isti filteri pokušaja) |
| `POST /admin/standing-orders/{id}/cancel` | admin | otkazivanje aktivnog ili pauziranog naloga uz obavezan `reason`; vlasnik dobija notifikaciju s razlogom |

- **Izvršenje ide preko reda.** Zakazivač u Workeru svakih `STANDING_ORDER_INTERVAL_SECONDS` sekundi (npr. 60) nađe
  dospjele aktivne naloge i za svaki objavi poruku `StandingOrderDue` na red `standing-order-due`. Consumer u Workeru
  izvršava nalog, pa izvršenje ima iste ponovne pokušaje (1, 2, 4, 8 s) i red neisporučenih kao ostale poruke. Nalog
  čija je poruka završila u `standing-order-due.dlq` ostaje dospio, pa ga zakazivač u sljedećem krugu objavi ponovo:
  ovdje red neisporučenih služi za dijagnozu, a ne kao zadnja stanica.
- **Jedan nalog je jedna transakcija baze:** pokušaj, prenos (tip `StandingOrder`, iste provjere kao ručni prenos),
  sljedeći termin ili kraj naloga, audit zapis i notifikacija vlasniku. Pad jednog naloga ne utiče na ostale.
- **Nikad dvaput isti termin.** Izvršenje prvo "preuzme" nalog jednim uslovnim `UPDATE`-om (nalog aktivan i termin
  jednak onom iz poruke). Drugi Worker ili ista poruka dvaput u isto vrijeme čekaju zaključan red i onda ne nađu ništa.
  Izmjena, pauza ili otkazivanje naloga koje je korisnik pokrenuo baš dok Worker plaća termin dobija poruku "Nalog je u
  međuvremenu promijenjen", jer su status i termin naloga concurrency tokeni.
- **Neuspjeh** (nedovoljno sredstava, kartica nije aktivna, primalac ne može primiti) se zapisuje s razlogom i ne
  mijenja balans. Isti termin se pokušava još dvaput, sat jedan poslije drugog, a poslije trećeg neuspjeha nalog
  prelazi u `Failed`. Kad dođe sljedeći termin niza (računat od dana zadnjeg pokušaja), broji se iznova.
- **Termini:** mjesečni nalog za 31. ide na 28./29. februar i 30. april i vraća se na 31. Sljedeći termin je najranije
  sutra, pa i poslije dužeg prekida Workera nalog plati jednom, a propušteni termini se ne nadoknađuju.
- Vlasnik dobija notifikaciju o svakom ishodu, a primalac "Primljena uplata". Plaćanje naloga se ne može poništiti,
  jer nalog vlasnik može pauzirati ili otkazati.

## Štednja

Korisnik pravi ciljeve štednje (naziv, ciljani iznos, opcionalni rok, valuta) i na njih uplaćuje sa svoje kartice ili
povlači nazad. Tuđi cilj vraća 404. Tok je u `torvin.backend/Torvin.API/Torvin.API.http` (koraci 76–80).

| Ruta | Šta |
|---|---|
| `GET /savings-goals`, `GET /savings-goals/{id}` | moji ciljevi, najnoviji prvi; filteri `achieved` (`true` dostignuti, `false` aktivni) i `fts` (naziv) |
| `POST /savings-goals`, `PUT /savings-goals/{id}` | kreiranje (`name`, `targetAmount`, `currencyId`, `deadline`) i izmjena (valuta se ne mijenja) |
| `DELETE /savings-goals/{id}` | brisanje praznog cilja (204); cilj s novcem vraća 400 "Prvo povucite 1.240,00 BAM s cilja." |
| `POST /savings-goals/{id}/deposit`, `/withdraw` | uplata s kartice i povlačenje na karticu (`cardId`, `amount`) |
| `GET /savings-goals/{id}/movements` | historija uplata i povlačenja; filter `type` (`Deposit`, `Withdrawal`), `fts` po kartici |

- **Napredak računa server:** `currentAmount`, `remainingAmount`, `percent` (cijeli broj zaokružen nadolje i najviše
  100, pa 99,99 % piše 99 dok cilj nije dostignut) i `daysLeft` (null bez roka, negativno kad je rok prošao).
- **Sve ili ništa.** Pokret, balans kartice, stanje cilja i audit zapis (stari i novi balans kartice i stanje cilja)
  idu u jednoj transakciji baze. Kartica mora biti moja, aktivna i u valuti cilja, a povlačenje ne može preći stanje cilja.
- **Istovremenost:** kartica i cilj imaju verziju reda (`RowVersion`). Dvije uplate s iste kartice, dvije uplate na isti
  cilj ili brisanje cilja usred uplate: drugi upis dobija "Cilj je u međuvremenu promijenjen. Osvježite podatke i
  pokušajte ponovo.", pa novac ne može ostati na obrisanom cilju.
- Uplata nije prenos drugom korisniku: novac ostaje korisnikov, pa ne ulazi u historiju transakcija ni u budžet.
- **Dostizanje cilja:** kad stanje prvi put dođe do cilja (uplatom ili smanjenjem cilja), API postavi `achievedAt` i
  poslije commita objavi `SavingsGoalReached` na red `savings-goal-reached`. Kasnije povlačenje ne briše `achievedAt`,
  pa nema druge obavijesti. Brisanje je meko, pa historija kretanja ostaje u bazi.

## Kategorije i mjesečni budžet

Korisnik svojim troškovima dodjeljuje kategoriju i postavlja mjesečni limit po kategoriji. Server računa potrošnju, a
Worker upozorava kad se limit približi ili pređe. Tok je u `torvin.backend/Torvin.API/Torvin.API.http` (koraci 81–84).

| Ruta | Šta |
|---|---|
| `PUT /transactions/{id}/category` | kategorija moje poslane transakcije (`transactionCategoryId`, null je uklanja); primalac dobija 403 |
| `GET /budgets?month=2026-05` | budžeti mjeseca (bez `month` tekući): limit, potrošeno, preostalo, procenat i stanje `Ok`/`Near`/`Over` |
| `GET /budgets/{id}` | jedan moj budžet, za izmjenu |
| `POST /budgets`, `PUT /budgets/{id}`, `DELETE /budgets/{id}` | budžet za kategoriju, valutu i mjesec (jedan po kategoriji i mjesecu), izmjena limita, meko brisanje |

- **Potrošnja** su moje uspješne (`Completed`) transakcije drugom korisniku (prenos, plaćen zahtjev, trajni nalog) u
  kategoriji, valuti budžeta i kalendarskom mjesecu po sarajevskom vremenu. Prenos između mojih kartica, korekcija i
  uplata na štednju nisu trošak, a poništen prenos ispada sam. Potrošnja se ne čuva, nego se za cijelu stranicu računa
  jednim `GroupBy` upitom, pa nikad ne kasni.
- **Stanje:** `Near` od 80 % limita (konstanta `BudgetMath.NearPercent`), `Over` kad potrošnja pređe limit. Procenat je
  zaokružen nadolje i može preći 100.
- **Upozorenja šalje Worker** iz reda `transaction-completed.budget` (svaka knjižena transakcija) i
  `transaction-categorized` (kategorija dodijeljena kasnije, jer plaćanje zahtjeva i trajni nalog nastaju bez nje).
  Upozorenje ide samo pri prvom prelazu u `Near` i u `Over` u mjesecu: budžet pamti razinu (`WarnedState`), pa ni
  sljedeća transakcija ni ponovljena poruka ne prave novo. Nov limit briše zapamćenu razinu, a novi mjesec je nov budžet.

## Detekcija anomalija

Worker za svaki prenos i plaćen zahtjev za novac računa skor anomalije iz korisnikovog uobičajenog obrasca (red
`transaction-completed.anomalies`). Iznad praga pošiljalac dobija notifikaciju, a admin vidi sve ocijenjene transakcije.
Kartica se ne blokira automatski. Algoritam (formula, signali, težine, prag i primjer iz seeda) je u
`recommender-dokumentacija.md` u rootu repoa.

| Ruta | Ko | Šta |
|---|---|---|
| `GET /admin/anomalies` | admin | ocijenjene transakcije, najviši skor prvi, s doprinosom svakog signala; podrazumijevano samo anomalije (`isAnomaly=false` vraća sve), filteri `reviewed` (pregledane ili one koje čekaju), `minScore`, `userId`, `dateFrom`, `dateTo`, `fts` |
| `POST /admin/anomalies/{id}/review` | admin | ishod pregleda označene transakcije: `outcome` (`Cleared` "U redu" ili `Suspicious` "Sumnjivo") i `note` (5–500 znakova, za sumnjivu obavezna) |

- **Četiri signala** (svaki od 0 do 1): iznos prema korisnikovom prosjeku i devijaciji, broj troškova u zadnjem satu prema
  dnevnom prosjeku, sat u kojem korisnik rijetko šalje i prvi novac tom primaocu. Obrazac su troškovi iz zadnjih 90 dana,
  pročitani jednim upitom s agregatima u bazi. Uz manje od 5 troškova (nov korisnik) računaju se samo iznos prema pragu od
  1.000 i učestalost.
- **Skor** je ponderisani prosjek signala, a težine i prag su u `.env` (`ANOMALY_WEIGHT_*`, `ANOMALY_THRESHOLD`). Čuva se i
  doprinos svakog signala, pa se vidi zašto je transakcija označena.
- Seed za svoje transakcije računa anomalije istim detektorom: pet noćnih prenosa korisniku Harunu Zukiću (1.200–2.500 BAM)
  su označeni, a obične transakcije nisu. Dvije su već pregledane, s oba ishoda, a tri čekaju.
- **Pregled:** ishod je konačan, ostaje u audit tragu i ne mijenja skor. Sumnjiva transakcija ne blokira karticu sama, nego
  desktop nudi "Otvori karticu pošiljaoca". Kad dva admina pregledaju istu transakciju, važi prvi ishod.

## Omiljeni primaoci i QR kod

Korisnik čuva primaoce kojima često šalje novac, a QR kodom drugima daje svoju karticu za primanje. Tok je u
`torvin.backend/Torvin.API/Torvin.API.http` (koraci 28–34).

| Ruta | Ko | Šta |
|---|---|---|
| `GET /favorite-recipients` | korisnik | moji omiljeni primaoci, po prezimenu; `fts` (nadimak, ime, prezime, korisničko ime) |
| `POST /favorite-recipients` | korisnik | novi omiljeni: `recipientUserId` (iz pretrage ili QR koda), `nickname` (do 50 znakova) |
| `PUT /favorite-recipients/{id}` | korisnik | novi nadimak |
| `DELETE /favorite-recipients/{id}` | korisnik | uklanjanje (meko brisanje, primalac se kasnije može ponovo dodati) |
| `GET /cards/{id}/receive-code?amount=` | korisnik | kod za QR na moju aktivnu karticu, opcionalno s predloženim iznosom |
| `POST /recipients/resolve-code` | korisnik | skeniran kod → ime primaoca, maskirana kartica, valuta i iznos |

- **Jedan primalac jednom.** Isti primalac ne može dvaput biti među omiljenim ("Primalac je već među omiljenim.").
  Provjera je u servisu, a dva istovremena dodavanja zaustavlja unique indeks u bazi. Omiljeni može biti samo
  korisnik kojem se može poslati novac (aktivan, potvrđen, s aktivnom karticom), i nikad sam korisnik.
- **Poznato ograničenje (svjesna odluka):** omiljeni se dodaje po `recipientUserId`, pa prijavljen korisnik koji
  redom proba ID-eve može saznati ime, prezime i korisničko ime aktivnih korisnika. Email i balans se nikad ne
  vraćaju. Kao u aplikacijama za prenos novca s pretragom po korisničkom imenu, ime primaoca je vidljivo
  prijavljenim korisnicima.
- **Kod je potpisan, ne tajan.** Oblik je `torvin:v1:<podaci>.<potpis>`. Podaci (kartica, iznos, rok) su potpisani
  HMAC-SHA256 ključem `RECEIVE_CODE_KEY` iz `.env`, pa izmijenjen ili tuđim ključem napravljen kod daje "QR kod nije
  ispravan.". Kod važi 15 minuta ("QR kod je istekao. Zatražite novi od primaoca.").
- Pri razrješavanju server ponovo provjeri karticu i primaoca, pa kod blokirane kartice ili blokiranog računa više
  ne radi. Pošiljalac vidi samo zadnje 4 cifre kartice. Prenos zatim ide kao i svaki drugi, na `toUserId`: novac
  ide na primaočevu karticu u valuti pošiljaoca.

## Početna (mobilna)

Glavni dio Početne dolazi jednim pozivom, a novosti i brojevi u "Uslugama" (zahtjevi, nalozi) svojim. Korak 35 u `torvin.backend/Torvin.API/Torvin.API.http`.

| Ruta | Ko | Šta |
|---|---|---|
| `GET /dashboard` | korisnik | ukupan balans po valuti, otvorene kartice, zadnjih 5 transakcija, najbliži cilj štednje (`topSavingsGoal`) i budžet mjeseca (`monthBudget`) |

- **Ukupan balans je zbir svih mojih kartica, po valuti.** Konverzije nema, pa BAM, EUR i USD imaju svaki svoj red.
  Ulaze i izgubljene i ukradene kartice, jer novac na njima ostaje korisnikov (zatvorena kartica ima balans 0).
  Zbir računa baza jednim grupisanim upitom. Valuta podrazumijevane kartice je prva.
- **Kartice** su otvorene (na čekanju, aktivne i blokirane), podrazumijevana prva pa najnovije, najviše 5.
  Ostale su na `GET /cards`.
- **Transakcije** su zadnjih 5 iz moje historije, iz mog pogleda (poslana ili primljena), kao na `GET /transactions`.

## Notifikacije

Notifikacije pravi Worker iz događaja koje objavi API, i upisuje ih u tabelu `Notifications` (nepročitane). Korisnik
ih čita kroz API, a mobilna broj nepročitanih osvježava sama (polling). Tuđa notifikacija vraća 404, a admin nema
notifikacija (403). Tok je u `torvin.backend/Torvin.API/Torvin.API.http` (koraci 65–69).

| Ruta | Šta |
|---|---|
| `GET /notifications` | moje notifikacije, najnovije prve; filter `unreadOnly=true`, `fts` po naslovu i tekstu |
| `GET /notifications/unread-count` | `{ "count": n }` za badge, jedan `COUNT` po indeksu `(UserId, IsRead)` |
| `POST /notifications/{id}/read` | označi pročitanom; već pročitana ostaje s vremenom prvog čitanja, odgovor je notifikacija |
| `POST /notifications/read-all` | sve moje nepročitane jednim `UPDATE`-om nad bazom (204) |

- Kad polling nađe novu notifikaciju, mobilna ponovo učita i kartice, transakcije, zahtjeve, naloge, štednju i budžet, jer je
  Worker, administrator ili drugi korisnik upravo promijenio neki od njih.
- **Polling umjesto SignalR-a:** upute dozvoljavaju oba, a polling ne traži poseban hub ni njegovu autorizaciju.
  Mobilna pita za broj odmah i onda svakih 30 sekundi dok je aplikacija na ekranu. U pozadini ne pita ništa, a kad se
  aplikacija vrati, broj se odmah osvježi. Greška mreže ostavlja zadnji broj, a sljedeći krug pokuša ponovo.
- Čitanje nije promjena novca ni statusa procesa, pa ne ostavlja audit zapis.

Šta pravi notifikacije:

| Događaj (red) | Ko dobija | Primjer |
|---|---|---|
| `TransactionCompleted` (`transaction-completed.notifications`) | primalac (i plaćanja trajnog naloga) | "Primili ste 1.245,00 BAM na karticu •••• 8241. Pošiljalac: Emir Kovačević." |
| | pošiljalac (potvrda; kod trajnog naloga ne, jer ga obavještava izvršenje) | "Poslali ste 1.245,00 BAM s kartice •••• 3020. Primalac: Tarik Begić." |
| | vlasnik, kod prenosa između svojih kartica (jedna poruka) | "Prebačeno 120,00 BAM s kartice •••• 1111 na karticu •••• 2222." |
| `CardExpiryDue` (`card-expiry-due`) | vlasnik, kad kartici prođe datum isteka | "Kartica •••• 4821 je istekla i više se ne može koristiti. Trajni nalozi s ove kartice su pauzirani. Balans od 45,00 BAM možete prebaciti na svoju drugu aktivnu karticu." |
| `CardStatusChanged` (`card-status`) | vlasnik, kad je kartica blokirana, izgubljena ili ukradena | "Kartica •••• 4821 je blokirana." |
| | vlasnik, za svaku promjenu koju uradi administrator (s razlogom) | "Administrator je promijenio status kartice •••• 4821 u "Zatvorena". Razlog: …" |
| `MoneyRequestStatusChanged` (`money-request-status`) | platilac, za novi zahtjev | "Traži se 30,00 BAM: Poklon za Ajlu. Podnosilac: Selma Delić." |
| | podnosilac, kad platilac prihvati | "Vaš zahtjev za 25,00 BAM je prihvaćen. Platilac: Emir Kovačević." |
| | podnosilac, kad platilac odbije (s razlogom) | "Vaš zahtjev za 200,00 BAM je odbijen. Platilac: Emir Kovačević. Razlog: …" |
| | platilac, kad podnosilac otkaže | "Zahtjev za 15,00 BAM je otkazan. Podnosilac: Kenan Ibrahimović." |
| | obje strane, kad otkaže administrator | "Administrator je otkazao zahtjev za 15,00 BAM. Platilac: Amina Hodžić. Razlog: Prijava prevare" |
| `StandingOrderDue` (`standing-order-due`) | vlasnik naloga, uspjeh | "Plaćeno 50,00 BAM s kartice •••• 3020. Primalac: Tarik Begić." |
| | vlasnik naloga, neuspjeh s razlogom | "Plaćanje 50,00 BAM nije izvršeno. Nedovoljno sredstava na kartici •••• 3020. Novi pokušaj je za sat. Primalac: Tarik Begić." |
| `TransactionCompleted` (`transaction-completed.budget`) i `TransactionCategorized` (`transaction-categorized`) | vlasnik budžeta, pri prvom prelazu u blizu i preko limita | "Potrošili ste 82 % budžeta za kategoriju Hrana (05/2026): 410,00 BAM od 500,00 BAM." |
| `TransactionCompleted` (`transaction-completed.anomalies`) | pošiljalac, kad je transakcija anomalija | "Neuobičajena transakcija: 2.500,00 BAM novom primaocu (Harun Zukić) u 03:09. Ako niste vi, blokirajte karticu." |
| `StandingOrderCancelled` (`standing-order-cancelled`) | vlasnik naloga, kad otkaže administrator | "Administrator je otkazao trajni nalog za 50,00 BAM. Primalac: Tarik Begić. Razlog: Prijava prevare" |
| `SavingsGoalReached` (`savings-goal-reached`) | vlasnik, kad cilj prvi put dostigne iznos | "Cilj "Auto" je dostignut: 8.000,00 BAM." |
| `NewsPublished` (`news-published`) | svaki aktivan korisnik s potvrđenim emailom, kad obavijesti dođe vrijeme objave | "Nova obavijest: Planirano održavanje" |
| `ReversalDecided` (`reversal-decided`) | podnosilac, kad admin odobri | "Transakcija TRV20261113107692 je poništena i 148,36 BAM je vraćeno na vašu karticu." |
| | primalac originala, kad admin odobri | "Administrator je poništio transakciju TRV20261113107692. Sa kartice •••• 8241 skinuto je 148,36 BAM." |
| | podnosilac, kad admin odbije (s obrazloženjem) | "Zahtjev za poništenje transakcije TRV20261121377890 je odbijen. Razlog: …" |

- Aktivacija i deblokiranje koje uradi sam vlasnik ne prave notifikaciju. Kod zahtjeva za novac notifikaciju dobija
  druga strana, ne onaj ko je akciju uradio. Plaćen zahtjev je prenos, pa obje strane dobijaju obavijest o prenosu.
  Korektivna transakcija poništenja ne pravi obavijest o prenosu, jer obje strane obavještava odluka.
- **Ista poruka ne pravi dvije notifikacije.** Svaka notifikacija pamti Id poruke iz koje je nastala, a jedinstveni
  indeks `(SourceMessageId, UserId)` to čuva i kad se ista poruka obrađuje dvaput u isto vrijeme (npr. poslije
  restarta Workera RabbitMQ ponovo isporuči nepotvrđenu poruku).
- Svaka poruka se obrađuje u svom scope-u baze. Prolazna greška (npr. baza još nije spremna) se ponavlja poslije 1,
  2, 4 i 8 sekundi, a onda poruka ide u `*.dlq`. Neispravna poruka ili nepostojeća transakcija ili kartica idu u
  `*.dlq` odmah, kao i odluka o poništenju koja nije odobravanje ni odbijanje, ili odbijanje bez obrazloženja. Poruka
  se potvrđuje tek kad je notifikacija upisana.
- Svi consumeri Workera (`email`, `card-status`, `card-expiry-due`, `money-request-status`, `reversal-decided`, `transaction-completed.notifications`, `standing-order-due`, `standing-order-cancelled`, `savings-goal-reached`, `news-published`, `transaction-completed.budget`, `transaction-categorized`, `transaction-completed.anomalies`) dijele jednu konekciju
  prema RabbitMQ-u, a svaki ima svoj kanal i obrađuje jednu poruku odjednom.

## Audit trag

Svaka ključna akcija ostavlja zapis: ko ju je uradio, šta, kad, nad kojim zapisom, stara i nova vrijednost i opis
ili razlog. Zapis se snima u istoj transakciji baze kao sama akcija, pa neuspjela akcija ne ostavlja trag. Bilježe se registracija, nova
kartica, zahtjev za novac, trajni nalog i cilj štednje, promjene statusa kartice (vlasnik i admin, blokiranje ima svoju akciju), svaki knjiženi prenos, s
balansima obje kartice prije i poslije, svaki prelaz zahtjeva za novac (razlog odbijanja ili otkazivanja je u novoj vrijednosti) i
zahtjeva za poništenje: podnošenje i otkazivanje (korisnik), odobravanje i odbijanje (admin, obrazloženje je u novoj
vrijednosti). Knjiženje korektivne transakcije ima admina kao aktera. Bilježe se i izmjene i statusi trajnih naloga, uplate i povlačenja
štednje, blokiranje i aktivacija korisnika, te upravljanje administratorima. Trag ostavljaju i administratorske izmjene šifarnika i
obavijesti, i promjene vlastitog računa: profil, slika i lozinka (bez ijedne vrijednosti). Tekst i slika obavijesti se ne upisuju, samo
da su promijenjeni. Snimanje bez ijedne izmjene ne ostavlja zapis. Budžet, omiljeni primaoci, čitanje obavijesti i razgovor s asistentom
se ne bilježe, jer su lične postavke koje ne mijenjaju novac ni prava.

| Ruta | Ko | Šta |
|---|---|---|
| `GET /admin/audit-logs` | admin | trag od najnovijeg; filteri `action`, `actorUserId`, `entityType`, `entityId`, period `dateFrom`–`dateTo` i `fts` (opis, ime aktera) |

- Stara i nova vrijednost su JSON samo s poljima koja je akcija promijenila (npr. `{"Status":"Blocked"}`). Lozinke,
  kodovi, tokeni i broj kartice tu nikad ne ulaze.
- Zapis nosi i `correlationId` zahtjeva (header `X-Correlation-Id`). Isti ID API stavlja u svaki log zapis tog
  zahtjeva (npr. grešku), pa se zapis traga i log mogu povezati.
- Period radi kao u historiji transakcija: početak prvog dana uključivo, početak dana poslije zadnjeg isključivo, s
  vremenskom zonom.

## Administracija

Rute desktop aplikacije, za role `Admin` i `SystemAdmin` (korisnik dobija 403).

| Ruta | Šta |
|---|---|
| `GET /admin/dashboard?range=Today\|Last7Days\|Last30Days` | KPI (korisnici, aktivne i blokirane kartice, transakcije danas i ukupno), promet perioda i prethodnog perioda iste dužine, volumen po danu za grafikon, posljednje transakcije i "Čeka na obradu" (poništenja, neverifikovani korisnici, prijavljene kartice); podrazumijevano `Last30Days` |
| `GET /admin/users` | korisnici (bez admina); filter `status` (`Active`, `Blocked`, `Unverified`), `fts` po imenu, prezimenu, korisničkom imenu i emailu |
| `GET /admin/users/{id}` | detalj: profil s posljednjom prijavom, balans po valuti, kartice i zadnjih 5 transakcija |
| `POST /admin/users/{id}/block` | blokiranje uz `reason` (5–200 znakova); odgovor je osvježen detalj |
| `POST /admin/users/{id}/activate` | ponovna aktivacija; odgovor je osvježen detalj |
| `GET /admin/transactions`, `/{id}` | sve transakcije s obje strane; filteri `dateFrom`–`dateTo`, `transactionTypeId`, `transactionStatusId`, `userId` i `cardId` (bilo koja strana), `amountFrom`–`amountTo`, `fts`; `anomalyScore` kad je transakcija anomalija |
| `GET /admin/money-requests`, `/{id}` | nadzor zahtjeva za novac; filteri `status`, period, `userId` (podnosilac ili platilac), `fts` |
| `POST /admin/money-requests/{id}/cancel` | otkazivanje zahtjeva na čekanju ili prihvaćenog uz obavezan `reason`; notifikaciju s razlogom dobijaju obje strane |

- **Promet je samo u BAM.** Kursa nema, pa se valute ne sabiraju. Promet ostalih valuta stoji kao napomena
  (`otherCurrencyTurnover`). Promet su uspješne transakcije; poništena (`Reversed`), neuspjela,
  dopuna i prenos između svojih kartica se ne broje.
- Dani dashboarda su lokalni (Europe/Sarajevo). Baza grupiše promet po satu u UTC-u, a server ga slaže u lokalne dane,
  pa je dan tačan i kad se mijenja ljetno vrijeme. Promjenu u procentima računa desktop iz sadašnje i prethodne vrijednosti.
- **Blokiranje** u jednoj transakciji: račun postaje neaktivan (uslovni upis, pa dvije istovremene blokade ne prolaze
  obje), aktivne kartice i one koje je korisnik sam blokirao postaju blokirane od strane admina, nalozi s njih se pauziraju, i sve ide u audit trag
  (`UserDeactivated`, `CardBlocked`). Korisnik dobija email s razlogom. Admin račun (ni vlastiti) se ne blokira.
- **Aktivacija** vraća pristup i šalje email, ali ne vraća kartice: ne zna se koje je admin blokirao ranije, pa ih
  vraća ručno (`PUT /admin/cards/{id}/status`). Korisnik ih ne može sam deblokirati ni prijaviti.
- Status korisnika nije kolona: `Blocked` je račun koji nije aktivan, `Unverified` aktivan bez potvrđenog emaila.

### Administratori

Upravljanje administratorima je samo za administratora sistema (`SystemAdmin`); administrator i korisnik dobijaju 403.

| Ruta | Šta |
|---|---|
| `GET /system/administrators` | administratori, zadnji dodan prvi; filter `isActive`, `fts` po imenu, korisničkom imenu i emailu |
| `POST /system/administrators` | novi administrator: `firstName`, `lastName`, `username`, `email`; odgovor (201) jedini put sadrži privremenu lozinku |
| `POST /system/administrators/{id}/password` | nova privremena lozinka; stara i svi tokeni odmah prestaju važiti |
| `POST /system/administrators/{id}/deactivate` | deaktivacija uz `reason` (5–200 znakova) |
| `POST /system/administrators/{id}/activate` | ponovna aktivacija |

- **Privremenu lozinku** pravi server (`RandomNumberGenerator`, 16 znakova). U bazi je samo hash, a u email, log i audit ne ide:
  administrator sistema je prepiše ili kopira dok je dijalog otvoren i preda je lično. Email javlja samo da je račun otvoren.
- **Odluke administratora sistema običan administrator ne mijenja** (403 s razlogom, a na desktopu je dugme onemogućeno): karticu
  koju je on blokirao, korisnika kojeg je on blokirao i obavijest koju je on objavio. Obrnuto smije. Uz njegovo ime svuda stoji zvjezdica.
- Račun administratora sistema se ne mijenja ni preko ovih ruta i ne može se dodati kroz aplikaciju.
- Administratori se ne brišu, nego deaktiviraju, da audit trag zadrži ko je šta uradio.

### Obavijesti (News)

| Ruta | Ko | Šta |
|---|---|---|
| `GET /admin/news`, `/{id}` | admin | sve obavijesti, zadnja dodana prva; filter `isPublished` (`true` objavljene, `false` zakazane), `fts` po naslovu |
| `POST /admin/news`, `PUT /admin/news/{id}` | admin | multipart forma: `title`, `content`, `publishedAt` (prazno = odmah) i `image` (pri izmjeni neobavezna) |
| `DELETE /admin/news/{id}` | admin | mekano brisanje (204) |
| `GET /news`, `/{id}` | prijavljen | samo objavljene, najnovije prve; `fts` po naslovu |
| `GET /news/{id}/image` | prijavljen | slika sa svojim `Content-Type`; admin dobija i sliku zakazane obavijesti |

- **Slika** se provjerava po zaglavlju i po prvim bajtovima fajla (magic bytes): dozvoljeni su JPEG, PNG i WebP, a
  tekst preimenovan u `.png` ili PNG poslan kao `image/jpeg` dobija 400. Najveća veličina je `NEWS_IMAGE_MAX_BYTES`.
  Slika je u bazi i nikad nije u JSON-u: lista i detalji vraćaju `imageUrl` (`/news/{id}/image?v=…`), a `v` se
  mijenja sa svakom izmjenom, pa klijent ne prikazuje staru sliku iz keša.
- **Zakazivanje:** zadat datum objave mora biti u budućnosti (najviše godinu dana). Objavljenoj obavijesti se datum
  više ne mijenja, a naslov, tekst i slika mogu.
- **Notifikacija ide kroz Worker.** Zakazivač svakih `NEWS_INTERVAL_SECONDS` sekundi nađe obavijesti kojima je došlo
  vrijeme, a notifikacija nije poslana, i objavi `NewsPublished` na red `news-published`. Consumer u jednoj transakciji
  uslovnim `UPDATE`-om označi obavijest kao poslanu (`NotifiedAt`) i jednim snimanjem upiše notifikaciju svakom
  aktivnom korisniku. Objava odmah i zakazana idu istim putem, pa notifikacija stiže u sljedećem krugu zakazivača.
  Ista obavijest nikad ne pravi dvije notifikacije, ni kad zakazivač pošalje više poruka za nju.

### PDF izvještaji

| Ruta | Šta |
|---|---|
| `GET /admin/reports/transactions/preview` | pregled prije generisanja: broj transakcija, zbirovi po tipu, statusu i valuti i ukupno po valuti; filteri isti kao `GET /admin/transactions` |
| `GET /admin/reports/transactions/pdf` | PDF istog skupa, ime fajla iz perioda (`transakcije_2026-04-01_2026-04-30.pdf`) |
| `GET /admin/reports/cards/preview` | pregled stanja kartica: grupe po statusu, tipu i valuti s brojem kartica i balansom; filteri isti kao `GET /admin/cards` |
| `GET /admin/reports/cards/pdf` | PDF istog skupa (`stanje-kartica_2026-12-21.pdf`) |

- **Desktop:** Sistem → Izvještaji nudi oba izvještaja s parametrima i pregledom zbirova, pa "Preuzmi PDF" ili "Ispiši"
  (sistemski dijalog štampača). "PDF izvještaj" na Transakcijama pravi izvještaj za trenutno filtriranu listu.
- Izvještaj ima isti skup kao lista s istim filterima, pa desktop pravi "PDF za prikazani skup" istim parametrima.
  Pregled računa zbirove u bazi, a PDF iz redova koje prikazuje, istim grupisanjem, pa su za iste podatke brojke iste,
  a tabela i zbirovi u PDF-u se nikad ne razilaze (i kad transakcija nastane dok se izvještaj pravi).
- Znak kojeg font nema (npr. emoji u imenu) u PDF-u postaje prazan kvadrat, a izvještaj se ipak napravi.
- Najviše 10.000 stavki po izvještaju; veći izvještaj vraća 400 s porukom da se suze filteri, a pregled vraća
  `maxRows`, pa desktop to zna unaprijed. Zbirovi su po valuti, jer kursa nema.
- PDF pravi QuestPDF (Community licenca, besplatna za ovaj projekat) u istom zahtjevu. Font Inter je ugrađen u
  `Torvin.Services` (licenca SIL OFL u `Reports/Fonts/OFL-Inter.txt`), a sistemski fontovi se ne koriste, pa PDF ima
  ispravne dijakritike i isti izgled u Dockeru i na Windowsu.

### PDF izvod

| Ruta | Šta |
|---|---|
| `GET /statements/preview?cardId&from&to` | broj stavki, priliv, odliv, saldo, početno i krajnje stanje jedne vlastite kartice |
| `GET /statements/pdf?cardId&from&to` | PDF istog skupa (`izvod_4821_2026-12-01_2026-12-24.pdf`) |

- Samo uloga `User`, a tuđa kartica vraća 404. `from` i `to` su dani po Europe/Sarajevo i oba su uključena.
- Stavke su transakcije kartice (bez neuspjelih) i uplate i povlačenja štednje. Historija balansa se ne čuva, pa se
  stanja računaju unazad od trenutnog balansa.
- Mobilna: Početna → "PDF izvod" ili ikona u zaglavlju Transakcija; PDF se može sačuvati, podijeliti ili ispisati.

## Model baze

Baza se zove `230181` i ima 20 glavnih i 7 referentnih tabela. ERD je u `docs/Torvin - ERD.pdf`, a izvor
dijagrama je `docs/erd.mmd`.

- **Referentni podaci su tabele** koje administrator uređuje: tipovi i statusi kartica, valute, tipovi i
  statusi transakcija i kategorije. Statusi i tipovi koje koristi logika imaju nepromjenjiv `Code`, a
  administrator mijenja naziv i opis.
- **Stanja procesa su enumi**: status zahtjeva za novac, poništenja i trajnog naloga, učestalost naloga, tip
  notifikacije. Prelaze između njih određuje kod, pa nova vrijednost koju bi dodao administrator ne bi imala
  ponašanje. U bazi su broj s ograničenjem na dozvoljene vrijednosti.
- **Ništa iz historije se ne briše.** Korisnik i kartica mijenjaju status (blokiran, zatvorena), a transakcija
  se ispravlja korektivnom transakcijom. Meko brisanje (`IsDeleted`) imaju samo obavijesti, ciljevi štednje,
  budžeti i omiljeni primaoci. Referentni zapis koji se koristi baza ne da obrisati.
- Novac je `decimal(19,4)`, a balans kartice ne može ispod nule ni u samoj bazi. Od broja kartice čuvaju se
  samo zadnje 4 cifre i mreža (Visa ili Mastercard), a lozinke i kodovi samo kao hash. Sva vremena su UTC.

## Tehnologije

- Flutter 3.50.4 (Dart 3.14.4)
- .NET 10 (LTS), paketi na zadnjim zakrpama linije 10.0. .NET 11 je STS izdanje s kraćom podrškom, pa projekat
  namjerno ostaje na LTS liniji.
- Backend: ASP.NET Core Web API, Entity Framework Core, Mapster, SQL Server, RabbitMQ (API šalje, Worker obrađuje), MailKit

## Struktura

| Folder | Sadržaj |
|---|---|
| `torvin.frontend/torvin_mobile` | Flutter mobilna aplikacija (korisnik) |
| `torvin.frontend/torvin_desktop` | Flutter desktop aplikacija (administrator) |
| `torvin.frontend/torvin_core` | Zajednički paket: API klijent, prijava i sesija, modeli, validatori, tema i widgeti |
| `torvin.backend` | Backend rješenje `Torvin.slnx`: API, Worker, servisi i baza, modeli (DTO) i testovi |
| `docs` | Dnevnik razvoja (`JOURNAL.md`) i ERD |
| `recommender-dokumentacija.md` | Detekcija anomalija i AI asistent |
