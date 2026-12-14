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

## Sign-in

Users sign in with email and password (Supabase Auth). There is no sign-up in
the app: accounts and their `profile` rows (role and company) are created in
Supabase.

- The session is stored on the device, so the user stays signed in after a restart.
- After sign-in the app loads the user's `profile`. An account without one is
  signed out with a message, because RLS gives it no data.
- The router sends a user who is not signed in to the sign-in screen. A
  sign-out replaces the navigation stack and rebuilds every repository, so no
  data of the previous user remains in memory.
- A wrong password and a missing connection show different messages
  (`Failure.invalidCredentials`, `Failure.noConnection`).

## Pravice dostopa

Access to the data is enforced in the database with row level security (RLS),
so the same rules apply to the app, the REST API and Storage.

### Who reads what

| Data | Director | Engineer | Other signed-in users, not signed in |
| --- | --- | --- | --- |
| `company`, `profile`, `contractor` | own company | own company | nothing |
| `project` and linked data: `project_member`, `project_phase`, `floor`, `apartment`, `task`, `task_apartment`, `defect`, `defect_event`, `photo`, view `task_by_apartment` | all projects of the company | only projects where they are a member | nothing |
| `phase` (default phases), `room_type` | all | all | read-only, also without sign-in |
| `appointment`, `material`, `material_movement`, `material_request` | nothing yet | nothing yet | nothing |

- A membership in a project of another company grants nothing.
- An account without a row in `profile` (no role, no company) sees no data.
- A photo linked to both a task and a defect is visible only if both are.
- Self-registration is on, but a self-registered account has no `profile` row,
  so it sees no data until a `profile` row (role and company) is added.

### Writing

Signed-in users have only `select` on the tables. Each feature adds the writes
it needs in its own migration: a `grant` (when possible for single columns, for
example `grant update (is_active) on public.project_phase`) and an RLS policy.
Operations that change several tables at once go through SQL functions.

Write policies for project data use `private.can_access_project(...)`, so a
director can do everything an engineer can, on every project of the company.
Rules only for directors (creating a project, approving material requests,
company statistics) additionally check `private.is_director()`.

### Helper functions

The policies use functions in the `private` schema. They are `security
definer`, so they read `profile`, `project` and `project_member` regardless of
the user's own read rules, and only `authenticated` may execute them.

| Function | Returns |
| --- | --- |
| `private.current_company_id()` | company of the signed-in user, `null` without a profile |
| `private.is_director()` | whether the signed-in user is a director |
| `private.can_access_project(project_id)` | director of the project's company, or a member from the same company |

`private.can_access_photo_object` (Storage) uses the same functions, so photo
access does not depend on the read rules of the tables. Only a director
changes a project's cover photo.

### Tests

The rules are covered by pgTAP tests in `supabase/tests/database/` and by the
photo storage integration tests. Both run in CI (`supabase-tests` job) and
locally as described in [Local development](razvoj-lokalno.md#database-tests-pgtap).
