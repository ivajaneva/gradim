# Local development: Supabase

We have no development server. Everyone runs their own database locally, with the same schema and test data.

## Prerequisites

- [Docker Desktop](https://www.docker.com/products/docker-desktop/), **running**
- [Node.js](https://nodejs.org/) 20 or newer (only used to run the Supabase CLI through `npx`)

Everyone uses the same CLI version, **3.5.0**, so nothing has to be installed globally.

## Running it

Run from the repository root:

```bash
npx supabase@3.5.0 start      # start; the first run downloads images and takes a few minutes
npx supabase@3.5.0 db reset   # recreate the database from migrations + seed.sql
npx supabase@3.5.0 status     # addresses and keys
npx supabase@3.5.0 stop       # stop (data is kept)
```

The first `start` already applies the migrations and the test data. Run `db reset` after pulling new migrations or whenever you want clean data. It deletes everything you entered yourself.

| What | Address |
|---|---|
| API (used by the app) | `http://127.0.0.1:54321` |
| Studio (browse tables) | `http://127.0.0.1:54323` |
| PostgreSQL | `postgresql://postgres:postgres@127.0.0.1:54322/postgres` |

Only the services we use are enabled: database, auth, REST API, gateway, storage and Studio. Realtime, Edge Functions, the test mail server and log analytics are off in `supabase/config.jsonc`; enable a section there when a feature needs it.

## Test accounts

All accounts use the password **`Gradim123!`**.

| E-mail | Name | Role | Projects |
|---|---|---|---|
| `director@gradim.test` | Marko Jović | director | all (not listed as a member) |
| `engineer1@gradim.test` | Ana Stanković | engineer | Liman 4 Residential Building |
| `engineer2@gradim.test` | Nikola Perić | engineer | Zlatibor Family House |

Self-registration is enabled (`auth.enable_signup` in `supabase/config.jsonc`). A self-registered account has no `profile` row, so no role or company, but under the temporary access rights below it can still read all rows. For a permanent test account, extend `supabase/seed.sql`.

## App configuration

Copy `env/local.example.json` to `env/local.json` (not committed) and fill it in:

- `SUPABASE_URL`: see the table below
- `SUPABASE_ANON_KEY`: the *publishable* key printed by `npx supabase@3.5.0 status`

```bash
flutter run --dart-define-from-file=env/local.json
```

The app does not read these values yet; the Supabase client is added in issue #5.

## Connecting a phone

| Where the app runs | `SUPABASE_URL` |
|---|---|
| Android emulator | `http://10.0.2.2:54321` |
| Real phone | `http://<computer IP>:54321` |

For a real phone, the phone and the computer must be on the same Wi-Fi network.

1. Find the computer's IP address: `ipconfig` on Windows (the IPv4 address of the **Wi-Fi / WLAN** adapter), `ipconfig getifaddr en0` on macOS. Ignore virtual adapters (VirtualBox, WSL, Hyper-V), which also show an IP.
2. Open this in the **phone's browser** (emulator: use `10.0.2.2`):

   ```
   http://<computer IP>:54321/auth/v1/health?apikey=<publishable key>
   ```

3. A reply containing `"name":"GoTrue"` means the phone reaches the local database.

If the page does not load:

- Windows Firewall may be blocking the port. In an **administrator** PowerShell:

  ```powershell
  New-NetFirewallRule -DisplayName "Supabase local" -Direction Inbound -Protocol TCP -LocalPort 54321 -Action Allow
  ```

- Some networks (guest or university Wi-Fi) block traffic between devices. Use a phone hotspot or a home network.
- The IP address changes when you switch networks.

> The local keys and test passwords are public. Do not leave Supabase running on a public network, and remove the firewall rule when you no longer need it (`Remove-NetFirewallRule -DisplayName "Supabase local"`).

## Database

- Schema: `supabase/migrations/`. Change it by **adding a new migration** (`npx supabase@3.5.0 migration new <name>`), not by editing a merged one and not by clicking in Studio.
- Test data: `supabase/seed.sql`.
- New tables are not exposed automatically: each migration must `grant` access, enable RLS and add policies.

### Temporary access rights

For now every signed-in user can **read all rows**, nobody can write from the app, and anonymous users get nothing. This means an engineer currently sees all projects. Feature issues replace the `temp_read_authenticated` policies with role-based rules.

### Names compared to the data model

The database uses English names; [the data model](04-podatkovni-model.md) and the issues use Slovene ones.

| Model | Database | Model | Database |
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
| izvajalec | `contractor` | naloga_po_stanovanju (view) | `task_by_apartment` |

| Field | Values |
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
