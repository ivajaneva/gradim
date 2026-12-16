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

## Pravice dostopa

Dostop do podatkov uveljavlja podatkovna baza s pravili RLS (row level
security), zato enaka pravila veljajo za aplikacijo, REST API in shrambo.

### Kdo bere kaj

| Podatki | Direktor | Inženir | Drugi prijavljeni uporabniki, neprijavljeni |
| --- | --- | --- | --- |
| `company`, `profile`, `contractor` | svoje podjetje | svoje podjetje | nič |
| `project` in povezani podatki: `project_member`, `project_phase`, `floor`, `apartment`, `task`, `task_apartment`, `defect`, `defect_event`, `photo`, pogleda `task_by_apartment` in `task_overview` | vsi projekti podjetja | samo projekti, kjer je član | nič |
| `phase` (privzete faze), `room_type` | vse | vse | samo branje, tudi brez prijave |
| `appointment`, `material`, `material_movement`, `material_request` | zaenkrat nič | zaenkrat nič | nič |

- Članstvo v projektu drugega podjetja ne da nobenih pravic.
- Pogled `task_overview` uporablja `security_invoker = true`, zato pri branju veljajo
  pravice klicatelja in pravila RLS izvornih tabel. Vloga `authenticated` ima na
  pogledu samo pravico `SELECT`, vloga `anon` pa nima dostopa.
- Račun brez vrstice v `profile` (brez vloge in podjetja) ne vidi nobenih podatkov.
- Fotografija, ki je povezana z nalogo in z napako, je vidna samo, če sta vidni obe.
- Samostojna registracija je omogočena, vendar samostojno registriran račun
  nima vrstice v `profile`, zato ne vidi nobenih podatkov, dokler mu ne dodamo
  vrstice v `profile` (vloga in podjetje).

### Pisanje

Osnovna pravica prijavljenih uporabnikov je branje. Vsaka funkcionalnost
v svoji migraciji doda potrebne pravice za pisanje in ustrezno pravilo RLS.
Operacije, ki spremenijo več tabel hkrati, gredo prek funkcij SQL.

Za vklop in izklop faz (#22) ima vloga `authenticated` na tabeli `project_phase`
pravico `UPDATE` samo za stolpec `is_active`. Pravilo `update_accessible_project_phase`
preveri `private.can_access_project(project_id)` pred spremembo (`USING`) in po njej
(`WITH CHECK`). Inženir lahko spremeni faze projektov svojega podjetja, kjer je član,
direktor pa faze vseh projektov svojega podjetja. Izklop faze ne spremeni ali izbriše nalog.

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
