# Torvin: dokumentacija algoritama

Ovaj dokument opisuje algoritme u Torvinu: detekciju anomalija u transakcijama (uslov odobrenja teme) i AI asistenta. Opis odgovara implementaciji: svaki signal koji je ovdje naveden ulazi u skor. Kod detekcije je u
`torvin.backend/Torvin.Services/Anomalies/`, a asistenta u `torvin.backend/Torvin.Services/Assistant/`.

## AI asistent (Vin)

### Šta radi

Vin odgovara na pitanja o karticama, transakcijama i korištenju aplikacije. Ništa ne izvršava: objasni korake, a korisnik ih
sam uradi na odgovarajućem ekranu.

### Tok pitanja

1. Mobilna šalje `POST /assistant/messages`. Korisnik se uzima iz tokena.
2. `AssistantService` odbija drugo pitanje dok se prethodno obrađuje i pitanje preko dnevnog broja (`AI_DAILY_MESSAGE_LIMIT`).
3. Pitanje o ulaganju, kreditima ili kamatama dobija gotov odgovor o odbijanju, bez poziva modela.
4. Po ključnim riječima iz pitanja učitavaju se podaci prijavljenog korisnika: zadnjih 10 kartica i zadnjih 10 transakcija.
   Za pitanje o omiljenim primaocima modelu ide samo njihov broj.
5. Modelu idu uputa, ti podaci, zadnjih 6 poruka razgovora i pitanje (`AiClient`, OpenAI-kompatibilan servis). Kad glavni
   servis ne odgovori, pita se rezervni, ako je zadan.
6. Pitanje, odgovor i izvori se snimaju zajedno, tek kad odgovor postoji.

### Uputa modelu

Zove se Vin, odgovara na bosanskom i kratko, ne daje finansijske, investicijske, poreske ni pravne savjete, ništa ne
izvršava, koristi samo podatke iz upita i ne izmišlja. Uz to ima kratke upute kako se najčešće radnje rade u aplikaciji.
Cijeli tekst je u `AssistantPrompt.System`.

### Objašnjivost

Uz odgovor server vraća `sources`: vrstu i opis svakog zapisa koji je dat modelu. Mobilna ih ispod odgovora prikazuje pod
"Na osnovu:" kao kartice i transakcije, a dodir otvara zapis. ID zapisa služi samo za to i ne šalje se modelu.

Omiljeni primaoci su izuzetak: izvor nosi samo ID zapisa s vlastite liste (najviše 10), a imena i slike aplikacija
učita sama iz API-ja. Model ih nikad ne vidi.

### Ograničenja i zaštite

- Ime, email, telefon, pun broj kartice, balans, imena drugih korisnika, napomene, lozinke i tokeni se ne šalju. Ono što
  korisnik sam upiše u pitanje šalje se takvo kakvo jeste.
- Tema pitanja se prepoznaje po korijenima riječi, pa za neuobičajeno sročeno pitanje model ne dobije podatke i treba da
  kaže da ih nema.
- Model može pogriješiti, zato korisnik uz odgovor vidi zapise na osnovu kojih je nastao.

## Detekcija anomalija

### Šta rješava

Korisnik dobija upozorenje kad transakcija koju je upravo napravio jako odstupa od njegovog uobičajenog obrasca, npr. kad
neko s ukradenim pristupom noću pošalje veliki iznos nepoznatoj osobi. Admin vidi sve ocijenjene transakcije sa skorom i
razlogom. Kartica se **ne blokira automatski**: lažno pozitivan nalaz ne smije ostaviti korisnika bez kartice, pa korisnik
sam odlučuje (notifikacija kaže "Ako niste vi, blokirajte karticu").

### Kada se računa

Za svaku knjiženu transakciju API poslije commita objavi `TransactionCompleted` na fanout exchange `transaction-completed`.
Worker je čita iz reda `transaction-completed.anomalies` (`TransactionAnomalyConsumer` → `AnomalyChecker` → `AnomalyDetector`).
Ocjenjuju se **prenos** i **plaćen zahtjev za novac**, jer ih korisnik pokreće u tom trenutku. Trajni nalog je unaprijed
zakazao sam korisnik, a prenos između mojih kartica i korekcija poništenja nisu trošak, pa se ne ocjenjuju.

### Obrazac korisnika (istorija)

