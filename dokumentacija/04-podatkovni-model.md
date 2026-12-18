# 4. Podatkovni model

Podatki so v **Supabase (PostgreSQL)**, fotografije v Supabase Storage (v bazi je samo pot).

![ER diagram](diagrami/podatkovni-model.png)

## Ključne odločitve

- **Podjetje** povezuje uporabnike in projekte; trenutno je naročnik eden (Aleks Stanovi), model pa omogoča več podjetij.
- **Faze:** `faza` je katalog (22 privzetih + dodane), `projekt_faza` so faze na projektu z možnostjo izklopa ter načrtovanim in dejanskim začetkom/koncem.
- **Lokacija naloge:** stavba → `nadstropje` → `stanovanje` in `tip_prostora` (kopalnica, kuhinja …, tudi skupni deli: fasada, stopnišče). Posamezne sobe ne vodimo. Naloga ima **obseg**:

| Primer | obseg | tip prostora |
|---|---|---|
| Ploščice v kopalnici stanovanja 12 | izbrana stanovanja (12) | Kopalnica |
| Ploščice v vseh kopalnicah | cela stavba | Kopalnica |
| Pleskanje dnevnih sob v 2. nadstropju | nadstropje (2.) | Dnevna soba |
| Fasada | cela stavba | Fasada |

- **Napaka** ima svoje stanovanje, zato filter »napake v stanovanju 12 / v kopalnicah« deluje tudi pri nalogi za celo stavbo. Pogled `naloga_po_stanovanju` razvije »celo stavbo« in »nadstropje« v posamezna stanovanja.
- **Zaloga materiala** se ne shranjuje, ampak izračuna iz premikov (naročilo + dokup − poraba − vračilo).
- **Pravice (RLS):** inženir vidi samo projekte, kjer je član; direktor vse projekte svojega podjetja in edini odobri zahtevke.

## Pregled nalog in sestavljanje naslovov

Pogled `task_overview` vrne po eno vrstico za vsako nalogo, do katere ima uporabnik dostop.
Oznake stanovanj združi v polje `apartment_labels`, zato se naloga za več stanovanj v planu
prikaže in šteje samo enkrat. Naloge se razvrščajo po fazah s ključem `project_phase_id`.
Za prikaz podrobnosti so na koncu pogleda še `created_at`, `completed_at`
in `completion_note`.

Naslov `title` ima obliko **lokacija · tip prostora – aktivnost**. Če tip prostora ni izbran,
odpade tudi ločilo `·`. Pogled uporabi shranjeno oznako nadstropja, ime tipa prostora in
besedilo aktivnosti. Primeri prikazujejo angleške naslove v aplikaciji.

| Obseg | S tipom prostora | Brez tipa prostora |
|---|---|---|
| Eno stanovanje | `Apartment 12 · Bathroom – Tiling` | `Apartment 12 – Painting` |
| Dve stanovanji | `Apartments 12, 13 · Kitchen – Installation` | `Apartments 12, 13 – Painting` |
| Tri ali več stanovanj | `5 apartments · Bathroom – Tiling` | `5 apartments – Painting` |
| Nadstropje | `2nd floor · Hallway – Painting` | `2nd floor – Painting` |
| Cela stavba | `Entire building · Bathroom – Tiling` | `Entire building – Finish coat` |

Pri obsegu `apartments` polje `apartment_labels` vsebuje vse vidne oznake izbranih stanovanj
istega projekta, tudi kadar naslov prikazuje le njihovo število. Vrstni red določa
`floor.sort_order`, nato se številčne oznake razvrstijo po številčni vrednosti (9 pred 10),
za njimi pa preostale po besedilu. Pri enakih oznakah odloča ID stanovanja.
Če ni vidnih povezav s stanovanji, je polje prazno, naslov pa izpusti tudi tip prostora
(npr. `Apartments not specified – Tiling`). Pri obsegih `floor` in `building` je polje vedno prazno.

Za celo stavbo smo namenoma spremenili prvotna primera iz naloge #22. Namesto »Vse kopalnice«
uporabimo `Entire building · Bathroom`. Tudi kadar tip prostora ni izbran, se naslov začne
z `Entire building`. Ime faze (npr. »Fasada«) ostane v ločenem polju `phase_name`.

