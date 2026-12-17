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

### Izbira in priprava fotografij

Zaslona 06 in 07 uporabljata skupni izbirnik `lib/ui/core/photo_selection.dart`.
Storitev `PhotoPicker` v `lib/services/photo_picker.dart` s paketom `image_picker`
odpre kamero ali galerijo. S paketom `image` popravi usmerjenost slike,
odstrani podatke EXIF in jo po potrebi sorazmerno pomanjša na največ
1920 px po daljši stranici. Sliko kodira v JPEG s kakovostjo 80 in sprejme
le datoteke, manjše od 5 MiB. Preklic izbire ne sproži nalaganja.

Na Androidu je za prenos v `AndroidManifest.xml` navedeno dovoljenje
`INTERNET`. Fotografiranje prevzame sistemska aplikacija za kamero,
zato Gradim ne zahteva dovoljenja `CAMERA`. Sistemski izbirnik ne zahteva
splošnega dostopa do datotek. Na iOS sta v
`Info.plist` navedena razloga za dostop do kamere in galerije
(`NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`).

Na zaslonu 06 se fotografija naloži takoj po izbiri. Na zaslonu 07 ostane
do potrditve z »Yes« v lokalnem predogledu in jo je mogoče odstraniti.
Če nalaganje ne uspe, se naloga ne zaključi. Če je fotografija že shranjena,
uporabnik vidi potrditev in ob ponovnem poskusu shrani le zaključek naloge.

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

Iz plana del (04) se v zavihku Projekti odprejo podrobnosti naloge (06)
na poti `/projects/:id/work-plan/tasks/:taskId`. Klic izvajalca odpre
telefonsko aplikacijo prek `url_launcher` in sheme `tel:`. Obrazec za
zaključek (07) na podrejeni poti `complete` prekrije spodnjo navigacijo.
Po uspešnem zaključku se uporabnik vrne na zaslon 06. Ob spremembi statusa
se osvežijo podrobnosti, števci faz v planu del in napredek na seznamu
projektov. Osvežitev pregleda posameznega projekta je odvisna od #21.

»Report defect« (06) in »Have comments« (07) uporabljata skupno vstopno
točko za #25 z identifikatorjema projekta in naloge. Do takrat prikažeta
obvestilo. Izbira »Have comments« ne zaključi naloge in ne naloži fotografije.

## Pravice dostopa

Dostop do podatkov uveljavlja podatkovna baza s pravili RLS (row level
security), zato enaka pravila veljajo za aplikacijo, REST API in shrambo.

### Kdo bere kaj

| Podatki | Direktor | Inženir | Drugi prijavljeni uporabniki, neprijavljeni |
| --- | --- | --- | --- |
| `company`, `profile`, `contractor` | svoje podjetje | svoje podjetje | nič |
| `project` in povezani podatki: `project_member`, `project_phase`, `floor`, `apartment`, `task`, `task_apartment`, `defect`, `defect_event`, `photo`, pogledi `task_by_apartment`, `task_overview` in `project_summary` | vsi projekti podjetja | samo projekti, kjer je član | nič |
| `phase` (privzete faze), `room_type` | vse | vse | samo branje, tudi brez prijave |
| `appointment`, `material`, `material_movement`, `material_request` | zaenkrat nič | zaenkrat nič | nič |

- Članstvo v projektu drugega podjetja ne da nobenih pravic.
- Pogleda `task_overview` in `project_summary` uporabljata `security_invoker = true`, zato pri branju veljajo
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

### Pravice za ustvarjanje nalog (#23)

Prijavljeni uporabniki ustvarjajo naloge s klicem funkcije `public.create_task`.
V tabeli `task` in `task_apartment` ne morejo neposredno vstavljati vrstic.
RPC uporablja `security definer` in prazno iskalno pot (`search_path`).
Lastnik funkcije je namenska vloga `gradim_task_creator`, ki se ne more prijaviti
ali obiti pravil RLS. Obstoječa pravila branja in funkcija `private.can_access_project`
upoštevajo identiteto klicatelja. Inženir lahko ustvarja naloge na projektih svojega
podjetja, kjer je član, direktor pa na vseh projektih svojega podjetja.

Funkcija z ukazom `FOR SHARE` zaklene aktivno fazo do konca transakcije.
PostgreSQL za tak zaklep zahteva pravico `UPDATE`, vendar pravilo za posodabljanje
tej vlogi preprečuje spremembo vrstice. Pravila za vstavljanje preverijo dostop
do projekta in dovolijo povezavo s stanovanjem le za nalogo z obsegom `apartments`
na istem projektu. RPC primerja število shranjenih povezav s številom zahtevanih
in ob neujemanju sproži napako.

