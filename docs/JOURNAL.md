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