Naloga zamuja (`is_overdue = true`), če ima rok pred današnjim datumom v bazi
(`current_date`) in njen status ni `completed`. Naloga brez roka ali z današnjim rokom ne zamuja.

Pogled ohrani tudi naloge izklopljenih faz. Tako upravljanje faz še vedno prikazuje njihove
števce, ob ponovnem vklopu pa so naloge spet vidne. Plan del prikazuje in šteje samo naloge
aktivnih faz. Enako pravilo velja za izračun napredka projekta (#9 in #21).

## Zaključek naloge (zaslona 06 in 07, #24)

Podatkovna baza namenoma dovoljuje prehode med vsemi veljavnimi statusi
naloge, da lahko pozneje omogočimo tudi ponovno odprtje. Vmesnik MVP te
možnosti ne ponuja. Naloga in napaka imata neodvisna življenjska cikla.
Prijava ali odprava napake ne spremeni statusa naloge, zaključek naloge
pa ne zapre odprtih napak.

V tabeli `task` sta čas zaključka `completed_at` (`timestamptz`) in opomba
`completion_note` (`text`) neobvezna. Sprožilec `set_task_completion` pred
vstavljanjem ali posodabljanjem vrstice pokliče `private.set_task_completion()`.
Ob prehodu v `completed` zapiše trenutni čas. Ob neposrednem vnosu že
zaključene naloge ohrani morebitni podani čas, na primer pri testnih podatkih.
Dokler je naloga zaključena, se čas ne spremeni niti ob urejanju neobvezne
opombe `completion_note`. Pri starejših nalogah neznani čas ostane `NULL`.
Sprožilec odstrani začetne in končne presledke ter prazno opombo pretvori
v `NULL`. Pri drugih statusih sta obe polji `NULL`.

Fotografije naloge so povezane z nalogo prek `photo.task_id`. Zapis vsebuje
še `id`, `author_id`, `storage_path` in `created_at`. Pri dodajanju fotografije
naloge je `defect_id` prazen. Po izbrisu profila je lahko `author_id` enak
`NULL`. Pravila za vnos in dostop so opisana v [arhitekturi](05-arhitektura-in-tehnologije.md).

## Pregled projektov in projekta (zaslona 01 in 03, #9 in #21)

Pogled `project_summary` vrne po eno vrstico za vsak projekt, do katerega ima uporabnik dostop.
Vsebuje osnovne podatke projekta (ime, naslov, `image_path`), število nadstropij in stanovanj,
števce nalog (vse, dokončane, v teku, nezačete) samo v aktivnih fazah, število zamujenih nalog
in zamudo najstarejše v dneh, število inženirjev ter imena faz, v katerih so naloge v teku.
Napredek je razmerje med dokončanimi in vsemi nalogami v aktivnih fazah (0 %, če nalog ni).
Naslovne fotografije aplikacija pridobi z enim klicem `createSignedUrls` (povezava velja 1 uro).

Za zaslon 03 (#21) pogled vsebuje še število odprtih napak (`open_defects`): napake projekta, katerih
status ni `resolved`. Napaka nima stolpca `project_id`, zato jih pogled šteje prek naloge in faze
projekta. En projekt aplikacija prebere z `fetchSummary`, ki vrne `notFound`, če projekta ni ali do
njega uporabnik nima dostopa (inženir tako ne more odpreti tujega projekta niti z vpisano potjo).
Finance, material, zahtevki in termini v prototipu nimajo podatkov, zato zaslon namesto vrednosti
prikaže »–«.

## Prijava napake in seznam napak (zaslona 10 in 12, #25)

Funkcija `public.report_defect` vrne UUID napake. Parametri:

| Parameter | Obvezen | Pravilo |
|---|---|---|
| `p_defect_id` | da | UUID, ki ga ustvari aplikacija; ponovni klic z istim ID-jem istega uporabnika le vrne ID |
| `p_task_id` | da | naloga projekta, do katerega ima uporabnik dostop |
| `p_note` | da | opis napake z vsaj enim znakom, ki ni presledek; shrani se brez začetnih in končnih presledkov |
| `p_severity` | ne | `low`, `medium` (privzeto), `high` ali `critical` |
| `p_apartment_id` | ne | stanovanje v obsegu naloge (`task_by_apartment`); brez stanovanja npr. za fasado |
| `p_due_date` | ne | rok za popravilo (`defect.due_date`), ne pred današnjim dnem |
| `p_photo_id` | ne | ID fotografije, ki jo je aplikacija že naložila v `<project_id>/defects/<photo_id>.jpg` |

Izvajalec (`contractor_id`) in tip prostora (`room_type_id`) se prepišeta iz naloge,
`reported_by` je prijavljeni uporabnik, začetni status je `open`. Funkcija v isti
transakciji doda prvi vnos v `defect_event` (`open`, »Defect reported.«) in vrstico
v `photo`. Ob napaki se ne shrani nič.

Kodo napake (`GR-001`, `GR-002` …) določi privzeta vrednost stolpca `code`
iz zaporedja `private.defect_code_seq`. Testni podatki imajo kode do `GR-008`,
zato se zaporedje v `seed.sql` nastavi na 8.

Pogled `defect_overview` (`security_invoker = true`) vrne po eno vrstico na napako:
kodo, projekt in ime projekta, nalogo in njeno aktivnost, oznako stanovanja,
tip prostora, ime in telefon izvajalca, resnost, status, opis, rok, `is_overdue`
(rok je minil in napaka ni odpravljena), čas prijave in pot prve fotografije.
Seznam napak (12) ga bere za en projekt ali za vse projekte uporabnika (zavihek
Napake) in vse sličice podpiše z enim klicem `createSignedUrls` (1 ura).
Pogled vrne tudi stroko izvajalca (`contractor_trade`). Podrobnosti naloge (06)
iz njega preberejo neodpravljene napake naloge.

## Podrobnosti napake (zaslon 13, #25)

Stolpec `defect_event.author_id` (lahko prazen, `on delete set null`) hrani
avtorja vnosa v zgodovino. Vnos ima novi status (`new_status`) ali pa je
opomba oz. fotografija brez statusa (`new_status` je prazen).

Funkcija `public.change_defect_status(p_defect_id, p_from, p_to, p_note)`
premakne napako iz statusa `p_from` v `p_to` in doda vnos v zgodovino.
Status se spremeni samo, če je napaka še vedno v statusu `p_from`, ki ga je
uporabnik videl; sicer jo je medtem spremenil nekdo drug (napaka `40001`) in
se ne shrani nič. Aplikacija ponudi le naslednji korak
(`open` → `reported` → `in_repair` → `resolved`).

Funkcija `public.add_defect_entry(p_defect_id, p_entry_id, p_note, p_with_photo)`
doda v zgodovino opombo, fotografijo (npr. popravila) ali oboje. `p_entry_id`
ustvari aplikacija enkrat za vsak vnos in je ID vnosa v `defect_event` in
fotografije. Fotografijo aplikacija najprej naloži v
`<project_id>/defects/<p_entry_id>.jpg`. Ponovni klic z istim ID-jem istega
uporabnika (npr. po izgubljenem odgovoru) ne shrani ničesar dvakrat; aplikacija
isti ID uporabi samo za isto opombo oz. isto fotografijo.

Risanje po fotografiji, pošiljanje na Viber in termini (zaslon 13 v mockupu)
niso del prototipa.

## Ustvarjanje naloge in hiter vnos izvajalca (zaslon 05, #23)

Funkcija `public.create_task` vrne UUID nove naloge. Obvezni parametri so
`p_project_phase_id` (aktivna faza projekta), `p_activity` (besedilo z vsaj enim
znakom, ki ni presledek ali drug beli znak) in `p_scope`. Faza določa projekt.
Začetni status naloge je `not_started`.

| Obseg | `p_floor_id` | `p_apartment_ids` |
|---|---|---|
| `building` | Brez nadstropja | Brez stanovanj |
| `floor` | Eno nadstropje projekta | Brez stanovanj |
| `apartments` | Brez nadstropja | Eno ali več različnih stanovanj istega projekta, lahko v različnih nadstropjih |

Če polje stanovanj izpustimo, mu dodelimo vrednost `null` ali podamo prazno polje,
ni izbrano nobeno stanovanje. RPC zavrne neznane ali podvojene ID-je stanovanj
in vrednosti `null` med ID-ji. Nalogo in povezave s stanovanji shrani v eni
transakciji. Ob napaki se ne shrani nič. Nadomestni naslov za naloge brez
izbranih stanovanj se prikaže tudi v predogledu. Naloge z obsegom `apartments`
ni mogoče shraniti, dokler ni izbrano vsaj eno stanovanje.

Parametri `p_room_type_id`, `p_contractor_id`, `p_agreed_price` in `p_due_date` so neobvezni.
Pri izbiri »All« ima tip prostora vrednost `null`. Izvajalec mora pripadati
podjetju prijavljenega uporabnika. Cena se shrani v obstoječi stolpec tipa
`numeric(14,2)` in ne sme biti negativna. Aktivnost opisuje delo (npr. `Tiling`).
Če je tip prostora izbran, ga pogled sam vključi v naslov.

V prototipu uporabnik izvajalca vnese ročno v kratkem obrazcu na zaslonu 05.
Obvezno je le ime izvajalca. Telefonska številka in obrt sta neobvezni.
Izvajalec se shrani ločeno, zato ostane na voljo tudi po preklicu ustvarjanja naloge.
V prihodnji različici bo uporabnik lahko izbral stik iz telefonskega imenika.
Aplikacija bo v istem obrazcu vnaprej izpolnila ime in telefonsko številko ter
uporabila obstoječe zaledje. Prototip nima dostopa do telefonskega imenika.

## Privzete faze gradnje

Vsak nov projekt ob ustvarjanju samodejno dobi 22 privzetih faz v spodnjem vrstnem redu (prožilec `copy_default_phases` na tabeli `project`). Seznam je pripravil inženir naročnika za stanovanjsko stavbo. Vodovod in elektrika imata dve fazi: v prvi se cevi in kabli vgradijo v stene, v drugi se po keramiki namestijo sanitarije, stikala in svetila. Podfaze (npr. armatura, beton, zidanje), vzporedna dela (klimatizacija, montaža dvigala) in izvajalci so naloge znotraj faz. Vrstni red faz na posameznem projektu (npr. zamenjava 13 in 14) se spreminja v `project_phase.sort_order`. V bazi so imena faz v angleščini.

| # | Faza | Ime v bazi |
|---|---|---|
| 1 | Zakoličenje in posnetek terena | Site survey and setting out |
| 2 | Izkop | Excavation |
| 3 | Groba gradnja | Structural shell |
| 4 | Krovska dela | Roofing |
| 5 | Zunanje stavbno pohištvo | Exterior windows and doors |
| 6 | Vodovod (1. faza) | Plumbing (first fix) |
| 7 | Elektrika (1. faza) | Electrical (first fix) |
| 8 | Ometi | Plastering |
| 9 | Fasada | Facade |
| 10 | Suhomontažna dela | Drywall |
| 11 | Gletanje | Skim coating |
| 12 | Estrihi | Floor screed |
| 13 | Slikopleskarska dela | Painting |
| 14 | Keramika | Tiling |
| 15 | Vodovod (2. faza) | Plumbing (second fix) |
| 16 | Elektrika (2. faza) | Electrical (second fix) |
| 17 | Ograje | Railings |
| 18 | Talne obloge | Flooring |
| 19 | Notranja vrata | Interior doors |
| 20 | Zunanja ureditev | Landscaping |
| 21 | Preizkus inštalacij | Installation testing |
| 22 | Tehnični pregled in uporabno dovoljenje | Technical inspection and occupancy permit |

> **Implementacija:** `supabase/migrations/` uporablja angleška imena tabel in stolpcev. Preslikava imen in vrednosti statusov sta v [Lokalni razvoj](razvoj-lokalno.md#database), pravice dostopa pa v razdelku [Pravice dostopa](05-arhitektura-in-tehnologije.md#pravice-dostopa).
