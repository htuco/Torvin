# Torvin Development Journal

Mjesto za biljeske o avanturi razvoja aplikacije.

## Kako koristiti
- Dodaj novi unos pri svakom vecem koraku.
- Drzi fokus na: sta je uradjeno, sta je zapelo, sta je sljedece.
- Ako treba, zalijepi i kratke code snippetove ili komande.

---

## Template unosa

### [YYYY-MM-DD] Naslov unosa
- Kontekst:
- Danas uradjeno:
- Problemi/blokade:
- Rjesenje/odluke:
- Sljedece:
---

## Unosi

### [2026-03-23] Pocetak dnevnika
- Kontekst: Pokrenut dnevnik razvoja za Torvin aplikaciju.
- Danas uradjeno: Kreiran JOURNAL.md fajl.
- Problemi/blokade: Nema.
- Rjesenje/odluke: Voditi kontinuitet unosa nakon svake bitne promjene.
- Sljedece: Dodati prvi pravi razvojni unos nakon narednog taska.

### [2026-03-23] Razvojni pristup: frontend first
- Kontekst: Po uputama mentora na drugom projektu, pokazalo se korisnim krenuti frontend first pristupom.
- Danas uradjeno: Dogovoreno da isti pristup primijenimo i na Torvin projektu.
- Problemi/blokade: Nema trenutnih blokada.
- Rjesenje/odluke: Prvo gradimo UI tokove i korisnicko iskustvo, zatim backend prilagodjavamo potrebama ekrana.
- Sljedece: Definisati prioritetne ekrane i napraviti prvi UI prototip.

### [2026-03-23] Uklanjanje nepotrebnih distribucija
- Kontekst: Fokus projekta je na ciljanim platformama, bez potrebe za dodatnim build targetima.
- Danas uradjeno: Uklonjene nepotrebne distribucije aplikacije za Windows, Linux i macOS, dok Web konfiguracija ostaje u projektu.
- Problemi/blokade: Nema.
- Rjesenje/odluke: Smanjen scope projekta uklanjanjem desktop build targeta, uz zadrzavanje postojecih Web fajlova.
- Sljedece: Nastaviti razvoj na prioritetnim platformama prema planu, uz kasniju odluku o potrebi punog Web targeta.

### [2026-03-23] Ciscenje default Flutter postavki
- Kontekst: Prije uvodjenja feature-based arhitekture potrebno je ukloniti starter boilerplate.
- Danas uradjeno: Obrisani default counter demo i test, azuriran bootstrap ekran i projektna dokumentacija.
- Problemi/blokade: Nema.
- Rjesenje/odluke: Projekat je ostavljen u cistom stanju kao baza za naredni arhitekturalni korak.
- Sljedece: Implementirati feature-based folder strukturu i osnovne core module.

### [2026-03-24] Uklonjen debug banner
- Kontekst: Potreban cist prikaz aplikacije tokom razvoja i demo sesija.
- Danas uradjeno: Iskljucen Flutter debug banner u glavnoj aplikaciji.
- Problemi/blokade: Nema.
- Rjesenje/odluke: Zadrzavamo debug build, ali bez vizuelnog debug bannera.
- Sljedece: Nastaviti postavljanje feature-based arhitekture.

### [2026-10-23] Sredjivanje repoa prije sprinta 0
- Kontekst: Prelazak na novi Mac i pocetak ozbiljnog rada kroz PR-ove. Repo je imao .gitignore prepisan iz Flutter SDK repoa, koji je ignorisao i `pubspec.lock`.
- Danas uradjeno: Novi .gitignore samo za ovaj repo (.NET, Flutter, .env, OS i IDE), `pubspec.lock` se sada prati, dodani `.editorconfig` i PR sablon, README prepisan na bosanski kao skelet.
- Problemi/blokade: Na Macu je Flutter 3.47.5, a README je tvrdio 3.41.4. `flutter pub get` je sam dopisao izuzetke u `analysis_options.yaml`.
- Rjesenje/odluke: Jedan root .gitignore umjesto posebnog u Flutter aplikaciji. U README ide samo ono sto stvarno radi, ostalo je oznaceno "u izradi".
- Sljedece: Uskladiti `main` s `development`, ukljuciti zastitu grana na GitHubu, pa krenuti na strukturu frontenda i backend skelet.

### [2026-10-24] Struktura frontenda: mobile, desktop, core
- Kontekst: Upute traže dvije aplikacije (mobilna za korisnika, desktop za administratora) i jedan izvor teme i konfiguracije.
- Danas uradjeno: `torvin` preimenovan u `torvin_mobile` (`git mv`), bundle id `ba.fit.torvin.mobile`, uklonjen `web/`. Kreiran `torvin_core` (tema, `AppConfig`) i `torvin_desktop` (Windows i macOS). Router prebačen na `go_router`.
- Problemi/blokade: Tema je koristila `flutter_screenutil` (`.w`, `.h`, `.sp`), što ne ide u zajednički paket za desktop. `google_fonts` 9 nije radio s Flutterovim `TextTheme`.
- Rjesenje/odluke: Konstante teme su obični brojevi, a `flutter_screenutil` je uklonjen jer ga niko ne koristi. `google_fonts` ostaje na 6.3. Riverpod stiže tek kad zatreba prvi provider.
- Sljedece: Backend skelet (task 02), pa Docker i env.

### [2026-10-24] Backend skelet
- Kontekst: Svaki sljedeći feature treba gotov okvir: slojevi, obrada grešaka i konfiguracija iz okruženja.
- Danas uradjeno: Rješenje `Torvin.slnx` s projektima Model, Services, API, Worker i Tests. Custom izuzeci i `ErrorResponse`, `ExceptionMiddleware` i `CorrelationIdMiddleware`, Options klase iz env varijabli s validacijom pri startu, `DotEnvLoader` za lokalni razvoj, CORS i Swagger. 28 testova, među njima i `WebApplicationFactory` testovi pravog `Program.cs`. Imena env varijabli su na jednom mjestu (`EnvVars`), a `API_PORT` ima svoje Options.
- Problemi/blokade: Port 5000 na Macu zauzima AirPlay prijemnik, pa su prvi odgovori dolazili od Applea. Framework poruke za greške vezivanja vrijednosti su na engleskom.
- Rjesenje/odluke: Nema `/health` rute (anonimna ruta bi bila vidljiva izvana), liveness ide TCP healthcheckom u Dockeru. Jedan oblik greške `{ message, errors? }` za sve statuse, bez 422. API prijavljuje sve neispravne varijable odjednom.
- Sljedece: Docker compose i `.env.example` (task 03).

### [2026-11-18] Docker compose i .env
- Kontekst: Upute traže da se cijeli sistem podiže jednom komandom, s Workerom kao zasebnim kontejnerom i konfiguracijom samo u `.env`.
- Danas uradjeno: Dockerfile za API i Worker u dvije faze (SDK za build, manji runtime image za pokretanje, bez root korisnika). `docker-compose.yml` sa SQL Serverom, RabbitMQ-om, Mailpitom, API-jem i Workerom, s tačnim verzijama imagea i healthcheckovima. `.env.example` sa svim varijablama.
- Problemi/blokade: Lozinka za bazu je stajala i u `SQL_SA_PASSWORD` i unutar `CONNECTION_STRING`, a upute kažu da se ista vrijednost ne piše na dva mjesta. SQL Server image ne postoji za ARM, pa na Macu ide kroz Rosettu.
- Rjesenje/odluke: `CONNECTION_STRING` je zamijenjen sa `DB_HOST`, `DB_PORT` i `DB_NAME`, a lozinka je samo u `SQL_SA_PASSWORD`. Jedan `.env` je napisan za `localhost`, a compose kontejnerima sam zamijeni adrese u imena servisa. Baza je na računaru na portu 1401, da ne smeta SQL Serveru koji je možda već instaliran na 1433.
- Sljedece: Model baze, migracija i seed (task 04).

### [2026-11-18] Model baze i prva migracija
- Kontekst: Upute traže bar 10 glavnih tabela, sve veze kroz EF konfiguraciju i bazu `230181` koju API sam kreira. Model pokriva sve iz prijave, a stari ERD je bio prije prijave.
- Danas uradjeno: 19 glavnih i 7 referentnih tabela, svaka sa svojom konfiguracijom. `TorvinDbContext`, bazna klasa s vremenima nastanka i izmjene, interceptori za ta vremena i za meko brisanje. Migracija `InitialCreate` sa referentnim podacima, a API je primijeni pri startu. Novi ERD u `docs/` (izvor `erd.mmd`). 5 novih testova.
- Problemi/blokade: SQL Server je odbio dva `SET NULL` FK-a iz transakcije prema karticama ("multiple cascade paths"). EF 10.0.15 je tražio novije Microsoft pakete, a SQL klijent je povukao paket s poznatom ranjivošću, pa build s `-warnaserror` nije prolazio.
- Rjesenje/odluke: Kartica se ne briše nego ide u status `Closed`, pa FK ostaje bez kaskade, a transakcija i dalje pamti pošiljaoca i primaoca. Meko brisanje je samo na obavijestima, ciljevima štednje, budžetima i omiljenim primaocima, jer bi skriven korisnik sakrio i tuđu historiju transakcija. Statusi koje admin ne uređuje su enumi, a statusi iz prijave tabele s nepromjenjivim kodom. Svi EF paketi su na 10.0.13 kao ostali, a zakrpljen paket se navodi direktno. Balans ne može ispod nule i iznosi moraju biti pozitivni već u samoj bazi.
- Sljedece: Demo podaci sa slikama (drugi dio taska 04), pa autentifikacija.

### [2026-11-18] Demo podaci za testiranje
- Kontekst: Upute kažu da se rad s premalo podataka ne gleda dalje, a svaki ekran treba nešto za prikaz: kartice u svim statusima, zahtjeve u svim stanjima, budžete za tekući mjesec, obavijesti sa slikama.
- Danas uradjeno: `DataSeeder` koji pri prvom startu upiše 8 korisnika, 14 kartica, oko 95 transakcija kroz zadnjih 100 dana (i nekoliko današnjih, za dnevni prikaz na dashboardu), poništenja, zahtjeve za novac, trajne naloge s historijom pokušaja, štednju, budžete, notifikacije koje pokazuju na svoj zapis i 6 obavijesti sa slikama. `PasswordHasher` (PBKDF2), koji će koristiti i prijava. Testovi za seed i hasher.
- Problemi/blokade: Interceptor je svakom novom zapisu upisivao trenutno vrijeme, pa bi sve transakcije iz seeda imale današnji datum. Audit zapis treba ID kartice ili zahtjeva, a ID postoji tek poslije snimanja.
- Rjesenje/odluke: Interceptor zadržava vrijeme nastanka ako je već zadano. Seed snima u dva koraka unutar jedne transakcije, pa ili upiše sve ili ništa. Balansi se ne upisuju ručno nego računaju iz početnog iznosa i historije, a seed puca ako bi ijedan bio negativan. Datumi idu od trenutka seedanja, da budžet "ovog mjeseca" i grafikoni imaju podatke i na dan odbrane. Slike su jednostavne ilustracije ugrađene u dll.
- Sljedece: Autentifikacija (task 05).

### [2026-11-18] Prijava i odjava preko JWT-a
- Kontekst: Upute traže JWT, odjavu koja token stvarno poništi na serveru i zaštitu svakog endpointa. Desktop je samo za administratore, a mobilna za korisnike.
- Danas uradjeno: Prijava korisničkim imenom ili emailom, s aplikacijom u zahtjevu. Odjava upiše token u listu opozvanih, a provjera ide kroz keš na svakom zahtjevu. Zaključavanje računa poslije 5 pogrešnih lozinki. 401 i 403 vraćaju istu poruku greške kao ostatak API-ja. Swagger ima dugme za token. 25 novih testova.
- Problemi/blokade: ASP.NET je sam dodavao engleske poruke ("The request field is required.", greške JSON parsera), a greška za polje je stizala pod ključem `$.app`. Globalno pravilo "sve traži prijavu" bi nepostojeću rutu pretvorilo iz 404 u 401.
- Rjesenje/odluke: Poruke frameworka su prevedene ili isključene, a ključ greške je ime polja. `[Authorize]` stoji na svakom controlleru, a test pada ako neki controller nema `[Authorize]`. Pogrešna lozinka je 400, a ne 401, jer 401 u aplikaciji znači "sesija je istekla". Enumi u JSON-u idu kao tekst.
- Sljedece: Registracija s kodom na email i reset lozinke, s mailovima koje šalje Worker (drugi dio taska 05).

### [2026-11-18] Registracija, kodovi na email i prvi posao Workera
- Kontekst: Drugi dio autentifikacije. Upute traže registraciju bez role, reset lozinke kodom s istekom i Worker koji radi stvaran posao preko RabbitMQ-a, s ponovnim pokušajima i redom za neuspjele poruke.
- Danas uradjeno: Registracija, potvrda emaila, zaboravljena lozinka i reset. Šestocifreni kodovi s rokom, najviše 5 pokušaja i jednokratnom upotrebom. API objavljuje mail u red `email` tek kad je sve snimljeno u bazi, a Worker ga šalje preko SMTP-a (Mailpit u razvoju). Neuspjelo slanje se ponavlja poslije 1, 2, 4 i 8 sekundi, pa poruka ide u `email.dlq`. Trajna greška (neispravna adresa, server odbio primaoca) ide odmah u `email.dlq`. Prijava nepotvrđenog računa šalje novi kod. `.http` fajl s cijelim tokom. 47 novih testova.
- Problemi/blokade: Worker kontejner nije više startao: zajednički projekat servisa od prijave koristi ASP.NET biblioteke, a Worker image ih nije imao. Kod je prvo bio hashiran SHA-256, a milion mogućih kodova se iz takvog hasha izračuna za tren. Test je pokazao da pogrešan pokušaj drugog zahtjeva u istom trenutku obara i tačan kod. Ako RabbitMQ ne radi, zaboravljena lozinka bi za postojeći račun vratila grešku, a za nepostojeći uspjeh.
- Rjesenje/odluke: Worker image je sada `aspnet`. Kod se hashira kao lozinka (PBKDF2 sa solju). Brojač pokušaja i oznaka iskorištenosti koda se provjeravaju pri svakom upisu, pa paralelni zahtjevi ne dobiju više od 5 pokušaja ni dvaput isti kod, a pogrešan tuđi pokušaj samo ponovi upis. Pokušaj se snima odmah, odvojeno od ostatka operacije, da ostane zapisan i kad operacija padne. Zaboravljena lozinka grešku slanja samo zapiše u log i vrati isti odgovor. Registracija tada vraća grešku, a ne lažno "poslali smo kod", i korisnik novi kod dobija prijavom. Isti mail poslan dvaput je bezopasan, pa evidencija poslanih poruka dolazi s notifikacijama. Reset ne poništava već izdate tokene, a oni ionako ističu za sat.
- Sljedece: CRUD referentnih podataka (task 06), pa prijava iz Flutter aplikacija (07).

### [2026-11-19] Paginacija i CRUD referentnih podataka
- Kontekst: Upute traže CRUD za sve referentne podatke, filtere na listama, paginaciju s gornjom granicom na svakom list endpointu i jasnu poruku kad se zapis u upotrebi ne može obrisati.
- Danas uradjeno: Zajednička osnova za liste i CRUD (`BaseReadService`, `BaseCRUDService` i odgovarajući controlleri), paginacija s najviše 100 zapisa po stranici i pretraga. Preko nje CRUD za tipove i statuse kartica, valute, tipove i statuse transakcija i kategorije, uz čitanje rola. Mapiranje preko Mapstera (10.0.14). Prva stranica bez pretrage je u kešu, koji svaka izmjena poništi. 21 novi test.
- Problemi/blokade: Provjera "da li se zapis koristi" bi propustila mekano obrisane budžete, a baza bi brisanje odbila, pa bi korisnik dobio grešku servera. Dva istovremena zahtjeva mogu proći provjeru duplikata, pa bi drugi pao na unique indeksu. Poruka "na 12 kartica" traži drugačiji padež za svaki broj.
- Rjesenje/odluke: Mekano obrisani zapisi se broje. Ako baza ipak odbije izmjenu, korisnik dobija istu poruku kao kod provjere, a ne grešku servera. Kod statusa i tipova se zadaje samo pri kreiranju, a sistemski se ne brišu, da logika koja se veže za njih ostane ispravna. Poruka nabraja gdje se zapis koristi ("kartice: 2, transakcije: 3"). Role se samo čitaju, jer su prava u kodu vezana za tačno dvije role. Liste su poredane po ID-u, pa se stranice ne preklapaju. Keš ima verziju po šifarniku: izmjena poveća verziju, pa se stari unosi više ne čitaju. Pretrage se ne keširaju, da niko ne može nasumičnim upitima puniti memoriju API-ja.
- Sljedece: Prijava iz Flutter aplikacija (07).

### [2026-11-19] Prijava iz Flutter aplikacija
- Kontekst: Prvi put cijeli tok ide od ekrana do baze. Upute traže adresu API-ja kroz `--dart-define`, validaciju ispod polja s formatom, povratak na prijavu kad sesija istekne i poruke backenda prikazane korisniku.
- Danas uradjeno: U `torvin_core` su jedan API klijent (token u headeru, 401 vraća na prijavu, greške backenda po poljima), sesija u sigurnom skladištu sistema, stanje prijave preko Riverpoda i validatori s istim pravilima i porukama kao backend. Mobilna ima prijavu, registraciju s potvrdom emaila, zaboravljenu lozinku i reset. Desktop ima prijavu za administratore i okvir sa sidebarom. Oba routera dijele ista pravila preusmjeravanja. 41 test u Flutteru.
- Problemi/blokade: Backend `char.IsUpper` broji "Č" i "Š" kao velika slova, a prvi validator lozinke na klijentu nije, pa bi ispravnu lozinku odbio. Serverska greška polja ostaje na polju i blokira ponovno slanje forme. Odjava s već opozvanim tokenom bi pokazala poruku "prijava je istekla". Ručni tok se ne može provjeriti na Macu.
- Rjesenje/odluke: Validator koristi Unicode klase slova. Serverska greška se briše pri prvoj izmjeni polja. Odjava odmah vraća na prijavu, a lokalni token briše i kad server ne odgovori. Poruka o isteku se pokaže samo kad je korisnik bio prijavljen. Pravila za ponovno slanje koda su ostala na backendu, a ekran za kod kaže da novi kod stiže pri prijavi. Ugovor s API-jem je provjeren curl-om na compose stacku, a pokretanje aplikacija ide na Windows PC.
- Sljedece: Tema iz dizajna v2 (task 09) i CI s Windows buildom (08).

### [2026-11-19] CI i Windows build u GitHub Actions
- Kontekst: Predaja traži Windows build testiran pokretanjem `.exe` i Android APK, a razvoj ide na Macu, gdje se Windows build ne može napraviti. Svaki PR je dosad provjeravan samo lokalno.
- Danas uradjeno: Workflow `ci` na svakom PR-u prema `development` i `main`: build backenda bez upozorenja, testovi backenda, te analiza i testovi za sva tri Flutter projekta. Ručni workflow `build-release` pravi Windows `Release/` na Windows runneru i `app-release.apk` na Linuxu i nudi ih kao artefakte.
- Problemi/blokade: Windows build Fluttera nikad nije bio pokrenut, pa se tek u CI-ju vidi grade li se pluginovi (sigurno skladište) za Windows.
- Rjesenje/odluke: Verzije Fluttera i .NET-a u workflowima su iste kao lokalno. Backend testovima ne trebaju baza ni RabbitMQ, jer koriste bazu u memoriji, pa CI ne podiže servise. Sve provjere su u jednom jobu `ci`, koji je obavezan prije mergea u `development`. ZIP za predaju i release tag ostaju za samu predaju.
- Sljedece: Tema iz dizajna v2 (task 09).

