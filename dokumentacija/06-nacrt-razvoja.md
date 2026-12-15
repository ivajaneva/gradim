# 6. Načrt razvoja

Naloge si člani ekipe razdelijo sproti prek GitHub Issues.

## Mejniki

| Mejnik | Okvirni rok | Vsebina |
|---|---|---|
| **M1** Načrtovanje | 20. 11. 2026 | dokumentacija, mockupi, repozitorij, Issues, CI |
| **M2** Osnova | sredina decembra | prijava, projekti z nadstropji in stanovanji, faze in naloge, navigacija |
| **M3** Ključne funkcije | sredina januarja | napake in Viber, koledar, material in zahtevki, izvajalci, RLS, push, lokalna kopija |
| **M4** Zaključek | konec januarja | pregled podjetja, testi, popravki po povratnih informacijah naročnika, predstavitev |

## Način dela

- Vsaka naloga je **GitHub Issue** z odgovorno osebo, prioriteto in mejnikom. Statusi na tabli GitHub Projects so **Todo → In Progress → PR → Done**.
- Funkcionalnosti in običajne popravke razvijamo na vejah `feature/…` in `fix/…` iz aktualnega `dev`. Spremembe združujemo v `dev` prek PR-ja s **Squash merge**. Veja `main` je namenjena stabilnim izdajam. Nujni popravki se začnejo na veji `hotfix/…` iz `main`.
- Vejo naloge posodobimo z združitvijo iz ciljne veje prek GitHubove možnosti **Update branch** z merge commitom ali z enakovrednim lokalnim postopkom. Pri rednem posodabljanju vej ne uporabljamo rebasea ali prisilnega pusha. Pred združitvijo PR-ja sta obvezna posodobljena veja in uspešen CI.
- Na `main` in `dev` je samodejna razveljavitev odobritev izklopljena. Posodobitev veje, enostavna razrešitev konflikta in manjši nefunkcionalni popravki lahko sledijo odobritvi brez novega pregleda. Nove funkcionalnosti, kritične spremembe in razrešitve konfliktov, ki vplivajo na logiko aplikacije, zahtevajo ponoven pregled in odobritev.
- Po izdaji po potrebi odpremo PR iz `main` v `dev`. Po nujnem popravku ta PR odpremo za prenos popravka v razvojno vejo. V obeh primerih uporabimo **Squash merge**.
- Naloga je končana, ko je sprememba preizkušena na napravi, kadar je to relevantno, pregledana in ima uspešen CI.
- Tedenski kratek sestanek ekipe.

Podrobna navodila za veje, pregled sprememb, zaščito vej in izdaje so v [CONTRIBUTING.md](../CONTRIBUTING.md).
