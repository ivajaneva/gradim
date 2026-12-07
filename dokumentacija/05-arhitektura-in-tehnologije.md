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