### [2026-11-19] Tema iz dizajna v2
- Kontekst: Aplikacije su još imale ljubičastu temu iz šablona, a font se skidao s interneta pri pokretanju. Upute traže čitljiv izgled bez jarkih boja i providnih elemenata i aplikaciju koja radi bez mreže. Izgled sada dolazi iz dizajna v2, a raspored ekrana i dalje prati prijavu.
- Danas uradjeno: Nova tema u `torvin_core` za svijetli i tamni način. Primarna boja je crvena `#E7000B`, a font Inter je spakovan u paket. Zaobljenja su 20/14/12, a površine pune. Statusne boje, sidebar, grafikoni i kartice su u `TorvinColors`. Ikone su Lucide, kao u dizajnu. Dodani su zajednički widgeti `StatusChip`, `MoneyText`, `EmptyState`, `ErrorState`, `SectionHeader` i `TorvinCard` (preko paketa `u_credit_card`), formateri `1.245,00 BAM` i `05.05.2026 · 14:22` te prekidač teme (sunce/mjesec), koji pamti izbor na uređaju. Sva polja forme su zajednički `TorvinTextField`: labela je iznad polja, a format ili greška s ikonom ispod, kao u dizajnu. Kod iz emaila se unosi u šest kućica (`OtpField`). Admin ima sidebar i top bar po dizajnu. 33 nova testa.
- Problemi/blokade: `2,675 * 100` u double-u daje `267,4999…`, pa bi obično zaokruživanje dalo `2,67`. Bijeli tekst na crvenoj u tamnoj temi ima kontrast 3,65:1. Paket kartice traži pun broj, ispisuje balans kao `$1245.00` i tip na engleskom. Dugme forme je imalo fiksnu visinu 48, a desktop po dizajnu ima 40. Material polje smanjuje labelu u ivicu, a grešku uvlači za padding polja. Aplikacije se ne pokreću na Macu, pa vizuelni pregled čeka Windows PC.
- Rjesenje/odluke: Backend čuva novac s 4 decimale, pa formater prvo pređe na cijeli broj desetohiljaditih dijelova i zaokružuje nad cijelim brojem. Tekst na primarnoj u tamnoj temi je tamni, kao u dizajnu, a test provjerava kontrast od najmanje 4,5:1 za sve parove u obje teme. Kartica dobija samo zadnje 4 cifre, sa zvjezdicama ispred. Tip i balans paketa su isključeni, pa ih prikazujemo ispod kartice. Visinu dugmadi i inputa daje tema: mobilna 48, desktop 40. Polje je napravljeno na `FormField`-u, pa labelu i grešku crtamo sami, a validacija i greške s backenda rade kao i prije. Mreža kartice (Visa, Mastercard) se još ne čuva, pa logo ne postoji.
- Sljedece: Release sprinta 0 u `main` i Windows build, pa API kartica (task 10).

### [2026-11-19] Kartice i prelazi statusa
- Kontekst: Prvi poslovni dio API-ja. Prijava traži dodavanje kartice uz kod iz emaila, blokiranje, prijavu gubitka ili krađe i ručnu promjenu statusa kod administratora. Upute traže da prelazi statusa budu na jednom mjestu, a ne razbacani po controllerima, i da korisnik dira samo svoje podatke.
- Danas uradjeno: `CardStateMachine` drži sve dozvoljene prelaze, posebno za vlasnika i administratora. Korisnik dodaje karticu unosom broja i datuma isteka, a server provjerava kontrolnu cifru i mrežu (Visa ili Mastercard) i čuva samo zadnje 4 cifre, mrežu i istek. Kod za aktivaciju je vezan za tu karticu. Svaki prelaz ostavlja audit zapis i šalje poruku u novi red `card-status`. Admin ima listu svih kartica s filterima i promjenu statusa uz razlog. Paginacija je izdvojena u jedan helper koji koriste i šifarnici. 76 novih testova.
- Problemi/blokade: Kod iz emaila je dosad tražen po emailu, pa bi novi kod jedne kartice poništio kod druge. Nova kolona mreže bi na bazi koja već ima kartice dobila 0, a ograničenje dozvoljava samo 1 i 2. Dva istovremena prelaza iste kartice bi korisniku dala grešku servera. Korisnik bi mogao sam deblokirati karticu koju je blokirao administrator. Ručna provjera na SQL Serveru i RabbitMQ-u nije urađena, jer Docker nije bio pokrenut.
- Rjesenje/odluke: Kod kartice se traži i poništava po kartici, a postojeći tokovi registracije i reseta rade isto kao prije. Postojeće kartice pri migraciji postaju Visa. Konflikt verzije reda daje poruku "Kartica je u međuvremenu promijenjena". Ko je blokirao karticu čita se iz audit traga, bez nove kolone. Historija statusa je u `AuditLogs`, bez nove tabele. Korisnik ima najviše 5 otvorenih kartica, a ista kartica se ne dodaje dvaput. Zatvaranje je samo za administratora i samo uz balans 0. Greška pri slanju maila s kodom ili poruke o statusu se loguje, jer je kartica već snimljena. Dvije istovremene aktivacije dobijaju istu poruku o konfliktu, a ne grešku servera.
- Sljedece: Ručni tok iz `Torvin.API.http` na compose stacku, pa interna transakcija (task 11).

### [2026-11-21] Interna transakcija i historija
- Kontekst: Srce aplikacije. Korisnik šalje novac sa svoje kartice drugom korisniku, a upute traže da sve provjere budu na serveru, da više snimanja u jednoj operaciji ide u eksplicitnu transakciju baze i da proračun novca bude tačan. Prijava ostavlja otvorenim kako se slaže valuta transakcije s valutom kartice.
- Danas uradjeno: `POST /transactions` skida novac s moje aktivne kartice i dodaje ga na karticu primaoca, upisuje transakciju i audit zapis sa starim i novim balansom obje kartice, sve u jednoj transakciji baze, pa objavljuje `TransactionCompleted`. Historija prikazuje poslane i primljene transakcije s filterima (datum, tip, status, kartica, iznos, smjer, tekst) i detalje iz pogleda pošiljaoca ili primaoca. Pretraga primaoca traži bar 3 znaka i vraća najviše 10 korisnika. Pravilo iznosa (0,01 do 100.000,00, najviše dvije decimale) je na jednom mjestu. 51 novi test, od toga 4 nad pravim SQL Serverom.
- Problemi/blokade: Baza u memoriji, nad kojom rade testovi, nema transakcije ni provjeru verzije reda, pa test "sve se vrati kad drugi korak padne" tamo prolazi i kad transakcije nema. Audit zapis treba Id transakcije, a on postoji tek poslije prvog snimanja. Poruku o knjiženju čitaju tri dijela Workera (notifikacije, budžet, anomalije), a iz jednog reda bi svaku poruku dobio samo jedan od njih. Dva istovremena prenosa s iste kartice bi oba pročitala isti balans.
- Rjesenje/odluke: Transakcija je uvijek u valuti kartice pošiljaoca, bez kursa. Primalac mora imati aktivnu karticu u istoj valuti, a server je bira sam, pa klijent nikad ne šalje ID tuđe kartice. Iznos s tri decimale se odbija, ne zaokružuje. Testovi prenosa podižu SQL Server u Dockeru (Testcontainers), a istovremeni prenos se pravi deterministički, tako da drugi prenos krene tačno prije snimanja prvog. Provjereno i obrnuto: bez transakcije baze test rollbacka pada. Drugi istovremeni prenos dobija poruku "Kartica je u međuvremenu promijenjena". Poruka ide na fanout exchange `transaction-completed`, a svaki consumer dobija svoj red. Primalac ne vidi neuspjele prenose. Ručni tok na compose stacku: oba balansa i audit tačni, poruka čeka u `transaction-completed.notifications`.
- Sljedece: Worker notifikacije iz `TransactionCompleted` i `CardStatusChanged` (task 12).

### [2026-11-21] Worker pravi notifikacije iz događaja
- Kontekst: API od kartica i transakcija objavljuje poruke o promjeni statusa kartice i o knjiženom prenosu, ali ih niko nije čitao, pa su čekale u redovima. Upute traže da Worker radi stvaran posao, a prijava notifikacije za potvrdu transakcije i blokiranje kartice. Ovo je osnova za sve kasnije notifikacije.
- Danas uradjeno: Worker ima tri consumera (email, kartice, transakcije) na jednoj dijeljenoj konekciji, sa zajedničkom baznom klasom i zajedničkim ponovnim pokušajima 1, 2, 4 i 8 s. Primalac prenosa dobija "Primljena uplata", a pošiljalac potvrdu "Uplata poslana". Vlasnik kartice dobija notifikaciju kad je kartica blokirana, izgubljena ili ukradena i za svaku promjenu od administratora, s razlogom. Svi tekstovi su na jednom mjestu. Svaka poruka radi u svom scope-u baze. 19 novih testova, od toga jedan nad SQL Serverom.
- Problemi/blokade: Ista poruka može stići dvaput (restart Workera prije potvrde), a provjera "već postoji" ne pomaže kad dvije obrade idu u isto vrijeme. Za kartice nije bilo dovoljno gledati karticu, jer se ista kartica može blokirati više puta. Imena u tekstu se ne mogu mijenjati po padežima ("od Emira Kovačevića"). Pri prvom startu Worker je bio brži od API-ja, pa dvije stare poruke nisu našle novu kolonu u bazi. Test seeda je tražio primjer svakog tipa notifikacije, a nova dva tipa ga nisu imala.
- Rjesenje/odluke: Notifikacija pamti Id poruke iz koje je nastala, a jedinstveni indeks na Id poruke i korisnika zaustavlja i istovremeni duplikat. Kad snimanje padne na indeksu, Worker ponovo pogleda bazu i poruku tretira kao već obrađenu. Provjereno: bez te provjere SQL Server test pada. Ime druge strane ide na kraj teksta ("Pošiljalac: Emir Kovačević."). Za poruke koje su pale na nepostojećoj koloni pobrinuo se ponovni pokušaj, pa su prošle u drugom pokušaju i ništa nije završilo u redu neisporučenih. Seed dobija po jednu notifikaciju za nova dva tipa. Aktivacija i deblokiranje od samog vlasnika ne prave notifikaciju. Email consumer je prešao na istu baznu klasu, a reset lozinke i dalje stiže u Mailpit.
- Sljedece: Omiljeni primaoci i QR za primanje (task 13).

### [2026-11-21] Omiljeni primaoci i QR kod za primanje
- Kontekst: Prijava obećava omiljene primaoce za brz prenos i QR kod kojim korisniku drugi šalju novac. Upute traže provjeru duplikata i da korisnik vidi samo svoje podatke. Tabela omiljenih postoji od modela baze, ali nije imala API.
- Danas uradjeno: Lista omiljenih s pretragom po nadimku i imenu, dodavanje, promjena nadimka i uklanjanje (meko brisanje). Kod za QR na moju aktivnu karticu, opcionalno s iznosom, i razrješavanje skeniranog koda u ime primaoca i maskiranu karticu. Pravilo "ko može primiti novac" je sada na jednom mjestu i koriste ga pretraga, omiljeni i QR kod. Novi ključ `RECEIVE_CODE_KEY` u `.env`. 52 nova testa, od toga 2 nad SQL Serverom.
- Problemi/blokade: Kod u QR-u mora nositi karticu, a niko ga ne smije izmijeniti ni sam napraviti za tuđu karticu. Kod se lako fotografiše i proslijedi. Kartica ili račun se mogu blokirati poslije izdavanja koda. Baza u memoriji ne provodi unique indeks, pa test duplikata tamo ne može uhvatiti dva istovremena dodavanja. Prenos iz taska 11 prima korisnika, a ne karticu.
- Rjesenje/odluke: Kod je `torvin:v1:<podaci>.<potpis>`. Podaci (kartica, iznos, rok) su potpisani HMAC-SHA256 posebnim ključem, odvojenim od JWT ključa, a potpis se poredi u konstantnom vremenu. ID kartice nije tajan, ali se bez ključa ne može promijeniti. Kod važi 15 minuta. Pri razrješavanju server ponovo čita karticu i primaoca. Prenos ostaje po korisniku (odluka Hamze): pošiljalac dobija korisnika i valutu, a server bira karticu kao i do sada. Kad primalac ima dvije aktivne kartice u istoj valuti, novac ide na podrazumijevanu. Istovremeno dodavanje istog primaoca zaustavlja filtriran unique indeks, a drugi zahtjev dobija istu poruku "Primalac je već među omiljenim.". Provjereno: bez hvatanja greške indeksa SQL Server test pada. Poslije uklanjanja isti primalac se može ponovo dodati. Pregled prije PR-a je pokazao da se kroz dodavanje omiljenog po ID-u mogu redom saznati imena i korisnička imena aktivnih korisnika (bez emaila i balansa). To je prihvaćeno kao poznato ograničenje i opisano u README-u, umjesto limita ili potpisanog tokena iz pretrage. Lokalni `.env` treba novi red `RECEIVE_CODE_KEY`, inače API ne starta.
- Sljedece: Mobilna aplikacija, kartice (task 14).

### [2026-11-27] Mobilna: kartice
- Kontekst: Prvi pravi ekran mobilne aplikacije. Prijava obećava listu kartica, detalje s historijom, dodavanje uz kod iz emaila, blokiranje i deblokiranje, prijavu gubitka ili krađe i QR za primanje. Upute traže bar jednu master-details formu, potvrdu prije nepovratne akcije i onemogućenu akciju s objašnjenjem. API za sve to postoji od taskova 10, 11 i 13.
- Danas uradjeno: Lista kartica s filterom po statusu (statusi iz baze), praznim stanjem i greškom. Detalji kartice s akcijama, podacima i historijom te kartice (filter poslano/primljeno). Dodavanje kartice (tip i valuta iz baze, naziv, broj, mjesec i godina isteka), pa unos koda iz emaila i ponovno slanje koda. Blokiranje uz potvrdu, deblokiranje, prijava gubitka ili krađe s razlogom i napomenom, QR kod za primanje. U zajedničkom paketu: čitanje s API-ja (`get`), modeli kartice, transakcije i šifarnika, paginirana lista, provjera broja kartice, dijalog potvrde, padajuće polje s labelom iznad i poruka na dnu ekrana. Na backendu odgovor kartice javlja da je blokadu postavio administrator. 45 novih testova, od toga jedan na SQL Serveru.
- Problemi/blokade: Dozvoljene akcije odlučuje state machine na serveru, a ekran mora unaprijed znati šta da onemogući. Server nije javljao da je karticu blokirao administrator, pa bi se to vidjelo tek kad deblokiranje ne prođe. Dizajn traži da se ekran iza dijaloga zatamni bez providnog sloja. Riverpod 3 sam ponavlja zahtjev koji ne uspije, pa se greška ne bi odmah vidjela. Pregled prije PR-a je našao dvije greške: kartice ostaju u memoriji poslije odjave, pa bi ih sljedeći korisnik na istom uređaju vidio, a forma je poslije izmjene jednog polja odmah crvenila sva ostala (i u postojećim formama prijave i registracije).
- Rjesenje/odluke: Pravila akcija su na jednom mjestu u mobilnoj, s istim porukama kao state machine ("Kartica prijavljena kao ukradena ne može se ponovo aktivirati."). Server i dalje provjerava svaki prelaz, a njegovo odbijanje ide u poruku na dnu ekrana. Odgovor kartice ima `isBlockedByAdmin` iz audit traga (jedan upit po stranici, samo za blokirane kartice), pa je Deblokiraj onemogućeno uz poruku "Karticu je blokirao administrator. Obratite se podršci.", a prijava gubitka ostaje dostupna. Podaci korisnika se odbacuju čim ih nijedan ekran ne prikazuje (`autoDispose`), a test odjave i prijave drugog korisnika bez toga pada. Polje forme se provjerava samo poslije svoje izmjene, u svim formama. Datum isteka su dva padajuća polja (mjesec, godina do 10 godina unaprijed), pa pogrešan format ne može nastati. Iza dijaloga je filter svjetline (0,42, kao u dizajnu), bez providne boje. Kartica nosi logo mreže (Visa ili Mastercard), koja se čuva od taska 10. Broj kartice živi samo u polju forme i ide samo u tijelo zahtjeva. Lista ne prikazuje zbir balansa, jer su kartice u BAM i EUR. Dugme "Nova" se onemogući na pet otvorenih kartica, a broj se računa s tri paralelna poziva. Automatsko ponavljanje je isključeno, pa greška ima dugme "Pokušaj ponovo". Opcioni iznos na QR-u ide u task 15, uz parser iznosa. Ručna provjera ide na Windowsu i Androidu.
- Sljedece: Nova transakcija, historija, omiljeni primaoci i skeniranje QR-a (task 15).

### [2026-11-28] Mobilna: slanje novca i QR skener
- Kontekst: Prvi dio taska 15. Korisnik na mobilnoj šalje novac drugom korisniku, a primaoca bira iz omiljenih, pretragom ili skeniranjem QR koda. Upute traže potvrdu prije transfera, validaciju s formatom ispod polja i da se forma ne otvara bez preduslova. API za sve to postoji od taskova 11 i 13.
- Danas uradjeno: Forma nove transakcije: aktivna kartica s dostupnim balansom, iznos s brzim sumama, primalac (red omiljenih, pretraga sa zakašnjenjem od 300 ms, QR skener), napomena. Dijalog sa sažetkom prije slanja i ekran potvrde s brojem reference. Prazno stanje bez aktivne kartice. Skener (`mobile_scanner`) s porukom kad dozvola za kameru nije data. QR za primanje dobija opcioni iznos. U zajedničkom paketu: unos iznosa u feninzima i validator iznosa s porukama kao na serveru, a model transakcije ima sva polja za detalje. 18 novih testova.
- Problemi/blokade: Iznos u `double`-u nije tačan (`0,1 + 0,2`), a `12.50` kod nas može značiti i 1.250. Kamera se ne može pokrenuti u testu, a aplikacije se ne pokreću na Macu. Poruka "Poslali ste novac Marku" traži padež imena, a padež se ne može pouzdano izvesti iz imena (ženska prezimena na -ić se ne mijenjaju). QR kod nosi jednu karticu primaoca, a novac ide na njegovu karticu u valuti pošiljaoca.
- Rjesenje/odluke: Iznos se pretvara u feninge samo cijelim brojevima, a polje propušta samo cifre, tačku i zarez. Tačka je uvijek hiljade, pa `12.50` dobija poruku o obliku umjesto tihog 1.250,00, a isto i `0.500`, jer grupa hiljada ne počinje nulom. Tri decimale se odbijaju kao na serveru, ne zaokružuju. Potvrda je dijalog (upute §6), a ne drugi ekran iz dizajna. Skener se otvara kroz provider, pa test podmetne pročitan kod i provjeri cijeli tok razrješavanja. Poruke ne mijenjaju ime po padežu ("Primalac: Marko Petrović"). Iz QR koda se izabere moja kartica u valuti koda, a kad se valute razlikuju, ispod primaoca piše gdje novac stiže. Ručni tok ide na Windowsu i Androidu.
- Sljedece: Historija s filterima, detalji transakcije i omiljeni primaoci (drugi dio taska 15).

