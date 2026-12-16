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