Istorija su troškovi pošiljaoca (prenos, plaćen zahtjev, trajni nalog, sa statusom `Completed`) **u valuti transakcije** u
**zadnjih 90 dana** prije nje, bez nje same. Iznosi u različitim valutama se ne miješaju; apsolutni prag hladnog starta
(1.000) je isti broj u svakoj valuti. Čita se **jednim upitom** u kojem baza vraća samo agregate, bez učitavanja transakcija u memoriju:

| Agregat | Značenje |
|---|---|
| `N` | broj troškova |
| `ΣA`, `ΣA²` | zbir iznosa i zbir kvadrata iznosa (za prosjek i standardnu devijaciju) |
| `R` | broj troškova u zadnjih 60 minuta |
| `H` | broj troškova u istom satu dana, ±1 sat (UTC) |
| `P` | broj troškova istom primaocu |

Prosjek je `μ = ΣA / N`, a standardna devijacija `σ = √(ΣA²/N − μ²)`. Medijana bi bila otpornija na ekstreme, ali nije
agregat koji baza vraća bez učitavanja svih iznosa, pa se koristi prosjek i devijacija. Sat se poredi u UTC-u s prozorom od
tri sata, koji pokriva i pomak ljetnog vremena. U notifikaciji je lokalno vrijeme (Europe/Sarajevo).

### Signali

Svaki signal je broj od 0 (uobičajeno) do 1 (potpuno neuobičajeno) i zasebna klasa (`IAnomalySignal`).

| Signal | Klasa | Formula (topli start, `N ≥ 5`) | Ideja |
|---|---|---|---|
| Iznos `sA` | `AmountSignal` | `z = (A − μ) / max(σ, 0,1·μ, 1)`, `sA = min(1, max(0, z / 3))` | iznos 3 standardne devijacije iznad prosjeka je pun signal; devijacija je najmanje 10 % prosjeka, da korisnik s uvijek istim iznosom ne dobije anomaliju za malo veći |
| Učestalost `sF` | `FrequencySignal` | `d = max(1, N / 90)`, `sF = min(1, R / (3·d))` | tri puta više troškova u jednom satu nego inače u cijelom danu |
| Vrijeme `sT` | `TimeSignal` | `u = H / N`, `sT = u ≥ 0,05 ? 0 : 1 − u / 0,05` | sat u kojem korisnik skoro nikad ne šalje (ispod 5 % troškova) |
| Primalac `sR` | `RecipientSignal` | `P = 0` → `sR = A > μ ? 1 : 0,5`, inače `0` | prvi novac tom primaocu, jači kad je iznos iznad prosjeka |

**Hladni start** (`N < 5`): obrazac ne postoji, pa je detekcija konzervativna. Iznos se poredi s apsolutnim pragom
(`sA = min(1, A / 1000)`), učestalost se računa s `d = 1`, a vrijeme i primalac su 0 (svaki primalac je nov i nijedan sat
nije uobičajen, pa bi ti signali stalno uzbunjivali). Sam velik iznos tada ne prelazi prag, ali velik iznos u nizu brzih
transakcija prelazi.

### Skor i prag

`S = Σ wᵢ · sᵢ / Σ wᵢ`, pa je skor uvijek između 0 i 1. **Doprinos** signala je `wᵢ · sᵢ / Σ wᵢ`; zbir doprinosa je skor,
pa se za svaku transakciju vidi zašto je označena. Skor i doprinosi se čuvaju na dvije decimale (svaki zaokružen posebno, pa
zbir sačuvanih doprinosa može od skora odstupati do 0,02), a transakcija je anomalija kad je zaokružen skor `S ≥ prag`.

Težine i prag su u `.env` (ne u kodu):

| Varijabla | Vrijednost | Obrazloženje |
|---|---|---|
| `ANOMALY_WEIGHT_AMOUNT` | 0,40 | najjači znak krađe je neuobičajeno velik iznos |
| `ANOMALY_WEIGHT_RECIPIENT` | 0,25 | prevara skoro uvijek ide novom primaocu |
| `ANOMALY_WEIGHT_FREQUENCY` | 0,20 | više brzih transakcija zaredom (pražnjenje računa) |
| `ANOMALY_WEIGHT_TIME` | 0,15 | neuobičajeno doba je slab znak sam za sebe |
| `ANOMALY_THRESHOLD` | 0,55 | vidi ispod |