### [2026-11-28] Mobilna: historija, detalji transakcije i omiljeni primaoci
- Kontekst: Drugi dio taska 15. Upute traže historiju aktivnosti, detalje zapisa i bar jedan parametar pretrage na svakoj listi, a prijava omiljene primaoce koje korisnik može mijenjati. API za sve postoji od taskova 11 i 13.
- Danas uradjeno: Historija s pretragom, smjerom, periodom, karticom i iznosom od–do, grupisana po danu, s beskonačnim skrolanjem i praznim stanjem "Ukloni filtere". Detalji transakcije bez ijednog ID-a, uz "Dodaj u omiljene". Ekran omiljenih s pretragom, izmjenom nadimka, uklanjanjem uz potvrdu i slanjem novca jednim dodirom. Red historije u detaljima kartice sada otvara detalje. U zajedničkom paketu: izmjena i brisanje preko API-ja (`put`, `delete`), zaglavlje dana i datum za API, ton statusa transakcije. Materialovi tekstovi su na bosanskom. Isti blok za učitavanje sljedeće stranice je sada jedan widget za sve liste. 24 nova testa.
- Problemi/blokade: Izbor datuma je bez lokalizacije bio na engleskom. API omiljenih ne zna da li je neki korisnik već omiljen. Server filter perioda računa po UTC danima, a lista se grupiše po našem danu. Kopiranje filtera na svakom mjestu ekrana je bilo nečitko.
- Rjesenje/odluke: Mobilna ima bosansku lokalizaciju Materiala, pa su i "Nazad" i izbor perioda na bosanskom, a postojeći testovi i dalje prolaze. "Već omiljen" se provjerava pretragom omiljenih po prezimenu druge strane, a duplikat i tako odbija server. Dnevnog zbira nema, jer su kartice u više valuta. Filter iznosa je u istom dijalogu kao ostale potvrde, bez providne pozadine. Filter je mala klasa s metodama "promijeni samo ovo". Granica UTC dana je prihvaćena i opisana u README-u. "Zatraži poništenje" i "Potvrda PDF" se ne prikazuju dok ne rade (21 i 39). Red omiljenih u formi sada učitava samo onoliko koliko prikazuje i javlja kad se nije učitao, a isto javljaju i filteri kartica i statusa. Pregled prije PR-a je našao da dodavanje u omiljene za primaoca koji više ne prima novac pokazuje samo "Podaci nisu ispravni.", pa ekran sada prikazuje poruku polja s backenda ("Primalac nije pronađen.").
- Sljedece: Ručni tok na Windowsu i Androidu, pa Početna i navigacija (task 16).

### [2026-11-29] Početna: jedan poziv za balans, kartice i zadnje transakcije
- Kontekst: Prvi dio taska 16. Prijava obećava Početnu s ukupnim balansom, karticama i posljednjim transakcijama, a upute traže da se zbir računa jednim upitom u bazi, a ne u memoriji. Mobilna bi inače sabirala balans iz liste kartica, a lista je paginirana.
- Danas uradjeno: `GET /dashboard` vraća ukupan balans po valuti, otvorene kartice (podrazumijevana prva, najviše 5) i zadnjih 5 transakcija prijavljenog korisnika. Kartice i transakcije daju postojeći servisi, pa oznaka "blokirao administrator" i pogled iz mog ugla ostaju na jednom mjestu. 12 novih testova, od toga jedan nad SQL Serverom.
- Problemi/blokade: Kartice su u BAM, EUR i USD, a kursa nema. Novac na izgubljenoj ili ukradenoj kartici ostaje na njoj, pa je trebalo odlučiti ulazi li u ukupan balans. Baza u memoriji grupisanje i sort izvrši sama, pa test tamo ne dokazuje da ga SQL Server može prevesti.
- Rjesenje/odluke: Balans je zbir svih mojih kartica po valuti, i prijavljenih (odluka Hamze), a zatvorena kartica ionako ima 0. Valuta podrazumijevane kartice je prva, jer na nju stiže novac. Ruta je `/dashboard` bez `/me`, kao `/cards` i `/transactions`. Upiti idu jedan za drugim, jer jedan kontekst baze ne radi paralelno. SQL Server test potvrđuje grupisanje, zbir i redoslijed.
- Sljedece: Mobilna Početna i donja navigacija (drugi dio taska 16).

### [2026-11-29] Mobilna: Početna i donja navigacija
- Kontekst: Drugi dio taska 16. Prijava obećava Početnu s ukupnim balansom, karticama i posljednjim transakcijama, a dizajn donju traku s tabovima i mrežu "Usluge". Do sada je Početna imala četiri privremena dugmeta, a svaki ekran se otvarao preko cijelog ekrana bez trake. Upute ne dozvoljavaju widgete bez funkcije, pa sve što još ne radi mora čekati svoj task.
- Danas uradjeno: Donja traka s tri taba (Početna, Kartice, Transakcije). Svaki tab pamti gdje je korisnik stao, ponovni dodir vraća na početak taba, a Android Nazad na tabu Kartice ili Transakcije vodi na Početnu. Početna jednim pozivom: pozdrav po dobu dana, ukupan balans po valuti s okom koje sakriva iznose, brze akcije, karusel otvorenih kartica, zadnjih 5 transakcija i "Usluge" s omiljenim primaocima. Povlačenje nadolje je osvježava, a sama se osvježi i poslije slanja novca i promjene kartice. U zajedničkom paketu iznos i balans kartice mogu biti sakriveni, valuta može biti manja od iznosa, a datum ima oblik "Danas, 14:22". Prije PR-a sam Početnu uporedio s dizajnom mjeru po mjeru u obje teme i popravio avatar u tamnoj temi, veličinu valute, datum u redu transakcije, boju tačaka karusela, gradijent kartice balansa, visinu zaglavlja i prazna stanja (kartica s isprekidanom ivicom i kartica bez transakcija). Šest razlika u starijim zajedničkim komponentama (boja ikone poslane transakcije, visina reda, razdjelnik, sjena kartica, "Sve ›" i tekst dugmeta) ide u zaseban PR. 22 nova testa.
- Problemi/blokade: Poslije uvođenja trake je palo 7 postojećih testova, jer testni ekran od 600 piksela visine nije imao mjesta za traku. Uži testni ekran je pokazao lažne preklope, jer testni font crta svaki znak kao kvadrat. Tab pamti otvorene ekrane, pa bi "Na početnu" poslije slanja ostavilo potvrdu u tabu Transakcije. Balans na Početnoj se nije osvježio dok je korisnik bio na drugom tabu. Omiljeni primaoci su do sada imali ulaz samo s privremenog dugmeta, a dizajn ih uopšte nema.
- Rjesenje/odluke: Testovi rade na visini telefona iz dizajna (844), a širina ostaje testna. "Na početnu" prvo vrati tab na njegov prvi ekran, pa prelazi na Početnu. Provjereno: sa starim ponašanjem test pada. Riverpod pauzira podatke taba koji se ne vidi, pa se balans učita čim se Početna prikaže, a test to provjerava kroz pravi tok slanja i povratka. Tab Obavijesti, "Zatraži", "Asistent", štednja i budžet se ne prikazuju dok ne rade. Ekran otvoren s Početne ostaje u tabu Početna. Bez aktivne kartice su sive i "Pošalji" i "QR", s jednim razlogom ispod. Brze akcije su raširene preko cijele širine, a kartica ostaje iz paketa. Omiljeni primaoci su prva pločica "Usluga". "QR" otvara QR za primanje, jer je skener već u formi slanja. Tekst praznog stanja ne obećava "besplatnu karticu za par sekundi", jer kartica traži broj i kod iz emaila. Ručni pregled ide na Windowsu i Androidu.
- Sljedece: Release sprinta 1, pa audit trag (task 17) na početku sprinta 2.

### [2026-11-29] Zajedničke komponente usklađene s dizajnom
- Kontekst: Treći dio taska 16. Kad sam Početnu uporedio s dizajnom mjeru po mjeru, šest razlika nije bilo na Početnoj, nego u starijim zajedničkim komponentama koje koriste i historija, detalji kartice i forme. Zato su išle u zaseban PR, da regresije ne uđu u isti diff kao Početna.
- Danas uradjeno: Ikona poslane transakcije je neutralna (siva), a primljena ostaje zelena. Naslov i iznos u redu transakcije imaju visinu reda 20. Paneli, pločice Usluga i kartica bez transakcija imaju blagu sjenu kartice iz dizajna. Lista i redovi podataka imaju svaki svoj razdjelnik, kao u dizajnu, i u tamnoj temi. "Sve ›" ima manju strelicu s razmakom 2. Dugmad na mobilnoj imaju tekst 15, a manja dugmad ("Nova", akcije praznog stanja historije) i desktop ostaju 14. Greška sljedeće stranice liste je mala kartica s naslovom, porukom servera i "Pokušaj". Pločice akcija na detaljima kartice imaju sjenu, a čipovi smjera su istim redom kao u historiji. 10 novih testova.
- Problemi/blokade: Panel s redovima je služio i za liste i za detalje, a dizajn im daje različite razdjelnike. Kartica iz teme je zajednička s desktop prijavom, pa sjena u temi ne bi ostala samo na mobilnoj. Testovi boja u tamnoj temi su prvo čitali svijetlu boju, jer aplikacija animira promjenu teme.
- Rjesenje/odluke: Panel ima oblik za listu i oblik za redove podataka. Sjena se dodaje oko kartice Usluga, a tema kartice ostaje ista. Testovi čekaju da animacija teme završi. Tekst dugmeta zavisi od visine dugmeta, pa desktop ostaje kako jeste. Pregled je pokazao da ekrani kartica i historije iz ranijih taskova imaju još razlika (zaglavlja, razmaci, učitavanje kao skeleton, status u redu). One su zapisane i idu u poseban task, da ovaj PR ostane mali.
- Sljedece: Usklađivanje ekrana kartica i historije s dizajnom (task 16a), ručni pregled na Androidu i Windowsu, pa release sprinta 1.

### [2026-11-29] Zajednički dijelovi za usklađivanje ekrana s dizajnom
- Kontekst: Prvi dio taska 16a. Ekrani kartica i historije iz ranijih taskova imaju više razlika od dizajna nego što je bilo zapisano: pregled mjeru po mjeru našao je još 40, a mnoge su u zajedničkim dijelovima (tema, prazna stanja, polje pretrage, dugmad). Zato prvo idu zajednički dijelovi, a ekrani u sljedeća dva PR-a.
- Danas uradjeno: Podekrani mobilne imaju zaglavlje iz dizajna, s naslovom u sredini i tankom strelicom nazad. Ide kroz temu, pa ga dobija svaki podekran bez izmjene ekrana, a desktop zaglavlje ostaje isto. Onemogućeno dugme je sivo s ivicom, kako dizajn sistem traži, u obje aplikacije. Tačka neutralnog statusa ("Poništeno") ima boju iz dizajna. U zajedničkom paketu su novi status u redu liste (tačka i riječ bez podloge), skeleton za učitavanje u punim bojama, prazno stanje i greška preko cijelog ekrana (veći naslov i poruka, sadržaj malo podignut), ikona lijevo u polju, "(opciono)" tanje od labele, ikona u dugmetu forme i u dugmetu potvrde i datum sa zarezom. Pretraga ima lupu lijevo i X koji briše tekst. Dugme forme dok šalje ostaje crveno s ikonom koja se okreće i tekstom, a ne sivo kao neaktivno. Tekst u svim poljima stoji 16 piksela od ivice, kao u dizajnu. Manja dugmad (44 i 40) više nisu spuštena za dodirnu površinu, a "Pokušaj ponovo" u dijelu ekrana je malo dugme. 27 novih testova.
- Problemi/blokade: Tekst pretrage je počinjao 4 piksela dalje nego u dizajnu, jer Material 3 sam dodaje razmak između ikone i teksta, a tekst običnih polja 20 umjesto 16 zbog razmaka za labelu u ivici, koju ne koristimo. Dugme s ikonom i dugim tekstom se prelivalo. S novom ivicom onemogućenog dugmeta je dugme koje šalje izgledalo kao neaktivno. Testovi boja u tamnoj temi su opet čitali svijetlu boju zbog animacije teme. Pregled je našao i ponovljen kod: isti red ikone i teksta u tri dugmeta i isti raspored u praznom stanju i grešci.
- Rjesenje/odluke: Razmak iza ikone je manji za tih 4 piksela, razmak za labelu u ivici je 0, a testovi mjere gdje tekst počinje. Dugmad s ikonom koriste Flutterovo dugme s ikonom, koje dug tekst lomi kao i dugme bez ikone. Prazno stanje i greška preko ekrana dijele jedan raspored. Dugme koje šalje zadržava svoj tekst, a ne piše "Šaljem…", jer isto dugme služi prijavi, registraciji i slanju. Testovi mijenjaju temu bez animacije. Zaglavlje je samo u mobilnoj temi, jer desktop ima svoj raspored. Nova stanja ne mijenjaju postojeća: prazno stanje i greška u dijelu ekrana ostaju kao do sada, a veći oblik je poseban. Skeleton ima i tamnu varijantu iz dizajna i nema animaciju, jer dizajn sistem kaže "bez shimmera".
- Sljedece: Ekrani kartica, historije i Početne s novim dijelovima (PR B), pa forma slanja, potvrda i detalji transakcije (PR C).

### [2026-11-29] Ekrani kartica, historije i Početne po dizajnu
- Kontekst: Drugi dio taska 16a. Zajednički dijelovi iz prvog PR-a (status u redu, skeleton, stanja preko ekrana) sada ulaze u ekrane kartica, historije, Početne i omiljenih, uz razmake i zaglavlja koji su se razlikovali od dizajna.
- Danas uradjeno: Tabovi Kartice i Transakcije nemaju gornju traku, nego veliki naslov u sadržaju kao Početna. Lista kartica ima "Nova" na mjestu iz dizajna, broj "3 virtuelne kartice", praznu listu s isprekidanom karticom i grešku preko ekrana. Detalji kartice imaju razmake iz dizajna, a onemogućena pločica sivu ikonu. Historija ima dugme "+" za slanje, zaglavlje dana manjim slovima, čipove filtera s kalendarom i strelicom, a aktivan filter X. Status transakcije stoji u istom redu s vremenom. Svako učitavanje je skeleton umjesto spinnera, a sljedeća stranica liste kartica s dva reda. Prazna historija ima tekst iz dizajn sistema, bez "uplata i isplata". Polja "(opciono)" imaju tanji dodatak u labeli. Dugme "+" i dugmad greške i nepovratne potvrde više nemaju providan sloj kad se pritisnu, a "Pokušaj ponovo" pod mišem dobija blagu crvenu podlogu. 22 nova testa.
- Problemi/blokade: Naslovi tabova su bili i u donjoj traci, pa su testovi koji su tražili naslov u gornjoj traci pali. Ikona kartice je i u traci, pa je test prazne liste našao dvije. Test s namjerno sporim odgovorom servera je zaustavio drugi test, jer je i odgovor bez kašnjenja čekao na testni sat.
- Rjesenje/odluke: Testovi traže sam ekran, a ne naslov. Kašnjenje odgovora u testu postoji samo kad ga test zada. Zaglavlje taba je jedan zajednički dio za oba taba, a prazna lista kartica koristi isti raspored kao ostala stanja preko ekrana, samo s većim razmacima. Kad nema kartica ili se nisu učitale, zaglavlje je samo naslov, kao u dizajnu. Pločice na detaljima kartice su iste visine i kad se tekst prelomi, a test bez te popravke pada. Skeleton kartica ima veličinu kartice iz paketa (300 × 190), pa se lista ne pomjera kad kartice stignu. Poruka greške ostaje ona sa servera, a čip perioda pokazuje raspon datuma, jer je filter raspon. Kad sljedeća stranica ne stigne, ostaje samo kartica greške.
- Sljedece: Forma slanja, potvrda i detalji transakcije (PR C), pa release sprinta 1.

### [2026-11-30] Forma slanja, potvrda i detalji transakcije po dizajnu
- Kontekst: Treći i zadnji dio taska 16a. Forma slanja novca, dijalog potvrde i detalji transakcije su još imali oblik iz taska 15: obično polje iznosa, padajući izbor kartice, "Promijeni" kao tekst, spinner pri učitavanju i detalje bez zaglavne kartice.
- Danas uradjeno: Izbor kartice je red s malom karticom u njenoj boji, nazivom i dostupnim iznosom, a dodir otvara meni. Iznos je kartica s velikim brojem, valutom u pilu i brzim sumama u njoj. Izabran primalac ima crveni okvir i X, a red omiljenih ostaje ispod i kad je primalac izabran, s označenim izabranim. "Nastavi" ima strelicu i stoji na dnu ekrana. Potvrda ima red "Datum", savjet "Novac stiže odmah." i dugmad jedno ispod drugog: "Potvrdi i pošalji" sa štitom i "Uredi". Detalji transakcije imaju zaglavnu karticu s avatarom, imenom, iznosom i statusom, datum sa zarezom ("04.05.2026, 09:15") i red "Primalac" ili "Pošiljalac" umjesto reda "Smjer". Učitavanje je skeleton, a greška i ekran bez kartice su stanja preko ekrana. Savjet bez podloge i stil podnaslova su sada po jedan zajednički dio. Provjerio sam da svaki novi dio iz prvog PR-a taska ima korisnika u kodu. 17 novih testova.
- Problemi/blokade: Polje iznosa bez okvira je i dalje dobijalo visinu 48 i razmak 16 iz teme. Deblja ivica greške bi povećala karticu iznosa za 2 piksela. "Potvrdi i pošalji" sa štitom ne stane u pola širine dijaloga. Dugme na dnu ne smije pobjeći ispod tastature ni prekriti napomenu na niskom ekranu.
- Rjesenje/odluke: Polje iznosa poništava visinu, razmak i ivice iz teme. Kod greške je razmak u kartici manji za onoliko koliko je ivica deblja, a test mjeri da je kartica iste visine. Dugmad potvrde su jedno ispod drugog, a drugo se zove "Uredi", jer vraća na formu. Forma je obična lista, a samo dugme popuni ostatak visine, pa je na dnu kad ima mjesta, a 16 ispod napomene kad ga nema. Za svaku od pet glavnih tvrdnji test bez popravke pada. Red "Smjer" je uklonjen, jer smjer već kažu predznak iznosa i "Sa kartice" ili "Na karticu". Ostale razlike od dizajna (nema "1/2", "Podijeli" ni naziva kartice u detaljima) su zapisane uz razlog.
- Sljedece: Release sprinta 1 (`development` → `main`) i provjera cijelog projekta naspram uputa.

### [2026-11-30] Ista visina dugmadi na Windowsu i Androidu
- Kontekst: Pri usklađivanju s dizajnom sam primijetio da tema ne kaže kolika je gustina kontrola. Flutter tada na Windowsu i macOS-u sam uzima kompaktnu gustinu, pa je svako dugme 8 piksela niže od dizajna (mobilna 48 → 40, admin 40 → 32). Windows build je ono što se predaje, pa bi profesor vidio niža dugmad nego što su u dizajnu i na Androidu.
- Danas uradjeno: Tema ima standardnu gustinu na svim platformama. Test glumi Windows i macOS i mjeri dugme mobilne i desktop teme.
- Problemi/blokade: Testovi se pokreću kao Android, pa razliku nikad nisu vidjeli. Test s dvije teme je prvo čitao visinu prethodne teme, jer aplikacija animira promjenu teme.
- Rjesenje/odluke: Jedan red u zajedničkoj temi, a test bez njega pada (gustina −2 i dugme 40 umjesto 48). Na Androidu se ništa ne mijenja. Test mijenja temu bez animacije.
- Sljedece: Release sprinta 1 (`development` → `main`) i provjera cijelog projekta naspram uputa.

