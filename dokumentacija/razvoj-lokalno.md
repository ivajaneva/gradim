# Lokalni razvoj s Supabase

Razvoj poteka brez skupnega razvojnega strežnika. Vsak razvijalec uporablja
svojo lokalno podatkovno bazo z enako shemo in testnimi podatki.

## Predpogoji

- Zagnan [Docker Desktop](https://www.docker.com/products/docker-desktop/)
- [Node.js](https://nodejs.org/) 20 ali novejši (uporabljamo ga samo za zagon Supabase CLI prek `npx`)

Vsi uporabljamo isto različico Supabase CLI, **3.5.0**, zato globalna
namestitev ni potrebna.

## Zagon

Ukaze zaženi v korenu repozitorija.

```bash
npx supabase@3.5.0 start      # zagon, ki ob prvi izvedbi prenese slike vsebnikov in traja nekaj minut
npx supabase@3.5.0 db reset   # ponovno ustvari bazo iz migracij in seed.sql
npx supabase@3.5.0 status     # prikaže naslove in ključe
npx supabase@3.5.0 stop       # ustavi storitve in ohrani podatke
```

Prvi lokalni `supabase start` uporabi migracije in naloži začetne podatke.

Po prevzemu novih migracij, začetnih podatkov ali sprememb konfiguracije iz
veje `dev` lahko lokalno okolje v celoti pripraviš znova. Iz zgornjega seznama
zaženi najprej `start` in nato `db reset`. Če se je konfiguracija spremenila
in storitve že tečejo, jih pred zagonom ustavi z `stop`.

Ukaz `db reset` znova ustvari lokalno bazo in **izbriše obstoječe lokalne
podatke**, vključno z ročno vnesenimi podatki. Ponovni uvoz fotografij lahko
prepiše datoteke na istih poteh v shrambi.

| Storitev | Naslov |
|---|---|
| API (za aplikacijo) | `http://127.0.0.1:54321` |
| Studio (pregled tabel) | `http://127.0.0.1:54323` |
| PostgreSQL | `postgresql://postgres:postgres@127.0.0.1:54322/postgres` |

Omogočene so samo storitve, ki jih uporabljamo, in sicer podatkovna baza,
avtentikacija, REST API, prehod API, shramba in Studio. Realtime, Edge
Functions, testni poštni strežnik in analitika dnevnikov so v
`supabase/config.jsonc` izklopljeni. Ko funkcionalnost potrebuje katero od teh
storitev, jo omogoči v ustreznem razdelku konfiguracije.

### Lokalne fotografije

Fotografije v `supabase/seed_images/` so demonstracijski podatki, ustvarjeni z
umetno inteligenco. Pri prvem lokalnem zagonu in pri `db reset` Supabase CLI
samodejno naloži vse fotografije iz mape `photos/`: naslovni fotografiji
projektov Liman 4 in Zlatibor ter fotografije nalog in napak na Liman 4.
Nastavitev `objects_path` v `supabase/config.jsonc` kaže na
`supabase/seed_images/photos/`. Pot datoteke glede na to mapo postane njena
pot v shrambi. `supabase/seed.sql` isto pot zapiše v `project.image_path`
oziroma v `photo.storage_path`.

```text
supabase/seed_images/
└── photos/
    ├── 40000000-0000-0000-0000-000000000001/     (Liman 4)
    │   ├── cover.jpg
    │   ├── tasks/      4 fotografije nalog (90000000-…-001 do …-004)
    │   └── defects/    2 fotografiji napak (90000000-…-005 in …-006)
    └── 40000000-0000-0000-0000-000000000002/     (Zlatibor)
        └── cover.jpg
```

Ime datoteke fotografije naloge ali napake je njen `photo.id`.

Če shramba `photos` že obstaja, se lahko med interaktivnim `db reset` prikaže
vprašanje za potrditev.

```text
Bucket photos already exists. Do you want to overwrite its properties?
```

Potrditev uporabi nastavitve shrambe iz `config.jsonc`. Vprašanje se nanaša na
lastnosti shrambe. Uvoz datotek lahko tudi ob zavrnitvi prepisa teh lastnosti
prepiše fotografiji na njunih poteh.

Po spremembi vtičnikov zaženi `flutter pub get` in aplikacijo znova zgradi.
Za preizkus galerije na emulatorju najprej dodaj sliko v napravo.
Na zaslonu 06 preveri takojšnje nalaganje in prikaz fotografije. Na zaslonu
07 preveri, da odstranitev predogleda ne ustvari zapisa v `photo`.
Kamero, dovoljenja in odpiranje telefonske aplikacije preveri tudi na telefonu.

## Testni računi

Vsi računi uporabljajo geslo **`Gradim123!`**.

| E-pošta | Ime | Vloga | Projekti |
|---|---|---|---|
| `director@gradim.test` | Marko Jović | director | vsi (brez zapisa o članstvu) |
| `engineer1@gradim.test` | Ana Stanković | engineer | Liman 4 Residential Building |
| `engineer2@gradim.test` | Nikola Perić | engineer | Zlatibor Family House |

Samostojna registracija je omogočena (`auth.enable_signup` v
`supabase/config.jsonc`). Samostojno registriran račun nima vrstice v
`profile`, zato nima vloge ali podjetja in ne vidi nobenih podatkov. Za dostop
mu dodaj vrstico v `profile`. Za trajni testni račun dopolni `supabase/seed.sql`.

### Prijava v aplikaciji

Prijavi se z enim od zgornjih računov. Zaslona za registracijo v aplikaciji
ni. Seja je shranjena na napravi, zato uporabnik ostane prijavljen tudi po
ponovnem zagonu. **Sign out** je v meniju (⋮) na zaslonu Projects. Račun brez
vrstice v `profile` se takoj odjavi s sporočilom *This account is not set up.
Contact your director.*

## Testni podatki

`supabase/seed.sql` pripravi podatke za vse zaslone prototipa. Datumi so
relativni na dan ponastavitve (`current_date`), zato je stanje projektov enako
ne glede na to, kdaj izvedeš `db reset`.

| Projekt | Stanje | Podatki |
|---|---|---|
| Liman 4 Residential Building | faza 14 (Keramika), zamuja | 46 nalog, 2 zamujeni (kopalnice v stanovanjih 13–24, stopnišče), faza 20 (Zunanja ureditev) je izklopljena, 7 napak, 6 fotografij |
| Zlatibor Family House | faza 4 (Krovska dela), po planu | 10 nalog, nobena ne zamuja, 1 napaka |

- 20 izvajalcev po seznamu inženirja naročnika. Vsak ima vsaj eno nalogo.
- Vseh 40 zaključenih nalog ima čas nastanka in zaključka, pet pa tudi opombo ob zaključku.
- Naloge imajo vse tri obsege (stavba, nadstropje, stanovanja), vse tri statuse,
  dogovorjeno ceno in rok. Faze imajo načrtovane in dejanske datume.
- Napake imajo vse štiri statuse in stopnje resnosti ter zgodovino sprememb
  v `defect_event`.
- Termini in material še nimajo testnih podatkov. Doda jih naloga, ki uvede
  to funkcionalnost.

Fiksni UUID-ji, ki jih lahko uporabljajo testi in nove naloge:

| Podatki | UUID |
|---|---|
| izvajalci | `60000000-…-000000000001` do `…020` |
| naloge Liman 4 | `70000000-…-000000000101` do `…146` |
| naloge Zlatibor | `70000000-…-000000000201` do `…210` |
| napake (GR-001 do GR-008) | `80000000-…-000000000001` do `…008` |
| fotografije | `90000000-…-000000000001` do `…006` |

## Integracijski testi shrambe fotografij

Poleg [osnovnih predpogojev](#predpogoji) potrebuješ Dart SDK 3.13.5 ali
novejšo različico iz veje 3.x ter zagnan lokalni Supabase z uporabljenimi
migracijami in začetnimi podatki. Testi se izvajajo v ločenem paketu z `dart test`.

Ukaze zaženi v PowerShellu iz korena repozitorija.

```powershell
$supabaseStatus = npx.cmd supabase@3.5.0 status -o json | ConvertFrom-Json
$env:SUPABASE_ANON_KEY = $supabaseStatus.ANON_KEY
$env:SUPABASE_SERVICE_ROLE_KEY = $supabaseStatus.SERVICE_ROLE_KEY

Push-Location supabase/tests/integration/dart
try {
    dart pub get
    dart test --reporter expanded
} finally {
    Pop-Location
}
```

Pričakovani rezultat je **`+47: All tests passed!`**. Ključ `service_role` se
uporablja samo za pripravo in čiščenje testnih podatkov. Pravice dostopa se
preverjajo s prijavami testnih uporabnikov in z neprijavljenim dostopom.

## Testi podatkovne baze (pgTAP)

Pravice dostopa preverjajo testi [pgTAP](https://pgtap.org/) v
`supabase/tests/database/`. Ko lokalni Supabase teče in so začetni podatki
naloženi (`db reset`), zaženi:

```bash
npx supabase@3.5.0 test db
```

Vsaka testna datoteka teče v transakciji, ki se na koncu razveljavi, zato
lokalni podatki ostanejo nespremenjeni. Test se prijavi kot uporabnik tako, da
nastavi vlogo in podatke JWT:

```sql
set local role authenticated;
set local request.jwt.claims = '{"sub": "20000000-0000-0000-0000-000000000002", "role": "authenticated"}';
```

Job `supabase-tests` v CI ob vsakem pushu in pull requestu zažene lokalni
Supabase ter teste pgTAP in integracijske teste shrambe fotografij.

## Nastavitve aplikacije

Kopiraj `env/local.example.json` v `env/local.json` in vnesi spodnji vrednosti.
Datoteka `env/local.json` ostane lokalna.

- Za `SUPABASE_URL` uporabi naslov iz spodnje tabele.
- Za `SUPABASE_ANON_KEY` uporabi javni ključ, ki ga izpiše `npx supabase@3.5.0 status`.

```bash
flutter run --dart-define-from-file=env/local.json
```

V VS Code lahko aplikacijo zaženeš tudi s tipko F5, ker je ukaz nastavljen
v `.vscode/launch.json`.

## Povezava s telefonom

| Okolje za zagon aplikacije | `SUPABASE_URL` |
|---|---|
| Emulator Android | `http://10.0.2.2:54321` |
| Telefon Android prek USB z `adb reverse` | `http://127.0.0.1:54321` |
| Fizični telefon prek Wi-Fi | `http://<computer IP>:54321` |

### Android prek USB

V možnostih za razvijalce vključi razhroščevanje prek USB, priključi telefon
in na njem potrdi dostop računalnika. Orodje `adb` je del Android SDK
Platform-Tools. V `env/local.json` nastavi naslov iz tabele za USB.
V spodnjih ukazih zamenjaj `SERIAL` z oznako naprave iz `adb devices`.

```bash
adb devices
adb -s SERIAL reverse tcp:54321 tcp:54321
adb -s SERIAL reverse --list
flutter run -d SERIAL --dart-define-from-file=env/local.json
```

Preusmeritev poveže vrata 54321 na telefonu z lokalnim Supabase na
računalniku. Skupno omrežje Wi-Fi ni potrebno. Po ponovni priključitvi
preveri preusmeritev in jo po potrebi znova nastavi. Po koncu preizkusa jo
odstrani z `adb -s SERIAL reverse --remove tcp:54321`. Datoteke
`env/local.json` ne dodajaj v Git.

### Povezava prek Wi-Fi

Telefon in računalnik poveži v isto omrežje Wi-Fi.

1. Poišči naslov IP računalnika. V sistemu Windows zaženi `ipconfig` in uporabi naslov IPv4 vmesnika **Wi-Fi / WLAN**. V sistemu macOS zaženi `ipconfig getifaddr en0`. Prezri navidezne vmesnike (VirtualBox, WSL, Hyper-V), ki imajo prav tako naslov IP.
2. Spodnji naslov odpri v **brskalniku na telefonu**. V emulatorju uporabi `10.0.2.2`.

   ```
   http://<computer IP>:54321/auth/v1/health?apikey=<publishable key>
   ```

3. Odgovor, ki vsebuje `"name":"GoTrue"`, potrdi, da telefon doseže lokalno bazo.

Če se stran ne naloži, preveri naslednje.

- Požarni zid Windows morda blokira vrata. Ukaz zaženi v PowerShellu **s skrbniškimi pravicami**.

  ```powershell
  New-NetFirewallRule -DisplayName "Supabase local" -Direction Inbound -Protocol TCP -LocalPort 54321 -Action Allow
  ```

- Nekatera omrežja Wi-Fi, denimo omrežja za goste ali univerzitetna omrežja, blokirajo promet med napravami. Uporabi mobilno dostopno točko ali domače omrežje.
- Naslov IP se spremeni, ko zamenjaš omrežje.

> Lokalni ključi in testna gesla so javni. Supabase ustavi pred priklopom
> na javno omrežje. Pravilo požarnega zidu odstrani, ko ga ne potrebuješ več
> (`Remove-NetFirewallRule -DisplayName "Supabase local"`).

<a name="database"></a>

## Podatkovna baza

- Shema je v `supabase/migrations/`. Spremembe sheme dodajaj z **novo migracijo** (`npx supabase@3.5.0 migration new <name>`). Že združene migracije ohrani, spremembe pa izvedi prek migracij tudi pri delu s Studiem.
- Testni podatki so v `supabase/seed.sql`.
- Vsaka migracija z novo tabelo mora izrecno dodeliti dostop z `grant`, omogočiti RLS in dodati pravila dostopa.

Pravice dostopa (kdo bere kaj, kako se doda pisanje) so opisane v razdelku
[Pravice dostopa](05-arhitektura-in-tehnologije.md#pravice-dostopa).

### Primerjava imen s podatkovnim modelom

Podatkovna baza uporablja angleška imena, [podatkovni model](04-podatkovni-model.md)
in opravila pa slovenska.

| Model | Podatkovna baza | Model | Podatkovna baza |
|---|---|---|---|
| podjetje | `company` | naloga | `task` |
| profil | `profile` | naloga_stanovanje | `task_apartment` |
| projekt | `project` | napaka | `defect` |
| clan_projekta | `project_member` | dogodek_napake | `defect_event` |
| faza | `phase` | fotografija | `photo` |
| projekt_faza | `project_phase` | termin | `appointment` |
| nadstropje | `floor` | material | `material` |
| stanovanje | `apartment` | premik_materiala | `material_movement` |
| tip_prostora | `room_type` | zahtevek_material | `material_request` |
| izvajalec | `contractor` | naloga_po_stanovanju (pogled) | `task_by_apartment` |

| Polje | Vrednosti |
|---|---|
| `profile.role` | `director`, `engineer` |
| `project.type` | `residential_building`, `house`, `apartment_renovation`, `commercial_space` |
| `project.status` | `active`, `completed` |
| `task.scope` | `building`, `floor`, `apartments` |
| `task.status` | `not_started`, `in_progress`, `completed` |
| `defect.severity` | `low`, `medium`, `high`, `critical` |
| `defect.status` | `open`, `reported`, `in_repair`, `resolved` |
| `appointment.type` | `arrival`, `delivery`, `inspection` |
| `appointment.status` | `scheduled`, `arrived`, `no_show` |
| `material_movement.type` | `order`, `extra_purchase`, `consumption`, `return` |
| `material_request.status` | `pending`, `approved`, `rejected`, `delivered` |