Prag je izabran tako da **jedan signal sam nikad nije anomalija** (najjači, iznos, daje 0,40: plata, kirija ili veća kupovina
su normalni), a **velik iznos uz bilo koji drugi jak signal jeste**: noću (0,55), novom primaocu (0,65), novom primaocu noću (0,80). Bez velikog iznosa prag
se ne pređe ni s dva druga signala (najviše 0,45). Sitan iznos novom primaocu danju daje 0,125 i nije anomalija. Težine su postavljene ručno i provjerene
na seed podacima (ispod), jer aplikacija nema označen skup stvarnih prevara iz kojeg bi se naučile.

### Šta se snima

Tabela `TransactionAnomalies`, jedan zapis po ocijenjenoj transakciji: `Score`, `AmountScore`, `FrequencyScore`, `TimeScore`,
`RecipientScore` (doprinosi, `decimal(5,2)`), `IsAnomaly` i `CreatedAt` (vrijeme detekcije). Snima se i skor ispod praga, da
admin vidi i granične slučajeve (`GET /admin/anomalies?isAnomaly=false&minScore=0.3`). Jedan zapis po transakciji je i zaštita
od dvostruke obrade iste poruke. Za anomaliju pošiljalac u istom snimanju dobija notifikaciju, npr.
"Neuobičajena transakcija: 2.500,00 BAM novom primaocu (Harun Zukić) u 03:09. Ako niste vi, blokirajte karticu."

### Pregled admina

Admin označenu transakciju pregleda i upiše ishod: "U redu" ili "Sumnjivo", uz napomenu (`ReviewOutcome`, `ReviewNote`, `ReviewedAt`,
`ReviewedByUserId`). Ishod **ne mijenja skor ni oznaku** i ne ulazi u sljedeće računanje: detektor uči samo iz troškova korisnika, pa
greška admina ne može pokvariti obrazac. Transakcija ispod praga se ne pregleda, a pregledana se ne pregleda drugi put.

### Primjer iz seeda

Seed računa anomalije istim detektorom za sve ocijenjene seed transakcije. Pet namjerno sumnjivih noćnih prenosa korisniku
Harunu Zukiću (nov primalac za svakog pošiljaoca) je uvijek označeno: iznos je višestruko iznad prosjeka (`sA = 1`) i primalac
je nov (`sR = 1`), pa je skor najmanje 0,65 bez obzira na ostale signale. Nijedna obična transakcija nije označena. Tabela je
jedno pokretanje (84 ocijenjene transakcije); doprinos vremena i najviši skor obične transakcije zavise od sata kad je seed
pokrenut, jer dio seed transakcija ima nasumičan sat:

| Pošiljalac | Iznos | Lokalno | Iznos | Učestalost | Vrijeme | Primalac | Skor |
|---|---|---|---|---|---|---|---|
| Amina Hodžić | 1.500,00 BAM | 03:56 | 0,40 | 0 | 0,15 | 0,25 | **0,80** |
| Tarik Begić | 1.400,00 BAM | 03:20 | 0,40 | 0 | 0,15 | 0,25 | **0,80** |
| Kenan Ibrahimović | 1.200,00 BAM | 03:41 | 0,40 | 0 | 0,15 | 0,25 | **0,80** |
| Ajla Softić | 1.300,00 BAM | 03:11 | 0,40 | 0 | 0,15 | 0,25 | **0,80** |
| Emir Kovačević (mobile) | 2.500,00 BAM | 03:09 | 0,40 | 0 | 0 | 0,25 | **0,65** |
| Amina Hodžić → Selma Delić (najviša obična) | 152,92 BAM | 22:18 | 0,14 | 0 | 0 | 0,25 | 0,39 |

Emir (korisnik `mobile`) nema doprinos vremena, jer ima i drugih troškova u to doba, pa je skor niži, ali iznad praga.
Tačni datumi i minute zavise od dana kad je seed pokrenut. Test `DataSeederTests.SuspiciousTransactions_AreFlaggedByDetector`
provjerava da je svih pet označeno i da zbir doprinosa odgovara skoru.

### Kako je provjereno da se svaki signal koristi

`AnomalyDetectorTests` za svaki od četiri signala mijenja samo njegov ulaz (iznos, broj u zadnjem satu, broj u istom satu,
broj istom primaocu) i provjerava da se mijenja samo njegov doprinos i skor. Uz to: kombinacija signala, prag (skor jednak
pragu je anomalija), hladni start i upit istorije (samo moji uspješni troškovi u 90 dana, bez trenutne transakcije).
