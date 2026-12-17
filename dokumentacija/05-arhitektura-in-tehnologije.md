# 5. Arhitektura in tehnologije

Gradim uporablja Flutter za mobilni odjemalec ter Supabase za prijavo,
podatkovno bazo PostgreSQL in shrambo datotek.

## Shramba fotografij

Fotografije so v zasebni shrambi `photos`. Največja dovoljena velikost datoteke
je 5 MiB, dovoljen tip MIME pa je `image/jpeg`.

| Namen | Pot v shrambi | Polje v podatkovni bazi |
| --- | --- | --- |
| Naslovna fotografija projekta | `{project_id}/cover.jpg` | `project.image_path` |
| Fotografija naloge | `{project_id}/tasks/{photo_id}.jpg` | `photo.storage_path` |
| Fotografija napake | `{project_id}/defects/{photo_id}.jpg` | `photo.storage_path` |

Identifikatorji v poteh so UUID-ji. Polji v podatkovni bazi hranita pot
znotraj shrambe `photos`.

### Dostop do fotografij

Pravila RLS na `storage.objects` preverijo pot, obstoj projekta in dostop
prijavljenega uporabnika.

| Uporabnik | Naslovna fotografija | Fotografije nalog in napak |
| --- | --- | --- |
| Direktor podjetja, ki mu pripada projekt | Branje, nalaganje, zamenjava, brisanje | Branje, nalaganje, zamenjava, brisanje |
| Inženir istega podjetja, ki je član projekta | Branje | Branje, nalaganje, zamenjava, brisanje |
| Neprijavljeni uporabniki in uporabniki brez dostopa do projekta | Brez dostopa | Brez dostopa |

Uporabnik s pravico branja lahko fotografijo prenese neposredno s prijavljeno
sejo (`download`) ali ustvari časovno omejeno podpisano povezavo
(`createSignedUrl`). Povezavo lahko do izteka uporabi vsak, ki jo ima.

Podpisano nalaganje in neposredno premikanje ali preimenovanje datotek sta
onemogočena. Uporabnik s pravico pisanja lahko zamenja vsebino na obstoječi
poti z `update`.

## Prijava

Uporabniki se prijavijo z e-pošto in geslom (Supabase Auth). Registracije v
aplikaciji ni: račune in njihove vrstice v `profile` (vloga in podjetje)
ustvarimo v Supabase.

- Seja je shranjena na napravi, zato uporabnik ostane prijavljen tudi po
  ponovnem zagonu aplikacije.
- Po prijavi aplikacija naloži uporabnikov `profile`. Račun brez profila se
  odjavi s sporočilom, ker mu pravila RLS ne dajo nobenih podatkov.
- Usmerjevalnik neprijavljenega uporabnika preusmeri na zaslon za prijavo.
  Odjava zamenja celoten sklad zaslonov in znova ustvari vse repozitorije,
  zato v pomnilniku ne ostanejo podatki prejšnjega uporabnika.
- Napačno geslo in manjkajoča povezava prikažeta različni sporočili
  (`Failure.invalidCredentials`, `Failure.noConnection`).

## Tema in navigacija

Aplikacija sledi mockupom: oranžna `#f26a1b`, temna `#1f2430`, bele zaobljene
kartice na sivem ozadju in pisava Inter, ki je priložena aplikaciji, zato
deluje tudi brez interneta. Tema je v `lib/app/theme.dart`, skupni gradniki
(kartica, značka statusa, vrstica napredka, glava zaslona, nalaganje, prazno
stanje in napaka) pa v `lib/ui/core/`. Vse, kar se tapne, je veliko vsaj
48 dp, ker se aplikacija uporablja na gradbišču.

Po prijavi so zasloni v petih zavihkih spodnje navigacije:
*Projekti · Koledar · Napake · Material · Izvajalci*. Vsak zavihek ima svoj
sklad zaslonov (`StatefulShellRoute.indexedStack` iz `go_router`), zato
preklop zavihka ne zapre odprtega zaslona. Podzasloni v zavihku (npr. pregled
projekta) obdržijo spodnjo navigacijo, obrazci pa prekrijejo cel zaslon.
Zaslon za prijavo je zunaj zavihkov, zato odjava odstrani vse zavihke in
njihove podatke. Kako dodaš zaslon v zavihek: `lib/README.md`.

## Pravice dostopa

Dostop do podatkov uveljavlja podatkovna baza s pravili RLS (row level
security), zato enaka pravila veljajo za aplikacijo, REST API in shrambo.

### Kdo bere kaj

| Podatki | Direktor | Inženir | Drugi prijavljeni uporabniki, neprijavljeni |
| --- | --- | --- | --- |
| `company`, `profile`, `contractor` | svoje podjetje | svoje podjetje | nič |
| `project` in povezani podatki: `project_member`, `project_phase`, `floor`, `apartment`, `task`, `task_apartment`, `defect`, `defect_event`, `photo`, pogled `task_by_apartment` | vsi projekti podjetja | samo projekti, kjer je član | nič |
| `phase` (privzete faze), `room_type` | vse | vse | samo branje, tudi brez prijave |
| `appointment`, `material`, `material_movement`, `material_request` | zaenkrat nič | zaenkrat nič | nič |

- Članstvo v projektu drugega podjetja ne da nobenih pravic.
- Račun brez vrstice v `profile` (brez vloge in podjetja) ne vidi nobenih podatkov.
- Fotografija, ki je povezana z nalogo in z napako, je vidna samo, če sta vidni obe.
- Samostojna registracija je omogočena, vendar samostojno registriran račun
  nima vrstice v `profile`, zato ne vidi nobenih podatkov, dokler mu ne dodamo
  vrstice v `profile` (vloga in podjetje).

### Pisanje

Prijavljeni uporabniki imajo na tabelah samo pravico `select`. Vsaka
funkcionalnost doda pisanje, ki ga potrebuje, v svoji migraciji: `grant`
(kadar je mogoče za posamezne stolpce, na primer
`grant update (is_active) on public.project_phase`) in pravilo RLS.
Operacije, ki spremenijo več tabel hkrati, gredo prek funkcij SQL.

Pravila za pisanje podatkov projekta uporabljajo `private.can_access_project(...)`,
zato lahko direktor na vseh projektih podjetja naredi vse, kar lahko inženir.
Pravila samo za direktorja (ustvarjanje projekta, odobritev zahtevkov za
material, statistika podjetja) dodatno preverijo `private.is_director()`.

### Pomožne funkcije

Pravila uporabljajo funkcije v shemi `private`. Funkcije so `security
definer`, zato berejo `profile`, `project` in `project_member` ne glede na
pravila branja uporabnika. Izvaja jih lahko samo vloga `authenticated`.

| Funkcija | Vrne |
| --- | --- |
| `private.current_company_id()` | podjetje prijavljenega uporabnika, brez profila `null` |
| `private.is_director()` | ali je prijavljeni uporabnik direktor |
| `private.can_access_project(project_id)` | direktor podjetja, ki mu pripada projekt, ali član projekta iz istega podjetja |

`private.can_access_photo_object` (shramba) uporablja iste funkcije, zato
dostop do fotografij ni odvisen od pravil branja tabel. Naslovno fotografijo
projekta spreminja samo direktor.

### Testi

Pravila pokrivajo testi pgTAP v `supabase/tests/database/` in integracijski
testi shrambe fotografij. Oboji tečejo v CI (job `supabase-tests`) in lokalno,
kot je opisano v [Lokalni razvoj](razvoj-lokalno.md#testi-podatkovne-baze-pgtap).