### [2026-12-01] Novac s izgubljene ili ukradene kartice
- Kontekst: Provjera projekta naspram uputa je našla slijepu ulicu. Kartica prijavljena kao izgubljena ili ukradena više nema izlaz, prenos ide samo s aktivne kartice, a admin ne može zatvoriti karticu dok na njoj ima novca. Novac je tako ostajao tamo zauvijek, a Početna ga je i dalje brojala.
- Danas uradjeno: Vlasnik na detaljima izgubljene ili ukradene kartice ima "Prebaci balans". Bira svoju aktivnu karticu u istoj valuti i potvrđuje u dijalogu, a cijeli balans prelazi na nju. Pravilo da se balans prebacuje samo s izgubljene ili ukradene kartice je u state machine kartice. Knjiženje dijeli kod s običnim prenosom: jedna transakcija baze, audit sa starim i novim balansom i provjera dva istovremena zahtjeva. Novi tip transakcije "Prenos između mojih kartica" ulazi kroz migraciju. Worker za njega piše jednu notifikaciju vlasniku umjesto dvije. Bez aktivne kartice iste valute dugme je onemogućeno, uz razlog i "Dodaj karticu". Poslije prebacivanja admin zatvara karticu. "Dodaj karticu" pored razloga poštuje granicu od pet otvorenih kartica, kao lista kartica. 27 novih testova na backendu i 9 na mobilnoj.
- Problemi/blokade: Historija je pretpostavljala da sam u transakciji ili pošiljalac ili primalac. Kod prenosa između mojih kartica sam oboje, pa bi ciljna kartica pokazala prenos kao poslan, a filter "Primljeno" ga ne bi našao. Na Početnoj bi isti prenos izgledao kao odliv, iako se ukupan balans ne mijenja.
- Rjesenje/odluke: Historija sada zna s koje strane gledam: na izvornoj kartici je prenos poslan, na ciljnoj primljen, a bez filtera kartice poslan. Za sve dosadašnje transakcije to je isto kao prije, jer u bazi nijedna nema istog pošiljaoca i primaoca (provjereno upitom). Van historije kartice mobilna pokazuje prenos bez predznaka, s ikonom prenosa i nazivom tipa umjesto imena, a u detaljima obje kartice, bez "Dodaj u omiljene". Prebacuje se cijeli balans, jer kartica poslije ostaje na 0 i može se zatvoriti. Blokirana kartica ne ulazi u pravilo, jer je vlasnik ili admin mogu deblokirati. Notifikacija koristi postojeći tip, pa se ograničenje kolone ne mijenja. Dva istovremena prebacivanja i prevod historije su testirani nad pravim SQL Serverom.
- Sljedece: Mali PR za preostale nalaze provjere, ponovna provjera naspram uputa i release sprinta 1.

### [2026-12-03] Ostaci provjere naspram uputa
- Kontekst: Provjera projekta naspram uputa i pregled prethodnog PR-a su ostavili nekoliko sitnih stvari prije release-a sprinta 1. Upute traže da nema copy-paste ostataka ni šablona, a da nedostupna akcija bude onemogućena uz objašnjenje.
- Danas uradjeno: Poruke za kod statusa i tipa transakcije imaju svoj primjer, umjesto "Expired" prepisanog sa statusa kartice. Opis u auditu prebacivanja balansa nosi naziv statusa ("Izgubljena"), a ne kod. Tema više ne ispisuje grešku skladišta u konzolu. "Dodaj virtuelnu karticu" na formi slanja bez aktivne kartice poštuje granicu od pet otvorenih kartica, kao lista kartica i Početna. Prazan test iz Flutter šablona je uklonjen iz iOS i macOS projekta.
- Problemi/blokade: Prazno stanje je akciju bez funkcije sakrivalo, a ovdje je trebala ostati vidljiva i onemogućena, s razlogom ispod. Test iz šablona nije samo fajl: na njega se vežu Xcode projekat, šema i CocoaPods.
- Rjesenje/odluke: Prazno stanje sada pokazuje onemogućenu akciju i razlog ispod nje. Nijedan postojeći ekran ne mijenja izgled, jer svi daju akciju s funkcijom. Test target je uklonjen iz oba projekta, šema i Podfile-a, a projekti se i dalje čitaju (`plutil`, `xcodebuild -list`).
- Sljedece: Ponovna provjera naspram uputa i release sprinta 1.

### [2026-12-04] Komentari, konfiguracija i greške objave
- Kontekst: Ponovna provjera projekta naspram uputa prije release-a sprinta 1 je našla zastarjele komentare, ostatke šablona i nekoliko mjesta u konfiguraciji koja ne prate pravilo "sve iz .env".
- Danas uradjeno: Komentari redova u modelu poruka više ne kažu da consumer ne postoji, a komentari o budućim taskovima su uklonjeni. Iz Android gradle-a i Windows CMake-a su uklonjeni TODO-i iz šablona. Portovi web sučelja RabbitMQ-a i Mailpita dolaze iz `.env`, API i Worker se sami ponovo pokreću ako padnu, a AI varijable su izbačene iz `.env.example` dok ih chatbot ne bude čitao. Registracija i prijava nepotvrđenim računom više ne vraćaju 500 kad RabbitMQ ne radi, isto kao kartice i reset lozinke. Worker u logu ostavlja i samu grešku kad poruka ode u red neisporučenih.
- Problemi/blokade: Kad red nije bio dostupan, registracija je snimala korisnika, a vraćala grešku, pa je korisnik mislio da račun nije napravljen.
- Rjesenje/odluke: Objava koda poslije snimanja hvata grešku i ostavlja je u logu, a novi kod korisnik dobija kroz prijavu. Development ostaje i u Dockeru zbog Swaggera, jer middleware ni tada ne vraća stack trace (zapisano u README). README objašnjava i zašto se pokušaj unosa koda snima odvojeno.
- Sljedece: Filter perioda po lokalnom danu, pa release sprinta 1.

### [2026-12-04] Filter perioda po lokalnom danu
- Kontekst: Historija grupiše transakcije po lokalnom danu, a filter perioda je server računao po UTC danima. Transakcija iz 00:30 po našem vremenu je tako stajala pod "Danas", a filter "danas" je nije vraćao. README je to opisivao kao poznato ograničenje, a provjera naspram uputa kao grešku u osnovnoj funkcionalnosti.
- Danas uradjeno: Server sada prima granice perioda kao trenutke s vremenskom zonom: početak prvog dana (uključivo) i početak dana poslije zadnjeg (isključivo). Mobilna ih računa iz lokalnog kalendara i šalje u UTC-u. Rečenica o ograničenju je izbačena iz README-a.
- Problemi/blokade: Datum bez vremena ne može reći gdje počinje dan korisnika, a fiksni pomak od jednog sata bi pogriješio ljeti. ASP.NET obično vrijeme iz URL-a sa "Z" pretvara u lokalno vrijeme mašine, pa bi filter na Windowsu opet bio pomjeren.
- Rjesenje/odluke: Granice su `DateTimeOffset`, pa server uvijek poredi UTC trenutke, bez obzira na zonu u kojoj su poslane. Lokalnu ponoć za svaki dan računa telefon, koji zna i za ljetno vrijeme. Testovi pokrivaju granice od-do, pomak +01:00 i čitanje iz URL-a.
- Sljedece: Task 16c, pa release sprinta 1.

### [2026-12-04] Otkazivanje kartice na čekanju
- Kontekst: Kartica dodana, a neaktivirana kodom iz emaila nije imala izlaz. Ni ja kao vlasnik ni admin je nismo mogli zatvoriti, a brojala se u granicu od pet otvorenih kartica. Kartica dodana s pogrešnom valutom ili s izgubljenim kodom je tako zauvijek zauzimala mjesto.
- Danas uradjeno: State machine kartice dobija prelaz iz "na čekanju" u "zatvorena", za vlasnika i za admina. Vlasnik ima rutu za otkazivanje, a admin to radi kroz postojeću promjenu statusa uz razlog. Na mobilnoj, ispod "Aktiviraj karticu", stoji "Otkaži dodavanje" s dijalogom potvrde, a poslije otkazivanja se ekran vraća na listu.
- Problemi/blokade: Trebalo je paziti da vlasnik ne dobije i zatvaranje aktivne ili blokirane kartice, jer tamo može biti novca ili blokada administratora s razlogom.
- Rjesenje/odluke: Dodat je samo jedan novi prelaz, a ostali su isti, što testovi provjeravaju u oba smjera. Kartica se zatvara, a ne briše, pa historija i audit ostaju. Kod iz maila poslije otkazivanja ne radi, jer iz zatvorene kartice nema izlaza. Ista kartica se može ponovo dodati, jer provjera duplikata gleda samo otvorene kartice.
- Sljedece: Ponovna provjera naspram uputa i release sprinta 1.

### [2026-12-06] Audit trag
- Kontekst: Upute traže da se za ključne akcije zna ko je šta uradio, kad i s kojim opisom. Promjene statusa kartice i prenosi su već ostavljali zapis, ali svaki servis ga je slagao sam, s ručno pisanim JSON-om, a admin ga nije imao gdje pogledati. U sprintu 2 trag trebaju i zahtjevi za novac i poništenja.
- Danas uradjeno: Jedan servis za audit, koji zapis samo doda, a snima ga servis akcije u istoj transakciji baze. Kartice i prenosi sada idu kroz njega. Zapis nosi i ID zahtjeva iz headera `X-Correlation-Id`, isti koji API stavlja u log tog zahtjeva. Admin ima listu traga s filterima po akciji, akteru, zapisu i periodu, s pretragom i paginacijom. Tabela je dobila indekse za te filtere.
- Problemi/blokade: Servisi nisu imali pristup ID-u zahtjeva, jer ga je middleware držao samo u logu. Dodavanje u servis trenutnog korisnika bi tražilo izmjenu četrnaest testnih klasa.
- Rjesenje/odluke: Middleware ID ostavlja i u podacima zahtjeva, odakle ga čita samo audit servis. Stare i nove vrijednosti su objekti samo s poljima koja je akcija promijenila, pa lozinke, kodovi i broj kartice ne mogu ući u trag. Format zapisa je ostao isti, što dokazuju postojeći testovi s tačnim JSON-om. Novi testovi provjeravaju da dvije istovremene promjene iste kartice ostave samo jedan zapis i da trag cijelog života kartice nema koda iz emaila.
- Sljedece: Zahtjev za novac (18) i poništenje (19), koji koriste isti trag.

### [2026-12-06] Zahtjevi za novac
- Kontekst: Prijava obećava zahtjeve za novac, poslane i primljene, a upute traže da stanja idu kroz jednu state machine, s pravilima pri prelazu, otkazivanjem i obaveznim razlogom odbijanja. Tabela je postojala od modela baze, ali bez ijednog endpointa.
- Danas uradjeno: Korisnik traži iznos od drugog korisnika, a taj ga prihvata ili odbija s razlogom. Prihvaćen zahtjev plaća u posebnom koraku sa svoje kartice. Onaj ko je tražio može otkazati zahtjev dok nije plaćen ni odbijen. Svi prelazi su u jednoj tabeli (`MoneyRequestStateMachine`) s porukom zašto prelaz nije moguć, a svaki ostavlja zapis u audit tragu. Liste poslanih i primljenih imaju filtere po statusu, periodu i tekstu. Migracija dodaje stanje "otkazan", razlog odbijanja i pravilo jednog otvorenog zahtjeva prema istoj osobi. Seed ima zahtjeve u svih pet stanja. 82 nova testa, od toga tri nad pravim SQL Serverom. Seed za svaki zahtjev koji nije na čekanju ima i audit zapise prelaza, kao da je prošao kroz API.
- Problemi/blokade: Plaćanje pomjera novac, pa mora biti u istoj transakciji baze kao prenos, a servis zahtjeva ne smije zvati servis transakcija koji sam snima. Dva plaćanja istog zahtjeva s dvije različite kartice se ne sudaraju na verziji kartice, pa bi zahtjev mogao biti plaćen dvaput. EF je pri migraciji htio obrisati indeks po podnosiocu, jer je mislio da ga novi indeks pokriva.
- Rjesenje/odluke: Plaćanje je u servisu transakcija, kao prebacivanje balansa izgubljene kartice. Zahtjev se označi plaćenim prije knjiženja, pa ga isto snimanje upiše zajedno s prenosom: bez dovoljno sredstava se ne mijenja ništa i zahtjev ostaje prihvaćen. Status zahtjeva je kontrolna vrijednost pri upisu, pa druga od dvije istovremene akcije dobija poruku umjesto dvostrukog plaćanja. Indeks po podnosiocu je ostao, jer novi indeks pokriva samo otvorene zahtjeve. Plaćanje je poseban korak, a zahtjev nema rok, pa prihvaćen a neplaćen zahtjev podnosilac može otkazati.
- Sljedece: Poruka o promjeni zahtjeva i notifikacija drugoj strani preko Workera.

### [2026-12-06] Notifikacije za zahtjeve za novac
- Kontekst: Zahtjevi za novac su radili kroz API, ali druga strana nije saznavala da joj je neko poslao zahtjev, da ga je prihvatio, odbio ili otkazao. Upute izričito traže da odbijanje ima razlog i šalje notifikaciju.
- Danas uradjeno: Poslije svakog snimanja API objavi poruku o promjeni zahtjeva na novi red `money-request-status`, a Worker iz nje upiše notifikaciju drugoj strani: platilac saznaje za novi i otkazan zahtjev, a podnosilac za prihvaćen i odbijen, s razlogom u tekstu. Ista poruka obrađena dvaput i dalje pravi jednu notifikaciju. Seedane notifikacije zahtjeva idu kroz iste šablone kao Worker, a seed sada ima i obavijest o otkazanom zahtjevu. 16 novih testova. Na compose stacku sam poslao i otkazao jedan zahtjev, a Emir je dobio obje notifikacije.
- Problemi/blokade: Plaćanje je istovremeno prelaz zahtjeva i prenos, a prenos već šalje obavijest objema stranama. Treća notifikacija za isti novac bila bi višak. Seed je pisao iznose drugačije ("45,00 KM") nego Worker ("45,00 BAM"), pa bi seedane i nove notifikacije u istoj listi izgledale različito.
- Rjesenje/odluke: Plaćanje ne šalje poruku o zahtjevu, jer obje strane obavještava poruka o prenosu. Notifikaciju uvijek dobija druga strana, ne onaj ko je akciju uradio. Ako red ne radi, akcija je već snimljena, pa korisnik dobija normalan odgovor, a greška ostaje u logu. Ostale seedane notifikacije nisam dirao.
- Sljedece: Zahtjev za poništenje i admin odluka (19).

### [2026-12-06] Poništenja transakcija
- Kontekst: Prijava obećava da korisnik traži poništenje transakcije, a admin ga na desktopu odobrava ili odbija. Upute kažu da se knjižena transakcija ne otkazuje, nego se novac vraća kroz poseban tok, uz razlog odbijanja i audit. Tabela zahtjeva je postojala od modela baze, ali bez ijednog endpointa.
- Danas uradjeno: Pošiljalac traži poništenje svog prenosa ili plaćenog zahtjeva za novac (najviše 30 dana staro) i navodi razlog. Dok čeka odluku, može ga otkazati. Admin vidi listu sa filterima i detalj sa zahtjevom i originalnom transakcijom (obje strane). Kad odobri, nastaje korektivna transakcija koja vraća novac s kartice primaoca na karticu pošiljaoca, a original dobija status "poništena". Kad odbije, obrazloženje je obavezno. Prelazi su u jednoj tabeli (`ReversalRequestStateMachine`), a svaka akcija ostavlja audit zapis. Migracija dodaje stanje "otkazan" i pravilo da transakcija ima najviše jedan zahtjev koji nije otkazan. Seed ima zahtjeve u sva četiri stanja, s audit zapisima kao da su prošli kroz API. 63 nova testa, od toga četiri nad pravim SQL Serverom.
- Problemi/blokade: Povrat pomjera novac, pa mora biti u istoj transakciji baze kao odluka, a postojeće knjiženje je uvijek objavljivalo poruku o novom prenosu i u audit upisivalo pošiljaoca kao aktera. Za povrat bi to značilo obavijest "primljena uplata" uz obavijest o poništenju, a budžet bi ga kasnije brojao kao trošak. Admin nije učesnik transakcije, pa mu odgovor iz pogleda učesnika ne bi pronašao transakciju.
- Rjesenje/odluke: Knjiženje sam podijelio na dva dijela: samo knjiženje (balansi, transakcija, audit s akterom koji se proslijedi) i dio koji poslije potvrde objavljuje poruku. Prenos, prebacivanje balansa i plaćanje zahtjeva rade isto kao prije, a povrat koristi samo prvi dio, s adminom kao akterom. Ako primalac više nema dovoljno novca ili je kartica zatvorena, ništa se ne mijenja i zahtjev čeka dalje, a admin ga može odbiti. Izgubljena kartica prima povrat, jer vlasnik novac s nje može prebaciti. Odbijen zahtjev je konačan, a poslije otkazanog se smije tražiti ponovo. Dvije istovremene odluke o istom zahtjevu ne mogu obje proći, jer je status zahtjeva kontrolna vrijednost pri upisu.
- Sljedece: Poruka o odluci, notifikacije objema stranama i email podnosiocu preko Workera.

### [2026-12-06] Notifikacije i email za poništenja
- Kontekst: Admin je mogao odobriti ili odbiti zahtjev za poništenje, ali korisnik za odluku nije saznavao, a primalac nije znao da mu je novac skinut. Upute traže da odbijanje ima razlog i šalje notifikaciju, a task traži i email s razlogom.
- Danas uradjeno: Poslije odluke API objavi poruku `ReversalDecided` na novi red `reversal-decided` i mail podnosiocu na red `email`. Worker iz poruke upiše notifikacije: kad je odobreno, podnosilac saznaje da mu je novac vraćen, a primalac originala da mu je skinut s kartice; kad je odbijeno, podnosilac dobija obrazloženje. Seedane notifikacije poništenja idu kroz iste šablone kao Worker. 10 novih testova. Na compose stacku sam odobrio jedan seedani zahtjev i odbio novi: Emir i Tarik su dobili notifikacije, a oba maila su stigla u Mailpit.
- Problemi/blokade: Odobravanje je u servisu transakcija, a odbijanje u servisu zahtjeva, pa bi isti kod za sastavljanje poruke i maila bio na dva mjesta. Worker nema svoj publisher, a slanje maila direktno iz handlera ne bi bilo sigurno kod ponovnog pokušaja: notifikacija se ne ponavlja, a mail bi se poslao dvaput ili nijednom.
- Rjesenje/odluke: Jedna pomoćna klasa iz jednog upita sastavi i poruku i mail, a oba servisa je zovu tek kad je odluka snimljena. Mail sastavlja API, kao kodove za potvrdu, a Worker ga šalje sa svojim ponovnim pokušajima. Ako red ne radi, odluka ostaje snimljena, a greška ide u log. Poruka koja nije odluka, ili odbijanje bez obrazloženja, ide u red neisporučenih umjesto da se tiho potvrdi. Otkazivanje ne šalje ništa, jer nema druge strane.
- Sljedece: Notifikacije kroz API i polling (20).

