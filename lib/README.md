# Struktura kode (`lib/`)

Aplikacija sledi [uradnemu vodiču za arhitekturo Flutter aplikacij](https://docs.flutter.dev/app-architecture/guide) (MVVM): zaslon (View) + ViewModel v UI sloju, repozitoriji v podatkovnem sloju. Za stanje in povezovanje razredov uporabljamo Riverpod.

```
lib/
├── main.dart            zagon: konfiguracija, Supabase, ProviderScope
├── app/                 aplikacija kot celota: tema (theme.dart), usmerjanje (router.dart),
│                        spodnja navigacija (app_shell.dart), sporočilo o manjkajoči konfiguraciji
├── core/                skupna infrastruktura brez zaslonov: konfiguracija, Supabase, Result/Failure
├── models/              podatkovni modeli (en razred = ena vrstica tabele)
├── repositories/        edini dostop do baze, en repozitorij na tip podatkov
├── ui/core/             skupni gradniki zaslonov (kartica, značka, napredek, stanja, glava)
└── ui/<zaslon>/         zaslon in njegov ViewModel
```

Primer celotne funkcionalnosti je **tipi prostorov** (`room_types`).

## Nova funkcionalnost: vedno iste datoteke

| # | Datoteka | Naloga | Primer |
|---|---|---|---|
| 1 | `models/<ime>.dart` | ena vrstica tabele, `fromJson` | `room_type.dart` → `RoomType` |
| 2 | `repositories/<ime>_repository.dart` | branje in pisanje v bazo, vrača `Result` | `room_type_repository.dart` |
| 3 | `ui/<zaslon>/<zaslon>_view_model.dart` | stanje zaslona in akcije (`reload`, `save` …) | `room_types_view_model.dart` |
| 4 | `ui/<zaslon>/<zaslon>_screen.dart` | samo izris iz skupnih gradnikov, brez logike in brez baze | `room_types_screen.dart` |
| 5 | `test/ui/<zaslon>/<zaslon>_screen_test.dart` | widget test z lažnim repozitorijem | `room_types_screen_test.dart` |

Če model ali repozitorij že obstaja, ga ne ustvarjamo znova – repozitoriju dodamo metodo. Nov je samo ViewModel + zaslon.

Postopek:

1. Model (če ga še ni).
2. Repozitorij ali nova metoda v obstoječem.
3. ViewModel – kopiraj `room_types_view_model.dart`.
4. Zaslon – kopiraj `room_types_screen.dart`: `ScreenHeader`, `LoadingState`, `ErrorState` (z Retry), `EmptyState` in podatki v `AppCard` (glej [Tema in skupni gradniki](#tema-in-skupni-gradniki)).
5. Pot v `app/router.dart`: konstanta v `AppRoutes` + `GoRoute` v pravem zavihku (glej [Zaslon v zavihku](#zaslon-v-zavihku)).
6. Test – kopiraj `room_types_screen_test.dart`.
7. `flutter analyze` in `flutter test`.

## Kam gre koda

| Vprašanje | Kam |
|---|---|
| Kako je videti vrstica tabele? | model |
| Branje ali pisanje v bazo? | repozitorij |
| Kaj prikaže zaslon, kaj se zgodi ob kliku? | ViewModel |
| Kako je videti (gumbi, seznami)? | zaslon, iz skupnih gradnikov |
| Barve, pisava, velikosti? | `app/theme.dart` |
| Gradnik, ki ga uporablja več zaslonov? | `ui/core/` |
| Nekaj, kar uporabljajo vsi (Result, konfiguracija)? | `core/` |

Zaslon brez podatkov in brez akcij (npr. začetni zaslon) ViewModela ne potrebuje.

Ko bo potrebno, dodamo še dve mapi:

- `use_cases/` – poslovno pravilo, ki združuje več repozitorijev, je zapleteno ali ga uporablja več ViewModelov (npr. prijava napake: shrani napako + fotografijo + dogodek, nato odpri Viber).
- `services/` – zunanji viri razen baze (Viber, kamera, push obvestila).

## Poimenovanje

| Kaj | Datoteka | Razred | Provider |
|---|---|---|---|
| Model | `project.dart` | `Project` | – |
| Repozitorij | `project_repository.dart` | `ProjectRepository` | `projectRepositoryProvider` |
| ViewModel | `projects_view_model.dart` | `ProjectsViewModel` | `projectsViewModelProvider` |
| Zaslon | `projects_screen.dart` | `ProjectsScreen` | – |

Koda, imena in poti so v angleščini.

## Riverpod

Uporabljamo samo dve vrsti providerjev:

- `Provider` – za repozitorije (in pozneje storitve, use case). Ustvari se enkrat in se ne spreminja.
- `AsyncNotifierProvider` – za ViewModele. Hrani stanje zaslona (nalaganje / podatki / napaka) in ob spremembi sam osveži zaslon.

Pravila:

- v `build(...)` uporabljamo `ref.watch(...)`, v akcijah in ob kliku `ref.read(...)`;
- metode ViewModela kličemo prek `ref.read(<ime>ViewModelProvider.notifier)`;
- v testih repozitorij zamenjamo z lažnim: `<ime>RepositoryProvider.overrideWithValue(...)`.

## Seja in prijava

| Kaj | Kje |
|---|---|
| Prijava, odjava, profil prijavljenega uporabnika | `repositories/auth_repository.dart` (`AuthRepository`) |
| Id prijavljenega uporabnika in njegov `Profile` (ime, vloga, podjetje) | `app/session.dart`: `currentUserIdProvider`, `currentProfileProvider` |
| Preusmeritve | `app/router.dart`: `routerProvider` |

Pravila:

- **Vsak provider repozitorija s podatki uporabnika gleda `currentUserIdProvider`**
  (glej `roomTypeRepositoryProvider`). Ob odjavi ali menjavi uporabnika se
  repozitorij in vsi ViewModeli, ki ga uporabljajo, ustvarijo znova, zato ne
  ostanejo podatki prejšnjega uporabnika.
- Neprijavljen → `/login`. Prijavljen → `/projects`, ko se profil naloži.
  Preusmeritev zamenja celoten sklad zaslonov, zato gumb Nazaj po odjavi ne
  prikaže nobenih podatkov.
- Nove zaslone dodajaj v zavihke (glej [Zaslon v zavihku](#zaslon-v-zavihku)), ne poleg `/login`.
- Račun brez vrstice v `profile` se odjavi s sporočilom (`GradimApp`).
- Preverjanje vloge v UI: `profile.isDirector` iz `currentProfileProvider`.
  Ista pravila v bazi uveljavlja RLS.

## Tema in skupni gradniki

Videz je po mockupih (`dokumentacija/mockupi/izvor/style.css`): oranžna `#f26a1b`, temna `#1f2430`, bele zaobljene kartice na sivem ozadju `#f3f4f6`, pisava Inter (v `assets/fonts/inter/`, deluje brez interneta).

- `app/theme.dart`: `buildAppTheme()` (tema za `MaterialApp`), barve v `AppColors`, `minTapSize` (48 dp).
- Na zaslonu ne pišemo barv in velikosti pisave na roko: vzamemo jih iz teme (`Theme.of(context).textTheme`, `colorScheme`) ali iz `AppColors`. Gumbi (`FilledButton`, `OutlinedButton`) in polja so že oblikovani v temi.
- Vse, kar se tapne, je veliko vsaj 48 dp – aplikacija se uporablja na gradbišču, tudi z rokavicami.

Skupni gradniki v `ui/core/`:

| Gradnik | Datoteka | Uporaba |
|---|---|---|
| `ScreenHeader` | `screen_header.dart` | glava zaslona (`Scaffold.appBar`): naslov, podnaslov, okrogel gumb Nazaj (samo če je kam nazaj), akcije desno z `headerButtonStyle` |
| `AppCard` | `app_card.dart` | bela zaobljena kartica, z `onTap` jo lahko tapneš |
| `StatusBadge` | `status_badge.dart` | značka statusa, barva z `BadgeTone` (npr. zamuja = `red`, po planu = `green`, v teku = `orange`) |
| `ProgressLine` | `progress_line.dart` | vrstica napredka z odstotkom (vrednost 0–1) |
| `LoadingState` | `loading_state.dart` | nalaganje |
| `EmptyState` | `empty_state.dart` | prazen seznam: ikona, naslov, besedilo |
| `ErrorState` | `error_state.dart` | napaka: sporočilo za `Failure` (`failureMessage`) ali sporočilo zaslona (`message`) in gumb Retry |
| `DefectStatusLabel`, `DefectSeverityLabel` | `defect_labels.dart` | besedilo in barva statusa in resnosti napake (`status.label`, `status.tone`), enako na vseh zaslonih |

Nov gradnik dodamo v `ui/core/`, ko ga potrebujeta vsaj dva zaslona, in mu napišemo widget test v `test/ui/core/`.

## Zaslon v zavihku

Spodnja navigacija ima 5 zavihkov: *Projects · Calendar · Defects · Material · Contractors* (`AppTab` v `app/app_shell.dart`). V `app/router.dart` so v `StatefulShellRoute.indexedStack`, vsak zavihek je ena `StatefulShellBranch` s svojim skladom zaslonov. Ko preklopiš zavihek in se vrneš, je vse, kot si pustil (odprt zaslon, pomik seznama). Ponoven tap na odprt zavihek vrne na njegov prvi zaslon. Zavihki brez zaslonov zaenkrat prikažejo `ComingSoonScreen`.

| Kaj | Kako |
|---|---|
| Podzaslon, spodnja navigacija ostane (npr. pregled projekta, plan del) | `GoRoute` v `routes:` poti zavihka, npr. `path: ':id'` pod `/projects` → `/projects/:id`; odpreš s `context.push(...)` |
| Obrazec čez cel zaslon, brez navigacije (npr. nova naloga, prijava napake) | `GoRoute` z `parentNavigatorKey: rootNavigatorKey` (ključ v `routerProvider`) |
| Prvi zaslon zavihka (npr. seznam napak namesto »Coming soon«) | v veji zavihka zamenjaj `_comingSoonBranch(...)` s `StatefulShellBranch` z našim `GoRoute` |
| Skok v drug zavihek | `context.go(AppRoutes.<zavihek>)` |

Primer: `/projects/room-types` je podzaslon v zavihku *Projects*. Pot zapišemo samo enkrat, kot konstanto v `AppRoutes`.

## Napake

Vsaka metoda repozitorija vrne `Result`: `Success(podatki)` ali `Failed(Failure)`. Klic v bazo zavijemo v `guard(...)`, ki ujame vsako izjemo in jo pretvori v `Failure` (`noConnection`, `notAuthenticated`, `invalidCredentials`, `noPermission`, `notFound`, `conflict`, `unknown`). Zaslon za vsak `Failure` prikaže `ErrorState` (sporočilo in gumb Retry) – aplikacija se ne sesuje.

## Zagon

```bash
flutter run --dart-define-from-file=env/local.json
```

V VS Code isto naredi F5 (konfiguracija v `.vscode/launch.json`). Brez `env/local.json` aplikacija prikaže sporočilo o manjkajoči konfiguraciji. Nastavitev lokalne baze: [razvoj-lokalno.md](../dokumentacija/razvoj-lokalno.md).