Pri vnosu izvajalca v tabelo `contractor` lahko uporabnik poda le `name`, `phone`
in `trade`. Podjetje določi funkcija `private.current_company_id()`. Pravilo RLS
zahteva, da izvajalec pripada temu podjetju in da ime ni prazno ali sestavljeno
samo iz belih znakov. Pri ročnem vnosu in pri prihodnji izbiri stika iz telefonskega
imenika aplikaciji ni treba poslati ID-ja podjetja.

### Zaključek naloge in fotografije nalog (#24)

Prijavljeni uporabnik lahko v tabeli `task` spremeni le `status` in
`completion_note`. Čas zaključka določa sprožilec. RLS preveri dostop do
projekta prek `project_phase` s funkcijo `private.can_access_project()`.
Pravilo velja tudi za naloge v neaktivnih fazah.

Pri vnosu fotografije naloge v `photo` odjemalec poda le `id`, `task_id`
in `storage_path`. Baza določi `author_id` iz `auth.uid()`. RLS preveri
avtorja, dostop do projekta naloge in natančno pot
`<project_id>/tasks/<photo_id>.jpg`. Vrednost `defect_id` mora biti `NULL`.
Pravila za datoteke v Storage so ločena od pravic za metapodatke.
Brisanje fotografij v aplikaciji in vnos fotografij napak nista del #24.

`PhotoRepository.uploadTaskPhoto` s paketom `uuid` ustvari UUID za ime
datoteke in vrstico v `photo`. Najprej naloži JPEG v zasebno vedro `photos`
brez prepisovanja obstoječe datoteke, nato vstavi metapodatke.
Operaciji nista del iste transakcije. Ob zavrnitvi zaradi pravic ali
neveljavnih podatkov poskusi odstraniti datoteko. Napako pri čiščenju
zabeleži in vrne prvotno napako. Ob nejasnem izidu preveri zapis po UUID.
Če se ujemata naloga in pot, vrne shranjeno fotografijo. Če vnosa ne more
potrditi, datoteko ohrani in sporoči napako. Za prikaz uporabi podpisano
povezavo z veljavnostjo ene ure.

### Podrobnosti in zaključek v aplikaciji

`TaskRepository.fetchDetail` z eno poizvedbo iz `task_overview` sestavi
`TaskDetail` iz `TaskSummary`, časa nastanka, časa zaključka in opombe.
`updateStatus` spremeni status, `complete` pa z enim ukazom `UPDATE` shrani
status in opombo. Obe metodi preverita vrnjeni identifikator in status,
saj lahko RLS iz posodobitve izloči vse vrstice.

Oba ViewModela sta vezana na sejo in identifikator naloge
(`autoDispose.family`). Med shranjevanjem preprečujeta podvojene oddaje.

- Zaslon 06 prikaže status, rok, izvajalca, dogovorjeno ceno in podatke
  o zaključku. Po izbiri »Start« `TaskDetailsViewModel` znova prebere nalogo, po nalaganju
  fotografije pa osveži seznam fotografij. `PhotoRepository.fetchForTask`
  vrne najnovejše najprej. Model `Photo` hrani metapodatke brez podpisane
  povezave. Če pridobivanje povezave za posamezno fotografijo ne uspe,
  ostanejo podrobnosti in druge fotografije vidne. S pritiskom na sličico
  uporabnik odpre celozaslonski predogled s povečavo.
- `TaskCompletionViewModel` hrani neobvezno opombo in izbrano sliko v
  pomnilniku. Ob napaki ohrani osnutek, po uspešnem nalaganju pa namesto
  slike hrani zapis `Photo`. Pred zaključkom ponovno preveri sejo.
  Ob vrnitvi z obrazca se podrobnosti osvežijo tudi ob preklicu, saj je
  fotografija lahko že shranjena.

### Pomožne funkcije

Pravila uporabljajo funkcije v shemi `private`. Funkcije so `security
definer`, zato berejo `profile`, `project` in `project_member` ne glede na
pravila branja uporabnika. Izvaja jih lahko vloga `authenticated`.
Vloga `gradim_task_creator` lahko kliče tudi funkciji `private.current_company_id()`
in `private.can_access_project(uuid)`.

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