### [2026-12-06] Notifikacije kroz API i polling
- Kontekst: Worker je od ranije upisivao notifikacije za prenose, kartice, zahtjeve za novac i poništenja, ali ih korisnik nije mogao pročitati. Upute traže pročitano/nepročitano, "označi pročitano" i osvježavanje bez ručnog refresha.
- Danas uradjeno: Četiri rute za prijavljenog korisnika: lista (sa filterom samo nepročitanih), broj nepročitanih, označi jednu i označi sve. Tuđa notifikacija vraća 404, kao da ne postoji. Na mobilnoj je poller koji pita za broj odmah i onda svakih 30 sekundi, staje kad aplikacija ode u pozadinu i odmah osvježi broj kad se vrati. Ekran i badge dolaze u sljedećem tasku. 11 novih backend testova (tri nad pravim SQL Serverom) i 6 na mobilnoj.
- Problemi/blokade: "Označi sve" je trebao biti jedan upit nad bazom, a ne učitavanje svih nepročitanih. Takav upit zaobilazi mjesto koje inače samo upisuje vrijeme izmjene, a baza u memoriji koju koristi većina testova ga uopšte ne podržava. U testu pollera broj je ostajao nula, jer se poller poslije prijave pravi iznova tek kad prođe malo vremena.
- Rjesenje/odluke: Polling, ne SignalR: upute dozvoljavaju oba, a za polling već postoji indeks po korisniku i statusu čitanja. Vrijeme izmjene se kod "označi sve" upisuje u istom upitu, a test za to radi nad pravim SQL Serverom. Već pročitana notifikacija zadržava vrijeme prvog čitanja, i kad je dva zahtjeva označe u isto vrijeme, jer je uslov "nije pročitana" u samom upisu. Poller je u mobilnoj aplikaciji, ne u zajedničkom paketu, jer admin na desktopu nema notifikacija. Čitanje ne ostavlja audit zapis, jer ne mijenja ni novac ni status.
- Sljedece: Mobilni ekrani zahtjeva, poništenja i notifikacija (21).

### [2026-12-07] Zahtjevi za novac na mobilnoj
- Kontekst: Zahtjevi za novac su od 18 radili kroz API i Worker, ali ih korisnik na telefonu nije mogao ni poslati ni vidjeti. Upute traže potvrdu prije nepovratne akcije, sivo dugme uz objašnjenje i odbijanje s razlogom.
- Danas uradjeno: Ekran zahtjeva otvara se iz Usluga na Početnoj, gdje pločica pokazuje koliko primljenih zahtjeva čeka odgovor, i ima tabove "Primljeni" i "Poslani" i filter po statusu. Novi zahtjev se šalje iz forme (od koga, iznos, valuta, poruka) ili preko nove brze akcije "Zatraži". Detalji pokazuju samo akcije koje moja strana u tom statusu smije: platilac prihvata ili odbija s obaveznim razlogom, pa plaća prihvaćen zahtjev izborom kartice iste valute; podnosilac otkazuje zahtjev dok nije plaćen. Plaćen zahtjev vodi na transakciju plaćanja. 23 nova testa na mobilnoj i 3 u zajedničkom paketu.
- Problemi/blokade: Za ekrane zahtjeva nema mockupa u dizajnu, osim pločice i brze akcije. Server odbija zahtjev u valuti u kojoj podnosilac nema aktivnu karticu, a odgovor kartice ne nosi ID valute.
- Rjesenje/odluke: Ekrani su složeni od postojećih dijelova (red historije, zaglavlje detalja transakcije, dijalog prebacivanja balansa za plaćanje, potvrda otkazivanja kartice), a odstupanja su zapisana u dokumentu dizajna. Valuta se bira samo među valutama mojih aktivnih kartica, pa forma ne nudi izbor koji bi server sigurno odbio, a bez aktivne kartice forma se ne otvara. Prihvatanje ne pomjera novac, ali ima potvrdu, jer platilac poslije više ne može odbiti zahtjev. Dijalozi odbijanja i plaćanja sami šalju zahtjev i ostaju otvoreni dok server ne prihvati, pa greška (npr. nedovoljno sredstava) stoji ispod polja, a ne u poruci na dnu ekrana. Zato dijalog u zajedničkom paketu sada zna da zahtjev traje: dugme potvrde ima indikator, a dijalog se tada ne može zatvoriti, da korisnik ne propusti ishod. Pravila dužine razloga su u zajedničkim validatorima, s istim porukama kao na backendu.
- Sljedece: Zahtjev za poništenje iz detalja transakcije (PR B), pa ekran obavijesti s brojem na tabu (PR C).

### [2026-12-08] Poništenje transakcije na mobilnoj
- Kontekst: Od 19 korisnik je mogao tražiti poništenje samo kroz API. Upute traže potvrdu prije nepovratne akcije i sivo dugme uz objašnjenje kad akcija nije dozvoljena.
- Danas uradjeno: Na detaljima transakcije koju sam poslao drugom korisniku (prenos ili plaćen zahtjev za novac) sada stoji do kada se može tražiti poništenje i dugme "Zatraži poništenje". Ono otvara prozor s dna ekrana u kojem se upisuje obrazloženje, a odgovor stiže u Obavijesti. Kad zahtjev postoji, umjesto dugmeta se vidi njegov status, razlog i obrazloženje administratora, a dok čeka može se otkazati uz potvrdu. 12 novih testova na mobilnoj i 7 u zajedničkom paketu.
- Problemi/blokade: Dizajn traži izbor kategorije razloga, rok od 24 sata i odgovor "u roku od 2 radna dana", a server čuva samo obrazloženje, rok je 30 dana, a rok odgovora ne postoji. Prozora s dna ekrana u aplikaciji dosad nije bilo.
- Rjesenje/odluke: Prozor ima samo obrazloženje (10–500 znakova, kao na serveru) i brojač znakova, rok se računa od datuma transakcije, a tekstovi ne obećavaju ništa što sistem ne radi. Prozor je u zajedničkom paketu i koristi isto zatamnjenje ekrana kao dijalozi, a kao dijalozi odbijanja i plaćanja sam šalje zahtjev i zatvara se tek kad server primi, pa greška stoji ispod polja. Pravila (samo pošiljalac, izvršena transakcija, 30 dana, jedan zahtjev) i dalje provjerava server, a ekran ih ponavlja samo da dugme bude sivo uz razlog. Odstupanja od dizajna su zapisana u dokumentu dizajna.
- Sljedece: Ekran obavijesti s brojem nepročitanih na tabu (PR C).

### [2026-12-08] Obavijesti na mobilnoj
- Kontekst: Od 20 je API vraćao obavijesti, a aplikacija je svakih 30 s brojala nepročitane, ali korisnik ih nije imao gdje vidjeti. Upute traže status pročitano/nepročitano, označavanje jedne i svih i osvježavanje bez ručnog refresha.
- Danas uradjeno: Donja traka ima četvrti tab "Obavijesti" s brojem nepročitanih, koji se sam osvježava. Ekran pokazuje obavijesti od najnovije, nepročitane su podebljane i imaju tačku, a filter prikazuje samo nepročitane. Dodir označi obavijest pročitanom i otvori transakciju, zahtjev za novac ili karticu na koju se odnosi, a "Označi sve" sve označi odjednom. 15 novih testova na mobilnoj.
- Problemi/blokade: Ekrana obavijesti nema u dizajnu, osim broja na tabu. Kad broj na tabu počne raditi na svakom ekranu, svaki test ekrana ostavi živ tajmer od 30 s, pa testovi padaju.
- Rjesenje/odluke: Ekran je složen od postojećih dijelova (zaglavlje taba, čipovi, red historije), a izgled je zapisan u dokumentu dizajna. Broj nepročitanih čita okvir aplikacije, pa polling radi na kojem god tabu korisnik bio, a kad javi novu obavijest, i otvorena lista se učita iznova. U testovima ekrana broj se pročita jednom, bez tajmera, a sam polling ima svoje testove. Obavijest o poništenju se samo označi, jer zahtjev za poništenje na telefonu nema svoj ekran.
- Sljedece: Desktop: okvir aplikacije i obrada zahtjeva za poništenje (22).

### [2026-12-10] Okvir admin aplikacije i tabele
- Kontekst: Desktop je od 07 imao samo prijavu i prazan okvir s jednom stavkom menija, a admin moduli (poništenja, korisnici, kartice, transakcije) trebaju isti meni i istu tabelu s filterima, paginacijom i detaljima sa strane. Kod prvog pregleda okvira nađene su sitne razlike u mjerama naspram dizajna, s odlukom da se poprave uz prvi admin ekran.
- Danas uradjeno: Meni admina ima grupe kao u dizajnu (Pregled, Korisnici i kartice, Promet, Sistem), aktivna stavka je puna crvena, a mjere menija i gornje trake su izjednačene s dizajnom. Nastali su dijelovi koje koriste svi admin ekrani: tabela u kartici sa zaglavljem, zebrom, odabranim redom i paginacijom sa servera, red filtera (pretraga, padajuća lista, period) i raspored lista lijevo, detalji desno. Zajednički paket ima pravilo obrazloženja kojim admin odbija zahtjev za poništenje i formater broja s tačkom za hiljade. 12 novih testova na desktopu i 3 u zajedničkom paketu.
- Problemi/blokade: Materialova tabela ima više zaglavlje i redove od dizajna i ne zna za odabran red. Bijeli tekst na aktivnoj stavci tamnog menija ima slab kontrast, a zebra tabele u tamnoj temi iz tabele boja bila je ista kao kartica.
- Rjesenje/odluke: Tabela je napravljena od običnih redova, s mjerama iz dizajna. U meniju su samo moduli koji rade, umjesto sivih stavki bez funkcije, pa se meni puni kako moduli nastaju. Aktivna stavka u tamnoj temi ima tamni tekst kao sva puna crvena dugmad, a zebra uzima boju koju crtaju admin ekrani. Naziv i boja statusa poništenja prešli su u zajednički paket, jer ih sada koriste obje aplikacije. Odstupanja su zapisana u dokumentu dizajna.
- Sljedece: Ekran zahtjeva za poništenje s odobravanjem i odbijanjem (PR B).

### [2026-12-11] Obrada zahtjeva za poništenje na desktopu
- Kontekst: Od 19 korisnik može tražiti poništenje transakcije, a API ima listu, detalje, odobravanje i odbijanje za admina. Admin te zahtjeve do sada nije imao gdje vidjeti, a okvir i tabela iz prethodnog koraka čekali su prvi pravi ekran.
- Danas uradjeno: Meni ima stavku "Poništenja" u grupi Promet s brojem zahtjeva na čekanju, koji se sam osvježava svakih 30 s. Ekran pokazuje tabelu zahtjeva (podrazumijevano na čekanju) s pretragom, statusom, periodom i paginacijom sa servera, a klik na red otvara detalje desno: ko traži i zašto, originalna transakcija s obje strane i odluka. Odobravanje ima potvrdu sa sažetkom povrata novca, a odbijanje traži obrazloženje od 5 do 500 znakova. Poslije odluke red, detalji i broj u meniju se promijene bez ponovnog učitavanja, a kad stigne novi zahtjev, tabela se sama učita iznova. Za već odlučen zahtjev dugmad su onemogućena, uz objašnjenje. 18 novih testova na desktopu.
- Problemi/blokade: Ekrana poništenja nema u dizajnu. Testovi su crtali tekst testnim fontom, pa nisu vidjeli da se status u uskoj tabeli na najmanjem prozoru (1280 px, s otvorenim detaljima) ne može prikazati. Dva admina mogu istovremeno odlučivati o istom zahtjevu.
- Rjesenje/odluke: Ekran je složen od dizajna korisnika (tabela i detalji sa strane), praznog stanja, dijaloga s greškom i greške stranice, a izgled je zapisan u dokumentu dizajna. Testovi desktopa sada crtaju pravim fontom, kolone su preraspoređene, a datum u tabeli je bez sata. Drugi admin dobija poruku servera u dijalogu, a kad je zatvori, detalji i lista se učitaju iznova. Odobren red ostaje na listi "na čekanju" s novim statusom do sljedećeg učitavanja, da admin vidi šta je upravo uradio.
- Sljedece: Ručna provjera na Windowsu protiv Docker API-ja, pa admin dashboard i moduli korisnika i kartica.

### [2026-12-12] Trajni nalozi: API i state machine
- Kontekst: Prijava obećava zakazane i ponavljajuće transfere koje korisnik može pauzirati i otkazati, a admin nadzirati. Tabele i seed postoje od početka, ali API ih nije koristio. Upute posebno traže state machine i ispravan proračun kraja mjeseca.
- Danas uradjeno: Korisnik pravi jednokratni, dnevni, sedmični ili mjesečni nalog, mijenja ga, pauzira, nastavlja i otkazuje, i vidi historiju pokušaja. Admin ima listu svih naloga s filterima i historiju pokušaja, samo za čitanje. Statusi idu kroz novu state machine, uz novo stanje "neuspio" za nalog koji tri puta zaredom nije prošao. Kad se kartica blokira, prijavi kao izgubljena ili ukradena ili zatvori, njeni aktivni nalozi se pauziraju. 88 novih testova.
- Problemi/blokade: Mjesečni nalog za 31. ne smije poslije februara ostati na 28. Datumi termina su lokalni dani, a server čuva UTC, pa bi 08:00 bez zone ljeti i zimi bilo različito lokalno vrijeme.
- Rjesenje/odluke: Svaki mjesečni termin se računa od datuma početka, a ne od prethodnog termina, pa nalog ide 31. januar, 28. februar, 31. mart. Termin je 08:00 po sarajevskom vremenu, a u bazi je odgovarajući UTC trenutak. Pravilo je jedna čista funkcija koju će koristiti i Worker. Nastavak poslije pauze ne nadoknađuje propuštene termine, a deblokiranje kartice ne nastavlja naloge samo od sebe, jer nastavak opet pomjera novac.
- Sljedece: Worker izvršava dospjele naloge (24).

### [2026-12-15] Worker izvršava trajne naloge
- Kontekst: Od 23 korisnik pravi trajne naloge, ali ih niko nije izvršavao. Upute traže da Worker radi stvaran posao preko RabbitMQ-a, eksplicitnu transakciju i ispravan kraj mjeseca, a prijava historiju pokušaja i obavijest o ishodu.
- Danas uradjeno: Zakazivač u Workeru svaki minut nađe dospjele aktivne naloge i za svaki objavi poruku u novi red, a consumer nalog izvrši. Uspjeh pravi prenos, zapis pokušaja, sljedeći termin (ili završava nalog) i obavještava vlasnika, a primalac dobija "Primljena uplata". Neuspjeh (npr. nedovoljno sredstava) zapisuje razlog bez promjene balansa i pokušava ponovo za sat, a poslije trećeg puta nalog prelazi u "neuspio". Objava poruka se preselila u zajednički projekat, pa je koriste i API i Worker. Dok Worker plaća termin, istovremena izmjena naloga dobija poruku o konfliktu, umjesto da vrati već plaćen termin. 20 novih testova, od toga 9 nad pravim SQL Serverom.
- Problemi/blokade: Dva Workera ili ista poruka dvaput ne smiju platiti isti termin dva puta. Baza u memoriji ne zna za uslovni UPDATE, a servis knjiženja traži prijavljenog korisnika, kojeg u Workeru nema.
- Rjesenje/odluke: Izvršenje prvo "preuzme" nalog jednim uslovnim UPDATE-om u transakciji (aktivan i s istim terminom kao u poruci), pa drugi pokušaj čeka zaključan red i ne nađe ništa. Test to provjerava s dva istovremena izvršenja na SQL Serveru. Pregled je našao još dva slučaja: zakašnjeli termin je dobijao četiri pokušaja umjesto tri, a izmjena naloga pročitana prije plaćanja mogla je vratiti već plaćen termin. Sada se sljedeći termin računa i od dana zadnjeg pokušaja, a termin naloga je postao concurrency token (migracija bez SQL-a, samo model). Knjiženje ide kroz isti servis kao ručni prenos, a izvršenje naloga prijavljenog korisnika ne čita. Notifikacija vlasniku je u istoj transakciji, da se ne izgubi kad se obrada ponovi. Propušteni termini se ne nadoknađuju, a plaćanje naloga se ne može poništiti.
- Sljedece: Ručna provjera na compose stacku, pa budžet i anomalije (26, 27), koji trajne naloge vide kroz isti događaj o transakciji.

### [2026-12-16] Štednja: API
- Kontekst: Tabele ciljeva štednje i kretanja postoje od početka, sa seedom, ali ih API nije koristio. Prijava obećava ciljeve s rokom, uplatu, povlačenje i napredak, a upute traže eksplicitnu transakciju i proračune na serveru.
- Danas uradjeno: Korisnik pravi, mijenja i briše ciljeve, uplaćuje na njih sa svoje kartice i povlači nazad, i vidi historiju kretanja. Napredak (procenat, preostalo, dani do roka) računa server. Kad cilj prvi put dostigne iznos, Worker vlasniku napiše obavijest. 30 novih testova, od toga 3 nad pravim SQL Serverom.
- Problemi/blokade: Dvije uplate na isti cilj u isto vrijeme pročitaju isto stanje, pa bi druga prepisala prvu. Procenat zaokružen na najbliži broj bi za 999,99 od 1.000 pokazao 100 % prije nego što je cilj dostignut. Brisanje cilja na kojem ima novca bi ostavilo novac "nigdje". Pregled koda je našao i da brisanje praznog cilja usred uplate prolazi, jer prvo rješenje (stanje cilja kao concurrency token) ne vidi meko brisanje.
- Rjesenje/odluke: Cilj je dobio verziju reda, kao i kartica, pa svaka istovremena izmjena istog cilja (uplata, izmjena, brisanje) dobija poruku da pokuša ponovo. Procenat se zaokružuje nadolje. Cilj s novcem se ne briše dok se novac ne povuče, a obavijest o dostizanju ide samo prvi put, i kad cilj korisnik smanji ispod uštede. Uplata nije prenos, pa je budžet neće brojati kao trošak.
- Sljedece: Kategorije i mjesečni budžet (26), pa detekcija anomalija (27).

### [2026-12-16] Kategorije i mjesečni budžet
- Kontekst: Transakcije su od početka imale kategoriju, a baza budžete sa seedom, ali korisnik nije mogao postaviti limit ni vidjeti potrošnju, a Worker nije upozoravao. Upute traže agregaciju jednim GroupBy upitom i da Worker radi stvaran posao.
- Danas uradjeno: Korisnik dodjeljuje kategoriju svom trošku i poslije prenosa, postavlja mjesečni limit po kategoriji i vidi potrošnju, procenat i stanje (u redu, blizu, prekoračen). Worker na svaku knjiženu ili naknadno kategorisanu transakciju provjeri budžet i upozori pri prvom prelazu u "blizu" i u "prekoračen". 24 nova testa.
- Problemi/blokade: Upozorenje ne smije stizati na svaku transakciju iznad praga, a ponovljena poruka ne smije dati drugo. Plaćanje zahtjeva i trajni nalog nastaju bez kategorije, pa ih budžet ne bi ni vidio. Usput sam zamalo prepisao postojeći request za kategorije s istim imenom. Pregled koda je našao ozbiljniju stvar: upozorenje je nosilo Id iste poruke kao obavijest o prenosu, pa je, zavisno od toga koji red stigne prvi, nestajalo upozorenje ili "Primljena uplata".
- Rjesenje/odluke: Budžet pamti najvišu razinu za koju je vlasnik već upozoren, a nova razina i notifikacija se snimaju zajedno. Dodjela kategorije poslije prenosa šalje posebnu poruku, pa Worker ponovo provjerava budžet. Potrošnja se nikad ne čuva nego računa iz transakcija, a trošak je samo novac koji je otišao drugom korisniku. Novi request ima svoje ime (TransactionCategoryAssignRequest). Upozorenje sada ne nosi Id poruke (ponavljanje i dalje sprečava zapamćena razina), a test pušta istu poruku kroz oba handlera u oba redoslijeda. Kad potrošnja padne ispod praga (npr. poslije poništenja), razina se spušta, pa novi prelaz opet upozorava. Tekst upozorenja navodi mjesec.
- Sljedece: Detekcija anomalija u Workeru (27).

