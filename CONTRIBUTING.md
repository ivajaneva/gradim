# Sodelovanje pri razvoju Gradim

## Namen in struktura vej

| Veja | Namen | Izhodišče |
| --- | --- | --- |
| `main` | Stabilne izdaje aplikacije | |
| `dev` | Privzeta razvojna veja | |
| `feature/<issue>-<kratko-ime>` | Razvoj funkcionalnosti | `dev` |
| `fix/<issue>-<kratko-ime>` | Odpravljanje napak | `dev` |
| `hotfix/<issue>-<kratko-ime>` | Nujni popravki stabilne izdaje | `main` |

## Potek dela

1. Prevzemi GitHub Issue in nastavi odgovorno osebo.
2. Na projektni tabli premakni nalogo v **In Progress**.
3. Preklopi na lokalno vejo `dev` in jo posodobi.
4. Iz posodobljene veje ustvari vejo naloge.

   ```bash
   git switch dev
   git pull --ff-only origin dev
   git switch -c feature/7-spodnja-navigacija
   ```

5. Izvedi spremembe in jih razdeli na manjše, smiselne commite s številko naloge.

   ```bash
   git add lib/main.dart
   git commit -m "Dodana spodnja navigacija (#7)"
   ```

6. Pred odpiranjem PR pridobi aktualni `dev` in izvedi rebase svoje veje.

   ```bash
   git fetch origin
   git rebase origin/dev
   ```

7. Lokalno formatiraj spremenjene datoteke Dart ter zaženi analizo in teste. Spodnji primer velja za spremembo v `lib/main.dart`.

   ```bash
   dart format lib/main.dart
   flutter analyze
   flutter test
   ```

8. Potisni vejo naloge in na GitHubu odpri PR proti `dev`. Uporabi [predlogo za PR](.github/pull_request_template.md) in v naslov dodaj številko naloge, na primer `[UI] Spodnja navigacija (#7)`.

   ```bash
   git push -u origin feature/7-spodnja-navigacija
   ```

9. V opis PR vpiši `Closes #<issue>`, na primer `Closes #7`. Preveri, ali je naloga prikazana v razdelku **Development**. Ob združitvi v privzeto vejo `dev` GitHub zapre povezano nalogo. [Povezovanje PR z nalogo v GitHubu](https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue)
10. Pridobi odobritev drugega člana in počakaj, da CI uspešno zaključi preverjanje. Razreši vse razprave iz pregleda.
11. Ko so izpolnjeni vsi zahtevani pogoji, član ekipe ročno izvede **Squash merge** v vejo `dev`. Po uspešni združitvi GitHub samodejno izbriše oddaljeno vejo `feature/*`.

## Zaščita vej

Za `main` in `dev` veljajo enake zahteve za dostop in pregled.

- Neposreden push, force push in brisanje zaščitenih vej so prepovedani.
- Za spremembe je obvezen PR z najmanj eno odobritvijo drugega člana.
- Preverjanje CI `flutter-checks` mora biti uspešno, veja PR pa mora biti pred združitvijo posodobljena glede na ciljno vejo.
- Nove spremembe v PR razveljavijo prejšnje odobritve. Pred združitvijo morajo biti razrešene vse razprave iz pregleda.
- V `dev` je dovoljen samo **Squash merge**, v `main` pa samo **Merge commit**.
- **Auto-merge** je neobvezna možnost za posamezen PR. Privzeti postopek je ročna združitev. Če vključiš Auto-merge, GitHub združi PR, ko so izpolnjeni vsi zahtevani pogoji.

## GitHub Issues in projektna tabla

- Novo nalogo odpri s [predlogo Razvojna naloga](.github/ISSUE_TEMPLATE/task.md). Opiši cilj, korake izvedbe in preverljive kriterije sprejemljivosti. Določi odgovorno osebo in po potrebi mejnik.
- Uporabi oznako `UI` za uporabniški vmesnik, `BE` za strežniški del ali `ORG` za organizacijsko delo. Nalogi dodeli nizko, srednjo ali visoko prioriteto.
- V [predlogi za PR](.github/pull_request_template.md) opiši spremembe, poveži nalogo, pri spremembah vmesnika dodaj posnetke zaslona in izpolni kontrolni seznam.
- Statusi na tabli so **Todo → In Progress → PR → Done**. Odprte naloge se samodejno dodajo v projekt. Ob povezavi s PR se naloga samodejno premakne v **PR**, ob zaprtju pa v **Done**.

## CI

Potek [Gradim Flutter CI](.github/workflows/flutter-ci.yml) se zažene ob pushih v `main` in `dev` ter ob PR-jih, ki ciljajo na ti veji. Opravilo `flutter-checks` izvede naslednje korake.

1. `flutter pub get` namesti odvisnosti.
2. `flutter analyze` izvede statično analizo kode.
3. `flutter test` zažene teste aplikacije.
4. `flutter build apk --debug` zgradi APK za preizkušanje na Androidu.
5. GitHub Actions shrani `app-debug.apk` kot artefakt `gradim-debug-apk` za 30 dni. Artefakt je na voljo pri ustreznem zagonu v zavihku **Actions**.

## Izdaje in hotfix

1. Za izdajo odpri PR iz `dev` v `main`, na primer `Izdaja v0.1.0`.
2. Pred združitvijo preizkusi aplikacijo na telefonu ter pridobi odobritev in uspešen CI. PR združi z možnostjo **Merge commit**.
3. Commit izdaje na `main` označi z verzijsko oznako, na primer `v0.1.0`. Ustvari izdajo v GitHub Releases in priloži APK za isti commit.

Za nujni popravek stabilne izdaje ustvari vejo `hotfix/<issue>-<kratko-ime>` iz aktualnega `main`. PR odpri proti `main` in po enakih preveritvah izdaj popravek, na primer `v0.1.1`.

```bash
git switch main
git pull --ff-only origin main
git switch -c hotfix/23-popravek-prijave
```


## Jezikovne konvencije

Za uskladitev ekipe predlagamo naslednjo rabo jezikov.

- Slovenščina za GitHub Issues, opise PR-jev, sporočila commitov in projektno dokumentacijo.
- Angleščina za programsko kodo, tehnična poimenovanja, podatkovno bazo, Storage in konfiguracijo CI.