### [2026-12-16] Detekcija anomalija
- Kontekst: Tema je odobrena uz uslov da Torvin ima algoritam za detekciju anomalija u transakcijama i dokument koji ga opisuje. Tabela za skorove postoji od početka, ali je niko nije punio. Upute traže da se svaki signal koji ulazi u skor stvarno koristi.
- Danas uradjeno: Worker za svaki prenos i plaćen zahtjev računa skor iz četiri signala (iznos, učestalost, doba dana, nov primalac) i čuva doprinos svakog. Iznad praga korisnik dobija upozorenje, a admin ima pregled sa filterima. Težine i prag su u .env. Seed ima pet sumnjivih noćnih prenosa i računa skorove istim detektorom. Napisan je i nacrt dokumenta algoritma. 23 nova testa, od toga jedan nad pravim SQL Serverom (upit istorije).
- Problemi/blokade: Medijana iznosa nije nešto što baza vraća bez učitavanja svih transakcija, a upute traže agregate u bazi. Seed pravi neke transakcije u nasumičan sat, pa bi signal vremena za demo bio nepouzdan. Nov korisnik nema obrazac, pa bi mu svaki primalac bio "nov".
- Rjesenje/odluke: Iznos se poredi s prosjekom i devijacijom, koje se računaju iz zbira i zbira kvadrata u jednom upitu. Sumnjivi seed prenosi idu novom korisniku Harunu, pa ih detektor uvijek označi kao velik iznos novom primaocu. Kod novog korisnika vrijeme i primalac se ne računaju, nego samo apsolutni prag iznosa i učestalost. Anomalija ne blokira karticu, samo upozorava, da lažno pozitivan nalaz ne ostavi korisnika bez kartice. Težine su postavljene tako da jedan signal sam nikad nije anomalija.
- Sljedece: Mobilna aplikacija za trajne naloge (28), pa štednja i budžet (29). Desktop prikaz anomalija je u 34.

### [2026-12-20] Trajni nalozi na mobilnoj
- Kontekst: Backend i Worker za trajne naloge rade od 23 i 24, ali korisnik mobilne aplikacije ih nije mogao vidjeti ni napraviti. Upute traže DatePicker za datume i potvrdu prije nepovratne akcije.
- Danas uradjeno: Pločica "Trajni nalozi" u Uslugama s brojem aktivnih naloga, lista s filterom statusa, detalji s historijom svakog pokušaja (uspješan vodi na transakciju, neuspješan pokazuje razlog), pauza, nastavak, izmjena i otkazivanje uz potvrdu. Forma novog naloga i izmjene bira karticu, primaoca, iznos, učestalost i datume kalendarom, i dok korisnik bira pokazuje "Sljedeće izvršenje". Obavijest o izvršenom nalogu sada vodi na njegove detalje. 35 novih testova.
- Problemi/blokade: Sljedeće izvršenje računa server, a forma ga treba prikazati prije snimanja. Pravilo za kraj mjeseca (nalog od 31. ide 28. februara pa opet 31. marta) je lako pogriješiti, a Dart nema "dodaj mjesec" koji spušta dan kao C#. Server ne prima novi datum početka za nalog koji je već izvršavan, a pauziran nalog može imati blokiranu karticu.
- Rjesenje/odluke: Pravilo termina sam prepisao u malu čistu funkciju na mobilnoj i testirao istim slučajevima kao backend, umjesto novog endpointa. Poslije snimanja ekran pokazuje termin koji je izračunao server. Datum početka je onemogućen uz objašnjenje kad nalog ima pokušaja, primalac se pri izmjeni ne mijenja (drugi primalac je novi nalog), a pauziran nalog zadržava svoju karticu u izboru. Red liste i zaglavna kartica su isti kao kod zahtjeva za novac, pa sam ih izvukao u zajedničke widgete umjesto kopije.
- Sljedece: Štednja, budžet i dopunjena Početna na mobilnoj (29).

### [2026-12-20] Štednja na mobilnoj
- Kontekst: API štednje radi od 25, ali korisnik mobilne aplikacije nije mogao napraviti cilj ni uplatiti na njega. Dizajn ima samo karticu napretka "Štednja" na Početnoj, a upute traže potvrdu prije pomjeranja novca i DatePicker za datume.
- Danas uradjeno: Kartica "Štednja" na Početnoj pokazuje najbliži cilj s trakom napretka i otvara listu ciljeva s filterom aktivnih i dostignutih. Detalji cilja imaju uplatu i povlačenje s kartice kroz dijalog potvrde, izmjenu, brisanje praznog cilja i historiju kretanja. Forma bira naziv, iznos, valutu i rok kalendarom. Obavijest o dostignutom cilju vodi na njegove detalje. Testovi liste, detalja, forme i kartice na Početnoj.
- Problemi/blokade: Početna je do sada dobijala samo kartice i transakcije, pa bi za karticu štednje morala zvati još jedan endpoint. Uplata ide samo s kartice u valuti cilja, a korisnik može imati kartice u više valuta. Disk je bio skoro pun, pa testovi nad SQL Serverom za novi dio Početne nisu mogli lokalno.
- Rjesenje/odluke: Najbliži cilj (aktivan, najveći procenat, pa raniji rok) bira server i vraća ga u odgovoru Početne, pa je i dalje jedan poziv. Valuta novog cilja se bira samo među valutama mojih aktivnih kartica, a bez kartice forma se ne otvara nego nudi dodavanje kartice. Uplata i povlačenje su sivi uz razlog kad nema kartice u valuti cilja ili je cilj prazan, a cilj s novcem se ne briše dok se novac ne povuče. Testove nad SQL Serverom je pokrenuo CI.
- Sljedece: Budžet na mobilnoj, kartica "Budžet" i kategorija transakcije (29, drugi dio).

### [2026-12-21] Budžet na mobilnoj
- Kontekst: API budžeta i kategorija radi od 26, ali na mobilnoj korisnik nije mogao postaviti limit ni dodijeliti kategoriju trošku, pa budžet nije imao šta brojati. Dizajn ima samo karticu "Budžet" na Početnoj, pored kartice "Štednja".
- Danas uradjeno: Kartica "Budžet · <mjesec>" na Početnoj pokazuje potrošeno, traku u boji stanja i stanje riječju, i otvara listu budžeta po mjesecima sa strelicama za prethodni i sljedeći mjesec. Forma postavlja limit za kategoriju u izabranom mjesecu, mijenja ga i briše budžet uz potvrdu. Na detaljima moje izvršene transakcije koja je trošak bira se kategorija, i izbor se odmah snima. Testovi liste, forme, kategorije i kartice, i backend testovi zbira (jedan nad SQL Serverom).
- Problemi/blokade: Budžeti mogu biti u više valuta, a kursa nema, pa se ne mogu sabrati u jednu karticu. Kategoriju neuspjele ili poništene transakcije server prima, ali je budžet ne broji. Dizajn crta tačku stanja na kartici veću nego u redu liste.
- Rjesenje/odluke: Kartica sabira budžete tekućeg mjeseca u valuti podrazumijevane kartice, a zbir i stanje računa server istim pravilom kao za jedan budžet. Polje kategorije se nudi samo na izvršenom trošku. Oznaka stanja dobila je opcionalnu veličinu tačke, pa kartica prati dizajn, a liste ostaju iste.
- Sljedece: Release sprinta 3, pa sprint 4 (admin, izvještaji, novi izgled prijave i registracije).

### [2026-12-21] Admin API: dashboard, korisnici i nadzor
- Kontekst: Prvi task sprinta 4. Desktop administracija treba dashboard, korisnike s blokiranjem i nadzor zahtjeva za novac, a od ranije je imala samo kartice, poništenja, naloge, audit i anomalije. Pregledom budućih desktop ekrana se pokazalo i da admin nema listu svih transakcija ni detalj kartice, jer su `/transactions` i `/money-requests` samo za korisnika.
- Danas uradjeno: Dashboard jednim pozivom za danas, 7 ili 30 dana (KPI, promet i prethodni period, volumen po danu, posljednje transakcije, "Čeka na obradu"). Lista korisnika s pretragom i statusom, detalj s balansom po valuti, karticama i zadnjim transakcijama, blokiranje uz razlog i aktivacija. Admin lista i detalj transakcija s obje strane i skorom anomalije, nadzor zahtjeva za novac i detalj kartice. Nova kolona posljednje prijave. 15 novih testova, većina nad pravim SQL Serverom.
- Problemi/blokade: Blokiran korisnik je imao potpisan token koji važi do isteka, a opoziv tokena je do sada radio samo za jedan token pri odjavi. Kartice su u više valuta bez kursa, pa se promet ne može sabrati u jedan broj. "Danas" je lokalni dan, a vremena su u bazi u UTC-u, pa grupisanje po datumu u bazi pogriješi oko ponoći i prelaza na ljetno vrijeme. Baza u memoriji iz API testova nema uslovni upis koji blokiranje koristi.
- Rjesenje/odluke: Uz svaki zahtjev server provjerava da li je račun aktivan, odgovor drži u kešu minut, a blokiranje ga briše, pa stari token dobija 401 već na sljedećem zahtjevu, bez nove kolone za verziju tokena. Blokiranje je jedna transakcija: uslovni upis računa (dvije istovremene blokade ne prolaze obje), blokada aktivnih kartica istim putem kao ručna admin blokada (nalozi se pauziraju), audit i email. Aktivacija ne vraća kartice, jer se ne zna koje je admin blokirao ranije. Promet je u BAM, a ostale valute idu kao napomena. Baza grupiše promet po satu, a server sate slaže u lokalne dane. Blokiranje je testirano na SQL Serveru, a API test provjerava 401 sa starim tokenom. Desktop neće imati "Novi korisnik" ni "Uredi", jer upravljanje korisnicima nije u prijavi.
- Sljedece: PDF izvještaji (31), pa desktop ekrani dashboarda i korisnika (33).

### [2026-12-21] PDF izvještaji
- Kontekst: Upute traže na desktopu modul za izvještavanje s najmanje dva PDF izvještaja za preuzimanje i ispis, a prijava obećava pregled sadržaja i zbirova prije generisanja. Ekran izvještaja dolazi u 35, a ovdje je backend.
- Danas uradjeno: Izvještaj transakcija i izvještaj stanja kartica, svaki s pregledom zbirova (JSON) i PDF-om. PDF ima zaglavlje s nazivom, parametrima, vremenom i imenom admina, tabelu čije se zaglavlje ponavlja na svakoj stranici, zbirove i "Stranica x od y". Testovi rendera s dijakriticima, zbirova nad SQL Serverom i ruta kroz API.
- Problemi/blokade: Linux kontejner nema fontove, pa bi slova č, ć, đ, š, ž ispala pogrešno. QuestPDF pravi PDF sinhrono, a ASP.NET ne dozvoljava sinhroni upis u odgovor. Kartice su u više valuta bez kursa. "PDF za prikazani skup" na ekranu transakcija mora dati tačno ono što lista prikazuje.
- Rjesenje/odluke: Font Inter je ugrađen u dll, a sistemski fontovi su isključeni, uz grešku ako nekog slova nema, pa test rendera odmah pokaže problem. PDF se pravi u memoriju i vraća kao fajl, a limit od 10.000 stavki ga drži malim. Izvještaji koriste isti filter kao admin liste (izdvojen da ga dijele). PDF računa zbirove iz redova koje prikazuje, istim grupisanjem kao pregled, pa se tabela i zbirovi ne razilaze ni kad transakcija nastane usred generisanja. Zbirovi su po valuti. Greška za slovo kojeg nema u fontu je uključena samo u testu: u aplikaciji bi emoji u imenu korisnika oborio cijeli izvještaj.
- Sljedece: Desktop ekrani dashboarda i korisnika (33), pa kartice i transakcije s "PDF za prikazani skup" (34).

### [2026-12-21] Obavijesti sa slikom i notifikacija o objavi
- Kontekst: Prijava obećava obavijesti administracije (naslov, tekst, slika, datum i vrijeme objave) koje se vide na mobilnoj, a upute traže da upload slike provjerava MIME tip i magic bytes. Tabela i seed sa slikama postoje od početka, ali nije bilo nijednog endpointa ni uploada u cijelom projektu.
- Danas uradjeno: Admin CRUD obavijesti s multipart formom (pretraga po naslovu, filter objavljeno/zakazano), korisnička lista i detalji samo objavljenih i posebna ruta za sliku. Provjera slike po zaglavlju i po prvim bajtovima (JPEG, PNG, WebP) i najveća veličina iz `.env`. Zakazivač u Workeru i consumer koji svim aktivnim korisnicima jednim snimanjem upiše notifikaciju "Nova obavijest". Seed dobio jednu zakazanu obavijest. 25 novih testova, dva nad pravim SQL Serverom.
- Problemi/blokade: Zakazana obavijest treba notifikaciju tek kad joj dođe vrijeme, a RabbitMQ nema odloženu isporuku bez dodatka. Zakazivač istu obavijest šalje u svakom krugu dok čeka, pa Id poruke ne sprečava duplu notifikaciju. Stare obavijesti u postojećim bazama bi pri prvom startu dobile notifikaciju. Slika ne smije ići u JSON, a mobilna je kešira.
- Rjesenje/odluke: Nova kolona `NotifiedAt`: zakazivač traži obavijesti kojima je došlo vrijeme, a notifikacija nije poslana, i objava odmah ide istim putem. Consumer uslovnim `UPDATE`-om postavi `NotifiedAt` samo jednom, u istoj transakciji s notifikacijama, pa ni dvije poruke ni dva Workera ne prave duplikat. Migracija označava već objavljene obavijesti kao poslane. Tip slike u bazi je onaj iz bajtova, ne onaj koji je poslao klijent. Lista vraća `imageUrl` s verzijom iz vremena izmjene, pa nova slika ne ostaje skrivena iza keša. Objavljenoj obavijesti se datum više ne mijenja, da se ne bi sakrila nakon što su je korisnici vidjeli.
- Sljedece: Desktop ekran obavijesti s uploadom (35) i tab "News" na mobilnoj (36), gdje notifikacija o objavi vodi na detalje.

### [2026-12-22] Desktop: dashboard i korisnici
- Kontekst: Backend za dashboard i korisnike postoji od 30, ali je desktop poslije prijave pokazivao samo pozdrav. Prijava obećava dashboard s KPI-jem, grafikonom prometa i posljednjim transakcijama, i korisnike kao master-details s blokiranjem i aktivacijom.
- Danas uradjeno: Dashboard s pet KPI kartica, prekidačem Danas / 7 dana / 30 dana, grafikonom volumena po danu (tooltip s datumom, iznosom i brojem transakcija), "Čeka na obradu" s prelazom na poništenja i neverifikovane korisnike i četiri posljednje transakcije, uz prazno stanje bez prometa i grešku s ponovnim pokušajem. Ekran Korisnici: tabela s pretragom, statusom i paginacijom na serveru, brojevi registrovanih i aktivnih u zaglavlju, a desno profil s balansom po valuti, karticama i zadnjim transakcijama u dva taba. Blokiranje traži razlog i potvrdu, a aktivacija potvrdu. 23 nova testa.
- Problemi/blokade: Panel detalja i tok dijaloga s greškom servera su do sada živjeli privatno u ekranu Poništenja, a korisnicima treba isto. Model balansa po valuti je postojao samo u mobilnoj. Na najužem prozoru (1280) s otvorenim panelom chip "Neverifikovan" nije stao u kolonu statusa. Dashboard treba otvoriti Korisnike s već izabranim filterom, a filter ekrana koji se još ne vidi Riverpod odmah briše.
- Rjesenje/odluke: Panel i dijalog su izvučeni u zajednički dio desktopa bez promjene ponašanja (testovi Poništenja prolaze nepromijenjeni), a model balansa je premješten u `torvin_core`. Kolone su raspoređene tako da najduži status stane, što pokriva test na 1280 i u tamnoj temi. Filter korisnika traje dok traje prijava, pa ga dashboard postavi prije prelaza, a odjava ga briše. Veze na kartice, transakcije i izvještaje dolaze s tim ekranima, jer dugme bez ekrana nije dozvoljeno.
- Sljedece: Desktop kartice, transakcije, nadzor, audit i anomalije (34).

### [2026-12-22] Desktop: transakcije i PDF za prikazani skup
- Kontekst: Prijava obećava pregled svih transakcija s filterima i PDF izvještaj za prikazani skup, a detekcija anomalija do sada nije bila vidljiva ni na jednom ekranu. Backend za sve to postoji od 27, 30 i 31.
- Danas uradjeno: Ekran Transakcije: filteri perioda, statusa, tipa, korisnika i iznosa, broj i zbir za filter, paginacija na serveru i detalji s obje strane. Označena transakcija ima znak u redu, a u detaljima skor i doprinos svakog signala. "PDF izvještaj" prvo pokaže zbirove, pa pita gdje snimiti fajl. Dashboard ima vezu "Sve transakcije".
- Problemi/blokade: Pretraga je poredila ime i prezime odvojeno, pa "Ime Prezime" nije nalazilo ništa. API klijent je znao čitati samo JSON, a PDF je bajtovi i pravi se duže od običnog odgovora. Tri opisa u audit tragu su sadržala ID, koji se ne smije prikazati. Na prozoru od 1280 svi filteri ne stanu u jedan red.
- Rjesenje/odluke: Pretraga poredi spojeno ime i prezime. Preuzimanje fajla je nova metoda istog klijenta, s dužim čekanjem, a token, 401 i poruke grešaka su zajednički. Lista, zbir i PDF dobijaju upit iz istog objekta filtera, pa izvještaj sadrži tačno ono što je na ekranu. Filteri se šalju na "Primijeni", jer iznos prvo prođe provjeru, a nova stranica ne računa zbir ponovo. Opisi u audit tragu više nemaju ID, a uplata na cilj umjesto njega ima naziv cilja.
- Sljedece: Kartice s promjenom statusa, pa nadzor, audit i anomalije.

### [2026-12-22] Desktop: kartice i promjena statusa
- Kontekst: Prijava traži pregled svih kartica s ručnom promjenom statusa uz razlog, a dashboard je brojao prijavljene kartice bez mjesta na kojem se vide.
- Danas uradjeno: Ekran Kartice s pretragom, statusom i tipom, a desno detalji s balansom, transakcijama i historijom statusa. Status se mijenja kroz dijalog s obaveznim razlogom. Klik na "Prijavljene kartice" otvara izgubljene i ukradene zajedno. Isti filter ima i PDF stanja kartica. Pretraga kartica i audit traga nalazi puno ime.
- Problemi/blokade: Dashboard broji izgubljene i ukradene zajedno, a lista je filtrirala samo jedan status, pa se brojevi ne bi slagali. Historija statusa nema svoju tabelu, nego je u audit tragu, gdje su kodovi umjesto naziva. Panel čiji se detalji ne učitaju nije se mogao zatvoriti.
- Rjesenje/odluke: Novi filter na serveru spaja oba statusa, da paginacija i broj ostanu tačni. Dijalog nudi samo prelaze koje administrator smije napraviti, a server i dalje odlučuje. Kartica s balansom se ne može zatvoriti, pa je ta stavka onemogućena uz objašnjenje. Nazivi statusa u historiji dolaze iz šifarnika. Tabovi, red transakcije i greška panela su sada zajednički dijelovi, jer ih koriste i korisnici i kartice.
- Sljedece: Nadzor zahtjeva i naloga, audit trag i anomalije.

### [2026-12-22] Desktop: zahtjevi, nalozi, audit trag i anomalije
- Kontekst: Administrator nije mogao vidjeti zahtjeve za novac, trajne naloge, audit trag ni anomalije, iako backend za sve to već ima podatke. Vidljive anomalije su i uslov uz koji je tema odobrena.
- Danas uradjeno: Četiri nova ekrana, svaki s filterima, stranicama sa servera i detaljima desno. Trajni nalog ima historiju pokušaja s razlogom neuspjeha. Audit trag pokazuje ko je šta promijenio, sa starom i novom vrijednošću. Anomalije su poredane po skoru, a iz detalja se otvara transakcija ili korisnik. Pretraga nalazi puno ime i na ovim listama.
- Problemi/blokade: Audit čuva kodove i JSON, a u njemu ima i ID-eva, koji ne smiju na ekran. Modeli naloga i status zahtjeva su postojali samo u mobilnoj aplikaciji. Izbor transakcije se gubio pri prelasku na drugi ekran.
- Rjesenje/odluke: Kodovi se prevode na jednom mjestu, prikazuju se samo promijenjena polja, a ID se preskače. Nepoznat kod se ipak prikaže, da zapis ne nestane iz traga. Modeli su premješteni u zajednički paket umjesto da se kopiraju. Četiri ekrana koriste isti okvir liste, jer se razlikuju samo po kolonama i filterima. Izabrana transakcija i korisnik traju do odjave.
- Sljedece: Desktop izvještaji i referentni podaci.

### [2026-12-23] Desktop: referentni podaci
- Kontekst: Upute traže da administrator uređuje sve referentne podatke, a do sada su se šifarnici mijenjali samo kroz API.
- Danas uradjeno: Ekran Referentni podaci sa šest tabova (tipovi i statusi kartica, valute, tipovi i statusi transakcija, kategorije), pretragom, stranicama sa servera, dodavanjem, izmjenom i brisanjem uz potvrdu. Meni ima novu stavku i skrola se na niskom prozoru, a prazan dashboard vodi na "Podesi ref. podatke".
- Problemi/blokade: Liste šifarnika su sortirane od najstarijeg, pa bi nov zapis bio na zadnjoj stranici. Isti redoslijed trebaju padajuće liste u obje aplikacije. Prva stranica se kešira, a ključ keša ne zna za redoslijed. Šifarnici nemaju ista polja: neki imaju kod, neki opis, a valuta simbol.
- Rjesenje/odluke: Novi parametar `newestFirst` šalje samo ovaj ekran i on zaobilazi keš, pa padajuće liste ostaju iste. Jedna tabela i jedna forma rade za svih šest, a šta koji šifarnik ima piše na jednom mjestu. Kod se poslije dodavanja ne mijenja, jer se na njega veže logika. Zapis koji se koristi server ne briše, a razlog ostaje u dijalogu.
- Sljedece: Obavijesti sa slikom na desktopu, pa izvještaji.

### [2026-12-23] Desktop: obavijesti sa slikom
- Kontekst: Backend obavijesti postoji od 21.12, ali ih je administrator mogao dodati samo kroz API. Prijava traži naslov, tekst, sliku i datum i vrijeme objave.
- Danas uradjeno: Ekran Obavijesti s tabelom i malom slikom, pretragom, filterom objavljenih i zakazanih, detaljima desno, dodavanjem, izmjenom i brisanjem uz potvrdu. Objava je odmah ili zakazana preko kalendara i sata. Kalendar je sada na bosanskom.
- Problemi/blokade: API klijent nije znao slati fajl. Slika traži token, pa obično učitavanje slike s adrese ne radi. Server odbija sliku čiji prijavljeni tip nije stvarni, a ekstenzija može lagati. Lista po datumu objave bi novu objavu stavila ispod ranije zakazanih.
- Rjesenje/odluke: Klijent je dobio slanje forme s fajlom, s istim tokenom i istim greškama kao ostali pozivi. Tip slike se čita iz prvih bajtova, kao na serveru. Slika se preuzima kroz isti klijent, a u tabeli se dekodira na malu veličinu. Termin se šalje kao UTC, a objavljenoj obavijesti se datum ne šalje. Administratoru je prva zadnja dodana, a korisnicima ostaje redoslijed po datumu objave. Polje datuma je premješteno iz mobilne u zajednički paket.
- Sljedece: Ekran izvještaja s pregledom, preuzimanjem i ispisom.

### [2026-12-23] Desktop: izvještaji i ispis
- Kontekst: Upute traže najmanje dva PDF izvještaja koji se mogu preuzeti i ispisati, a prijava pregled zbirova prije generisanja. Backend postoji od 31, a desktop je imao samo "PDF izvještaj" na Transakcijama.
- Danas uradjeno: Ekran Izvještaji s izborom Transakcije ili Stanje kartica, parametrima i pregledom zbirova, pa "Preuzmi PDF" i "Ispiši" kroz sistemski dijalog štampača. Dashboard ima dugme "PDF izvještaj". Time desktop ima sve ekrane iz prijave.
- Problemi/blokade: Ispis na Windowsu ne prilagođava stranicu papiru, pa bi položeni izvještaj transakcija bio odsječen na uspravnom papiru. Balans kartice nema historiju, pa izvještaj kartica ne može imati period. Zbirovi i snimanje fajla su postojali samo unutar dijaloga na Transakcijama.
- Rjesenje/odluke: Ispis dobija orijentaciju istu kao PDF sa servera. Izvještaj kartica nema period i piše da je stanje današnje. Pregled i PDF dobijaju isti filter, a dugmad su onemogućena uz razlog dok pregled nije spreman, kad nema podataka i kad ih je previše. Zbirovi, snimanje i filteri iz šifarnika su sada zajednički dijelovi. Paket za ispis je zadnja provjerena verzija, a ne nova glavna izašla prije par dana.
- Sljedece: Obavijesti administracije na mobilnoj (36).

### [2026-12-23] Mobilna: novosti
- Kontekst: Administrator objavljuje obavijesti sa slikom, a korisnik ih na mobilnoj nije mogao vidjeti.
- Danas uradjeno: Na ekranu Obavijesti segment Notifikacije | News, lista s naslovnom slikom, datumom i pretragom po naslovu, ekran detalja i veza s notifikacije o objavi.
- Problemi/blokade: Slika se preuzimala iznova svaki put kad bi se red ponovo prikazao. Ruta slike trazi token, pa `Image.network` nije dolazio u obzir.
- Rjesenje/odluke: Uspjesno preuzeta slika ostaje u memoriji, a greska se ne pamti. Prekidac segmenata je premjesten iz desktop aplikacije u zajednicki paket.
- Sljedece: Provjere i rucni tok, pa novi izgled auth ekrana (36a).

### [2026-12-23] API: novi kod za potvrdu emaila
- Kontekst: Novi izgled prijave ima "Posalji novi kod", a kod se do sada mogao dobiti samo pokusajem prijave.
- Danas uradjeno: Anonimna ruta `POST /auth/resend-verification`, s testovima, i red u README-u zasto je anonimna.
- Problemi/blokade: Ruta bez tokena ne smije odavati koji emailovi postoje.
- Rjesenje/odluke: Uvijek 204, kao kod zaboravljene lozinke. Pauza od 60 s i slanje kroz Worker su isti kod koji koristi i prijava.
- Sljedece: Novi izgled prijave, lozinke i potvrde na mobilnoj.

### [2026-12-23] Mobilna: novi izgled prijave
- Kontekst: Prijava i potvrda emaila su izgledale kao obicne forme. Novi dizajn ima tamni gornji dio s karticom i bijeli dio s formom.
- Danas uradjeno: Novi izgled prijave, zaboravljene lozinke, potvrde emaila i nove lozinke. Na potvrdi emaila radi "Posalji novi kod" s odbrojavanjem.
- Problemi/blokade: Animacija koja se stalno ponavlja je blokirala testove, a link pored labele lozinke se prelijevao na uskom ekranu s vecim tekstom.
- Rjesenje/odluke: Testovi rade s ukljucenim "manje pokreta", kao i uredjaj koji to trazi. Link prelazi u novi red. Zajednicki widgeti su dobili opcione parametre, pa desktop izgleda isto.
- Sljedece: Registracija u 4 koraka.

### [2026-12-23] Mobilna: registracija u cetiri koraka
- Kontekst: Registracija je bila jedna duga forma sa sedam polja. Novi dizajn je dijeli na podatke, racun, lozinku i potvrdu emaila.
- Danas uradjeno: Cetiri koraka s trakom napretka, mjeracem jacine lozinke i telefonom s pozivnim brojem. Uneseno ostaje kad se vratis korak nazad, a zauzeto korisnicko ime vraca na korak na kojem se upisuje.
- Problemi/blokade: Testovi su prolazili, a na slici ekrana su polja bila niza nego u dizajnu, i na prijavi od prosli put. Material crta okvir po sadrzaju, a ne po zadatoj visini.
- Rjesenje/odluke: Visina polja se sada dobija vertikalnim razmakom u temi za prijavu. Na zadnjem koraku dugme ceka svih sest cifara, pa nema greske dok korisnik jos kuca.
- Sljedece: Ikona aplikacije i logo.

### [2026-12-23] Ikona aplikacije i logo
- Kontekst: Aplikacije su imale podrazumijevanu Flutter ikonu, a u adminu je umjesto znaka stajalo slovo "T".
- Danas uradjeno: Nova ikona za Android, iOS i Windows, logo na ekranu pri pokretanju i na prijavi u adminu, znak u sidebaru.
- Problemi/blokade: Alat za ikone se ne moze dodati kao zavisnost jer se sudara s paketom za SVG, a u iOS projekat upise vrijednost u pogresnu postavku.
- Rjesenje/odluke: Alat se pokrece globalno, u repou su samo slike, konfiguracija i generisane ikone. Izmjenu iOS projekta nisam prenio. Logo je u zajednickom paketu jer ga koriste obje aplikacije.
- Sljedece: Rucna provjera novih ekrana na uredjaju.

### [2026-12-23] Nova donja navigacija na mobilnoj
- Kontekst: donja traka je bila zalijepljena za dno, a po novom dizajnu treba plutati iznad sadržaja.
- Danas uradjeno: `TorvinDock` s podlogom aktivnog taba koja klizi, bedžom do 99+, semantikom za čitač ekrana i poštovanjem Reduce Motion. Slanje novca i dodavanje kartice sada idu preko cijelog ekrana.
- Problemi/blokade: kad sadržaj ide iza docka, svaka lista s vlastitim paddingom ostavi zadnji red ispod njega.
- Rjesenje/odluke: jedna ekstenzija `withBottomInset` na skrolovima, a prazna stanja i greške to rade sami u `ScreenStateLayout`.
- Sljedece: ručna provjera na Androidu.

### [2026-12-23] API za AI asistenta
- Kontekst: asistent treba odgovarati iz podataka prijavljenog korisnika, a da modelu ne ode nista tudje ni osjetljivo.
- Danas uradjeno: pitanje, historija i zatvaranje razgovora, klijent za model s vremenskim ogranicenjem i jednim ponovnim pokusajem, dnevni broj pitanja i spisak polja koja se salju u README-u.
- Problemi/blokade: nemam jos pravi kljuc, pa odgovor modela nisam vidio uzivo.
- Rjesenje/odluke: model stoji iza interfejsa i testira se laznim odgovorom. Pitanja o ulaganju odbija server, ne model. Kontekst se skuplja samo po temi pitanja, bez imena i balansa.
- Sljedece: ekran asistenta na mobilnoj.

### [2026-12-23] Rezervni model za asistenta
- Kontekst: besplatan servis ima dnevnu kvotu, a asistent ne bi trebao stati kad se ona potrosi.
- Danas uradjeno: opcioni rezervni servis u `.env`, klijent ga pita tek kad glavni ne odgovori.
- Problemi/blokade: lokalni model jos nisam instalirao, pa je rezerva provjerena samo testovima.
- Rjesenje/odluke: isti format upita za oba servisa, a kljuc glavnog se rezervnom ne salje. Eksterni servis ostaje glavni put.
- Sljedece: kljuc za glavni servis i lokalni model.

### [2026-12-24] Mobilna: asistent Vin
- Kontekst: asistent je imao samo API. Trebao je ekran, ulaz s Početne i lik s imenom Vin.
- Danas uradjeno: razgovor s historijom, prijedlozi pitanja, "Na osnovu" s dugmetom na karticu ili transakciju, nova konverzacija uz potvrdu i animirani Vin koji pokazuje da li razmislja, odgovara ili je doslo do greske.
- Problemi/blokade: model odgovara sporije od ostalih ruta, a klijent je cekao samo 15 sekundi.
- Rjesenje/odluke: samo pitanje asistentu ceka 90 sekundi. Asistent nista ne izvrsava, nego vodi na ekran gdje korisnik sam potvrdi. Avatar se crta iz jedne slike, bez novih paketa.
- Sljedece: provjera na uredjaju u obje teme.

### [2026-12-24] Vin: prikaz odgovora i animacija
- Kontekst: odgovor je bio dug tekst s nabrojanim transakcijama, a animacija je skakala pri promjeni stanja.
- Danas uradjeno: kartice i transakcije ispod odgovora crtaju se kao u ostatku aplikacije, tri tacke dok se ceka, Vin kao ikona na Pocetnoj i meki prijelazi.
- Problemi/blokade: crveni sjaj iza Vina na tamnoj temi je izgledao kao mrlja.
- Rjesenje/odluke: aplikacija sama ucita zapise po ID-u iz odgovora (jedan poziv po vrsti), pa prikaz ne zavisi od onoga sto model napise. Sjaj je uklonjen.
- Sljedece: pregled na uredjaju.

### [2026-12-24] PDF izvod kartice
- Kontekst: korisnik treba izvod jedne kartice za period, s pregledom prije preuzimanja.
- Danas uradjeno: pregled i PDF s pocetnim i krajnjim stanjem, ekran na mobilnoj s brzim periodima, preuzimanje, dijeljenje i ispis, plocica na Pocetnoj i dugme u Transakcijama.
- Problemi/blokade: historija balansa se ne cuva, a stednja mijenja balans a nije transakcija.
- Rjesenje/odluke: stanje se racuna unazad od trenutnog balansa, iz transakcija i pokreta stednje. Ako se kartica promijeni tokom citanja, izvod se cita ponovo.
- Sljedece: proba na uredjaju.

### [2026-12-24] Profil korisnika
- Kontekst: korisnik nije mogao mijenjati svoje podatke, lozinku ni sliku.
- Danas uradjeno: rute `/me`, ekran profila na mobilnoj sa slikom s kamere ili iz galerije, i slika korisnika u admin listi.
- Problemi/blokade: promjena lozinke mora izbaciti druge prijave, a server pamti samo opozvane tokene koje je sam vidio.
- Rjesenje/odluke: racun ima verziju tokena koja raste s lozinkom, a tekuca sesija dobije novi token. Klijent ne odjavljuje zbog 401 za token koji je vec zamijenio.
- Sljedece: slike i u listama primalaca.

### [2026-12-24] Dokumentacija za predaju
- Kontekst: predaja trazi dokumentaciju algoritama u repou, README i ERD koji odgovaraju kodu.
- Danas uradjeno: recommender dokument preseljen u root, ERD uskladjen s modelom i ponovo generisan, README dobio sliku arhitekture, preduslove i korak s .env-tajne.zip.
- Problemi/blokade: ERD nije pratio zadnje migracije (razgovori asistenta i nekoliko kolona).
- Rjesenje/odluke: izvor dijagrama uporedjen s modelom skriptom, tabela po tabela.
- Sljedece: seed, provjera cijelog rada i build.

### [2026-12-24] Novosti na Pocetnoj
- Kontekst: novosti su bile sakrivene iza segmenta na tabu Obavijesti.
- Danas uradjeno: kartica ukupnog balansa je postala prva strana karusela, a iza nje su tri najnovije novosti.
- Problemi/blokade: kartica balansa raste s brojem valuta, pa karusel ne moze imati fiksnu visinu.
- Rjesenje/odluke: obican horizontalni skrol s listanjem po stranama, gdje sve strane dobijaju visinu kartice balansa.
- Sljedece: primaoci sa slikom u asistentu.

### [2026-12-24] Omiljeni primaoci u asistentu
- Kontekst: na pitanje o omiljenim kontaktima Vin nije imao sta prikazati, a primaoci su svuda bili samo inicijali.
- Danas uradjeno: slika primaoca s vlastite liste preko API-ja, nova tema asistenta i redovi primalaca ispod odgovora.
- Problemi/blokade: imena drugih korisnika ne smiju ici modelu.
- Rjesenje/odluke: model dobije samo broj primalaca, a aplikacija ih ucita sama po ID-u zapisa.
- Sljedece: dotjerivanje izgleda prije predaje.

### [2026-12-24] Font i filter cipovi
- Kontekst: vizuelni pregled ekrana je pokazao da neizabrani filteri nemaju vidljiv tekst, a dio tekstova nije u fontu aplikacije.
- Danas uradjeno: font usao u tekstualnu skalu teme, cip dobio dva obicna stila, status u redu liste se prelama.
- Problemi/blokade: testovi su prolazili jer nisu provjeravali boju teksta ni font komponenata.
- Rjesenje/odluke: dodani testovi koji citaju stvarnu boju i font nacrtanog teksta.
- Sljedece: ostale primjedbe na izgled.

### [2026-12-25] Zajednicke komponente izgleda
- Kontekst: novi izgled ekrana trazi iste dijelove na vise mjesta, a dio primjedbi je bio vezan bas za njih.
- Danas uradjeno: dugme nazad i naslov u temi, jedno dugme za dodavanje, nova poruka poslije akcije, dock bez blijedjenja i sjene, valuta u sredini polja iznosa, razmak slova 0.
- Problemi/blokade: dugme u zaglavlju ostavlja ikoni najvise 40, a dizajn trazi kvadrat 44.
- Rjesenje/odluke: kvadrat se crta preko tih granica, a mjesto u rasporedu mu ostaje velicina ikone.
- Sljedece: isti filteri na svim listama.

### [2026-12-25] Filteri i dijalozi
- Kontekst: svaka lista je imala svoj izgled filtera, a popup forme dva nacina zatvaranja.
- Danas uradjeno: isti redoslijed na svim listama (pretraga, segmenti, cipovi, sazetak), filteri u bottom sheetu, filter kartica po valuti na API-ju, forme samo s X i jednim dugmetom.
- Problemi/blokade: pravilo "dijalog s poljima je forma" je bilo pogresno, jer i prebacivanje novca ima polja.
- Rjesenje/odluke: forma se oznacava izricito, a potvrde zadrzavaju dva izbora.
- Sljedece: kartica i ekran Kartice.

### [2026-12-25] Nova kartica i detalji
- Kontekst: kartica iz paketa nije mogla izgledati kao u novom dizajnu, a primarna kartica se nije mogla birati.
- Danas uradjeno: vlastita komponenta kartice, snop i stanja na listi, novi detalji, endpoint za primarnu karticu s testom dva istovremena zahtjeva.
- Problemi/blokade: jedinstveni indeks ne dozvoljava dvije primarne ni na trenutak.
- Rjesenje/odluke: u jednoj transakciji se prvo gasi stara, pa pali nova.
- Sljedece: transakcije i Pocetna.

### [2026-12-25] Transakcije i Pocetna
- Kontekst: red transakcije nije govorio nista o vrsti troska, a Pocetna je imala previse sadrzaja po kartici.
- Danas uradjeno: ikonica kategorije u redu, dani sa zbirom, kategorija pri slanju, nova Pocetna i slika za novost o praznicima.
- Problemi/blokade: zbir zadnjeg dana bi bio pogresan dok se lista ne ucita do kraja.
- Rjesenje/odluke: zbir se pise tek kad je dan sigurno cijeli.
- Sljedece: profil, stednja, budzet i omiljeni primaoci.

### [2026-12-25] Profil, stednja, budzet i omiljeni
- Kontekst: ova cetiri ekrana su ostala u starom izgledu, a omiljeni se mogli dodati samo iz transakcije.
- Danas uradjeno: novi Profil, kartice ciljeva s uplatom, pregled budzeta po mjesecu i dodavanje primaoca s liste.
- Problemi/blokade: zbir vise budzeta server ne racuna, pa se stanje zbira racuna istim pravilom na klijentu.
- Rjesenje/odluke: valute se ne sabiraju.
- Sljedece: Vin, FAQ i animacije.

### [2026-12-25] Cesta pitanja i animacije
- Kontekst: Vin je uvijek nudio ista tri pitanja, a ekrani su se mijenjali bez prelaza.
- Danas uradjeno: rotacija pitanja, stranica cestih pitanja s pretragom, blagi prelazi i pojavljivanje sekcija.
- Problemi/blokade: animacije ne smiju smetati kad su iskljucene na uredjaju.
- Rjesenje/odluke: pitanja i odgovori su fiksni u aplikaciji, a animacije prate postavku uredjaja.
- Sljedece: novi okvir desktop aplikacije.

### [2026-12-25] Novi okvir desktop aplikacije
- Kontekst: meni s punom crvenom stavkom i gornja traka s korisnikom i odjavom su bili pretrpani.
- Danas uradjeno: novi bocni meni s korisnickim blokom, mirnija gornja traka i dashboard u istom stilu.
- Problemi/blokade: dizajn crta pretragu i zvono za koje desktop nema funkciju.
- Rjesenje/odluke: te kontrole su izostavljene.
- Sljedece: pregled svih ekrana na uredjaju prije predaje.

### [2026-12-25] Karusel na Pocetnoj i dugmad u dijalozima
- Kontekst: slike novosti su bile odsjecene jer su pratile visinu kartice balansa, a potvrde su imale i X i Odustani.
- Danas uradjeno: balans i novost su 16:9, a dijalozi imaju X i glavno dugme.
- Problemi/blokade: balans u vise valuta mora stati u istu visinu, pa se tada sadrzaj smanji.
- Rjesenje/odluke: Uredi u potvrdi transfera ostaje, jer vraca na formu.
- Sljedece: nastavak pregleda ekrana na uredjaju.

### [2026-12-25] Admin dodaje sredstva na karticu
- Kontekst: nova kartica ima 0, a novac se u sistemu samo prebacivao, pa nije bilo nacina da korisnik dodje do prvog iznosa.
- Danas uradjeno: na detaljima kartice admin dodaje iznos uz razlog, a korisnik dobija obavijest i vidi dopunu kao priliv.
- Problemi/blokade: transakcija trazi posiljaoca, a dopuna ga nema.
- Rjesenje/odluke: vlasnik je upisan i kao posiljalac i kao primalac, bez kartice posiljaoca, a ko je dodao pise u auditu.
- Sljedece: prenos iznosa izmedju vlastitih kartica.

### [2026-12-25] Prenos izmedju vlastitih kartica
- Kontekst: novac se izmedju svojih kartica mogao prebaciti samo s izgubljene ili ukradene kartice, i to cijeli.
- Danas uradjeno: s detalja aktivne kartice bira se iznos i druga kartica iste valute.
- Problemi/blokade: isti endpoint sada ima dva pravila, pa je trebalo jasno odvojiti kad je iznos obavezan, a kad se odbija.
- Rjesenje/odluke: aktivna trazi iznos, a prijavljena kartica i dalje prebacuje cijeli balans.
- Sljedece: stednja u historiji kartice.

### [2026-12-25] Stednja u historiji kartice
- Kontekst: uplata na cilj je skidala novac s kartice, a u historiji kartice se nije vidjela, pa se balans nije mogao objasniti.
- Danas uradjeno: detalji kartice pokazuju transakcije i stednju zajedno, a dodir na stednju otvara cilj.
- Problemi/blokade: podaci su u dvije tabele, a stranica mora biti tacna preko obje.
- Rjesenje/odluke: baza spoji i poreda samo kljuceve, pa se redovi stranice procitaju po njima. Obrisan cilj ostaje u historiji.
- Sljedece: admin otkazuje zahtjev i trajni nalog.

### [2026-12-25] Admin otkazuje zahtjev i trajni nalog
- Kontekst: admin je otvoren zahtjev za novac i trajni nalog mogao samo gledati, a upute traze otkazivanje i za njega.
- Danas uradjeno: oba se otkazuju s desktopa uz obavezan razlog, a korisnici dobijaju obavijest i vide razlog u detaljima.
- Problemi/blokade: otkazivanje se moze poklopiti s placanjem ili s izvrsenjem naloga u Workeru.
- Rjesenje/odluke: status je vec token istovremenosti, pa vazi ko prvi snimi. Razlog je nova kolona, odvojena od razloga odbijanja.
- Sljedece: istek kartice.

### [2026-12-25] Istek kartice
- Kontekst: datum isteka se provjeravao samo pri dodavanju, pa je kartica radila i poslije njega.
- Danas uradjeno: Worker jednom dnevno istekle kartice prebaci u novi status, pauzira naloge i obavijesti vlasnika, a balans se moze prebaciti.
- Problemi/blokade: s istekle kartice se prebacuje balans, pa bi istek zaobisao blokadu administratora.
- Rjesenje/odluke: kartica koju je blokirao admin ne istice dok je on ne deblokira. Tada istekne odmah, a ne tek sutra.
- Sljedece: sitnice izgleda na mobilnoj.

### [2026-12-25] Sitnice izgleda na mobilnoj
- Kontekst: skupljene zamjerke na izgled: prazna kartica balansa, tekst umjesto logotipa mreze, crveni sjaj oko dugmadi i sheet bez osobe.
- Danas uradjeno: kartica balansa je popunjena, kartice imaju logo mreze, karusel se sam lista, a omiljeni ima kontakt karticu.
- Problemi/blokade: karusel ne smije trositi bateriju ni listati kad ga niko ne gleda.
- Rjesenje/odluke: listanje stoji na drugom tabu, u pozadini i kad je na uredjaju iskljuceno kretanje, a dodir ga odgadja.
- Sljedece: ekran Kartice kao novcanik.

### [2026-12-25] Kartice kao novcanik
- Kontekst: Snop kartica je bio nepomican, dvije debitne kartice su izgledale isto, a otvaranje detalja je prvo pokazalo sivi skeleton.
- Danas uradjeno: Snop se rasiri dugmetom ili povlacenjem, a na dijelu koji viri su zadnje cetiri cifre. Dodirnuta kartica odleti na vrh detalja, iz snopa i s Pocetne, i nazad istim putem. Skeletoni imaju oblik i velicinu pravog sadrzaja.
- Problemi/blokade: Pri povratku je kartica prvo propala na dno ekrana, jer je i njeno mjesto u snopu klizilo s ostalima. Testovi pocetka i kraja to nisu uhvatili, nego tek slika usred animacije.
- Rjesenje/odluke: Mjesto otvorene kartice stoji, a test sada prati cijeli povratak. Detalji dobiju karticu iz liste, pa je odmah osvjeze sa servera.
- Sljedece: Ekran QR koda za primanje.

### [2026-12-25] QR za primanje
- Kontekst: Upisan iznos nije ulazio u kod dok se ne pritisne "Novi kod", a istekao kod je ostajao na ekranu.
- Danas uradjeno: Novi ekran po dizajnu: iznos sam ide u kod, odbrojavanje, promjena kartice i dijeljenje koda kao slike. Kad kod istekne, novi stigne sam.
- Problemi/blokade: Znak u sredini prekrije dio koda, a sat na telefonu moze biti pogresan, pa bi nov kod odmah izgledao istekao.
- Rjesenje/odluke: Najvisi nivo korekcije greske, a nacrtan kod se u testu cita pravim dekoderom. Rok se broji od slanja zahtjeva, ne po satu servera.
- Sljedece: Desktop, promjena vlastite lozinke i pregledane anomalije.

### [2026-12-25] Lozinka admina i pregled anomalija
- Kontekst: Admin svoju lozinku nije mogao promijeniti s desktopa, a oznacene transakcije su se mogle samo gledati, pa se nije znalo sta je vec provjereno.
- Danas uradjeno: Promjena lozinke je u korisnickom meniju, a oznacena transakcija dobija ishod "U redu" ili "Sumnjivo". Lista prvo pokazuje sta ceka pregled.
- Problemi/blokade: Dva admina mogu istovremeno pregledati istu transakciju, a izbor kartice se gubio pri prelasku na ekran Kartice.
- Rjesenje/odluke: Vazi prvi ishod, a drugi admin dobije poruku i vidi upisan ishod. Sumnjivo ne blokira karticu samo, nego vodi na nju. Polja za lozinku su zajednicka s mobilnom.
- Sljedece: zavrsna provjera cijelog projekta.

### [2026-12-25] Blokada administratora se ne moze zaobici prijavom
- Kontekst: karticu koju je blokirao admin vlasnik je mogao prijaviti kao izgubljenu, a s izgubljene se prebacuje cijeli balans.
- Danas uradjeno: prijava takve kartice se odbija, na serveru i na mobilnoj. Kod za aktivaciju vise ne moze vratiti blokiranu karticu, a admin moze preuzeti blokadu koju je postavio vlasnik.
- Problemi/blokade: zabrana samo prebacivanja bi zarobila novac, jer iz statusa Izgubljena nema povratka.
- Rjesenje/odluke: kartica ostaje blokirana dok admin ne odluci. On je moze deblokirati ili sam oznaciti kao izgubljenu.
- Sljedece: zavrsna provjera cijelog projekta.

### [2026-12-26] Primjedbe s pregleda aplikacija
- Kontekst: obje aplikacije su prosle rucni pregled poslije zadnjih izmjena.
- Danas uradjeno: kontakt kartica omiljenog je obican dijalog, bez leta slike i bez slike koja viri preko ivice. Dodir na obavijest o neuobicajenoj transakciji otvara tu transakciju.
- Problemi/blokade: obavijest je savjetovala blokiranje kartice, a dodir nije vodio nigdje.
- Rjesenje/odluke: dijalog koristi zajednicki prozor aplikacije, pa je i kod kraci.
- Sljedece: nova prijava na desktopu.

### [2026-12-26] Nova prijava na desktopu
- Kontekst: prijava za administratore je bila bijela kartica na sredini ekrana, bez veze s izgledom aplikacije.
- Danas uradjeno: tamni ekran po dizajnu, s pozadinskom slikom, logotipom lijevo i formom u panelu desno. Poslije pogresnih podataka ime ostaje, a lozinka se brise.
- Problemi/blokade: forma je zajednicka s mobilnom, pa izmjena nije smjela promijeniti njen izgled.
- Rjesenje/odluke: razlike su parametri forme, a mobilna zadrzava stare vrijednosti. Blokiran racun i dalje pokazuje svoj razlog, ne "pogresni podaci".
- Sljedece: administrator sistema koji dodaje administratore.

### [2026-12-26] Administrator sistema
- Kontekst: jedini administrator je bio onaj iz seeda, a novi se nije mogao dodati.
- Danas uradjeno: nova rola Administrator sistema. Dodaje administratore bez registracije, postavlja im novu lozinku i deaktivira ih. Server napravi privremenu lozinku, prikaze je jednom, a administrator je mora promijeniti pri prvoj prijavi.
- Problemi/blokade: obavezna promjena samo na ekranu bi se zaobisla direktnim pozivom API-ja.
- Rjesenje/odluke: oznaka je u tokenu, a middleware do promjene pusta samo novu lozinku i odjavu. Odluke administratora sistema (blokada kartice i korisnika, obavijest) mijenja samo on, sto se cita iz audit traga.
- Sljedece: pretraga na listama koje je nemaju.

### [2026-12-26] Pretraga i filteri na preostalim listama
- Kontekst: obavijesti, kretanja stednje i pokusaji trajnog naloga su se mogli samo listati.
- Danas uradjeno: obavijesti imaju pretragu po naslovu i tekstu, stednja filter uplata i povlacenja, a pokusaji filter po ishodu, na mobilnoj i na desktopu.
- Problemi/blokade: prazna lista poslije filtera ne znaci da podataka nema.
- Rjesenje/odluke: filter radi server, a prazan rezultat ima svoj tekst, na mobilnoj i dugme za povratak na sve. Tekst upisan neposredno prije prelaska na Novosti se ne gubi.
- Sljedece: audit zapisi koji nedostaju.

### [2026-12-26] Audit zapisi koji su nedostajali
- Kontekst: izmjene sifarnika, obavijesti, lozinke i profila nisu ostavljale trag.
- Danas uradjeno: svaka od njih sada ima zapis u istom snimanju kao izmjena. Sifarnici ga dobijaju na jednom mjestu, u zajednickom servisu.
- Problemi/blokade: trag ne smije sadrzavati lozinku, a cijeli tekst i slika obavijesti bi ga zatrpali.
- Rjesenje/odluke: za lozinku se biljezi samo da je promijenjena, a za tekst i sliku da su izmijenjeni. Snimanje bez izmjene ne pravi zapis.
- Sljedece: slike osoba na svim mjestima.

### [2026-12-26] Slike osoba svuda
- Kontekst: slika se vidjela samo na profilu, u omiljenim i na ekranu Korisnici, a administratori je nisu mogli imati.
- Danas uradjeno: gdje god stoji ime osobe, stoji i njena slika, u obje aplikacije. Administrator svoju mijenja iz korisnickog menija. Demo korisnici imaju nacrtane avatare umjesto inicijala.
- Problemi/blokade: tudja slika po ID-u korisnika bi se mogla skidati redom, a provjera veze za svaku osobu na listi bi trazila mnogo upita.
- Rjesenje/odluke: slika se cita po nasumicnom kljucu koji server salje samo uz ime. Tri stare rute je zamijenila jedna.
- Sljedece: potvrda prije svake nepovratne radnje.

### [2026-12-26] Potvrda prije svake nepovratne radnje
- Kontekst: odjava na tri mjesta je isla na jedan klik, a X na popunjenoj formi je brisao unos bez pitanja.
- Danas uradjeno: odjava svuda trazi potvrdu. Forma s nesacuvanim unosom pita "Odbaciti izmjene?", a prazna ili nepromijenjena se zatvara odmah.
- Problemi/blokade: X, Nazad i klik van dijaloga su bila tri razlicita puta, pa bi se pitanje lako zaobislo.
- Rjesenje/odluke: X sada radi isto sto i Nazad, a pitanje je na jednom mjestu. Kratki dijalozi (razlog, iznos) ne pitaju.
- Sljedece: mjerenje performansi.

### [2026-12-26] Performanse
- Kontekst: sistem se mora podici i raditi glatko i na obicnom racunaru, a ne samo na mom.
- Danas uradjeno: cist klon podignut s `docker compose up --build`, izmjereno 15 ruta s demo podacima i s 10.000 transakcija, memorija i pokretanje obje aplikacije.
- Problemi/blokade: ocekivao sam da ce liste traziti indekse. Najsporija je pretraga transakcija po imenu (134 ms s 10.000 zapisa), a PDF izvjestaj traje 229 ms.
- Rjesenje/odluke: sve je ispod granica (300 ms, PDF 2 s), pa kod nije mijenjan. README sada kaze koliko jak racunar treba.
- Sljedece: provjera cijelog projekta prema uputama.

### [2026-12-26] Provjera cijelog projekta
- Kontekst: prije predaje sam projekat prosao stavku po stavku prema uputama.
- Danas uradjeno: korisnik baze je u `.env` (`DB_USER`), uloge se vide u sifarnicima, nazivi u sifarnicima su jedinstveni, a desktop ima "Nazad" kad se s jednog ekrana skoci na drugi.
- Problemi/blokade: dugme "Nazad" se nije pojavljivalo, jer ruter u trenutku crtanja okvira jos ne zna za novi ekran.
- Rjesenje/odluke: okvir cita spisak otvorenih ekrana iz rutera, a ne iz navigatora. Provjera naziva je na jednom mjestu, u zajednickom servisu.
- Sljedece: zadnja verzija Fluttera i paketa.

### [2026-12-27] Flutter 3.50.4 i zadnje verzije paketa
- Kontekst: upute traze zadnju verziju Fluttera i biblioteka, a projekat je bio na 3.47.5.
- Danas uradjeno: obje aplikacije su na 3.50.4, paketi su podignuti, a NuGet paketi su na zadnjim verzijama za .NET 10.
- Problemi/blokade: Flutter je Material widgete izdvojio u paket `material_ui`, a stari uvoz oznacio kao zastario. Ruter je vec presao, pa bi dvije verzije istog widgeta radile jedna pored druge.
- Rjesenje/odluke: presao sam svuda odjednom, Flutterovim alatom `dart fix`. Uporedio sam 519 ekrana iz testova prije i poslije i izgled je isti. Ruter sada prepoznaje aplikaciju, pa su na mobilnoj proradili prelazi izmedju ekrana, a na desktopu su namjerno iskljuceni. Android je podignut na Gradle 9.5, AGP 9.3 i Kotlin 2.4, jer ih nova verzija trazi.
- Sljedece: predaja.

### [2026-12-27] Stroga provjera prema originalnim uputama
- Kontekst: prije predaje sam projekat prosao jos jednom, recenicu po recenicu iz uputa i prijave.
- Danas uradjeno: pretraga punim imenom radi na svim listama, poruke za karticu i dug razlog su tacne, otvoreni ekrani vide promjene bez rucnog osvjezavanja, uloge imaju CRUD, a kreiranje ostavlja audit zapis.
- Problemi/blokade: najgore greske se nisu vidjele iz testova, jer su testovi trazili samo ime ili samo prezime, a razlozi su bili kratki.
- Rjesenje/odluke: nalazi koji se vide u ponasanju su dobili testove. Dok je forma otvorena, osvjezavanje ceka da se ne izgubi unos. Worker sada kaze zasto je izgubio vezu s RabbitMQ-om.
- Sljedece: predaja.

### [2026-12-27] Računi za pregled rada
- Kontekst: Ko klonira repo treba odmah imati s čim ući, bez registracije i bez ručnog punjenja baze.
- Danas uradjeno: Seed ima račune predmetnih nastavnika (`ime.prezime@edu.fit.ba`) i tri neutralna korisnika za ručno testiranje. Svaki ima aktivnu karticu s 1.000 KM. Spisak je u README-u, a na vrhu piše i kako se spojiti na bazu.
- Problemi/blokade: Seed koristi isti niz slučajnih brojeva, pa bi novi korisnici na početku pomjerili sve ostale podatke.
- Rjesenje/odluke: Novi računi se dodaju zadnji. Početni novac je obična dopuna administratora, pa ima i audit zapis.
- Sljedece: Izdanje i predaja.
