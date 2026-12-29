# KostKu — Checkpoint T14: Database Cloud

## Implementation
- Authentication remains Supabase Auth with the existing project, profile table and role routing; no dummy login.
- Owner CRUD: SQLite transaction first, durable pending operation, repeatable UUID, background retry every 20 seconds while signed in; cloud acknowledgement updates is_synced. Updates use revision checks. Cloud deletion is logical (deleted=true, listed=false).
- PostgreSQL data: public.kostku_properties. Private bucket kostku-property-photos contains actual image bytes. Only published, non-deleted properties are readable by other signed-in users. Writes go through the owner-authorized RPC kostku_apply_property.
- Tenant: reads online catalogue from PostgreSQL, including photos, facilities, price, availability and coordinates. Realtime uses kostku_catalog_state to refetch the entire catalogue after publication, editing or removal; fallback checks every 30 seconds while browsing.
- Legacy T12/13 owner records receive stable UUIDs and sync as private drafts. To publish, edit the property and enable "Publikasikan kost". No automatic publishing of older local addresses or images.
- Local guest workspace is unchanged and not uploaded. Existing Auth, filters, GPS, camera, sensors, UI remain in use.

## Run once: SQL migration
1. Run the PowerShell installer first (it backs up source and runs analyze/tests).
2. In the same Supabase project as the existing kostku_profiles table, open SQL Editor -> New query.
3. Paste the complete content of supabase/migrations/002_kostku_properties.sql, then Run once.
4. Check result: 3 table names with rowsecurity=true. In Table Editor, public schema, select kostku_properties. In Storage, check private kostku-property-photos bucket.
5. Keep Confirm email setting appropriate to testing; enable verification and configure email delivery before actual public rollout. Never use a secret/service_role key in Flutter or Git.
6. If SQL returns an error, stop, send the complete error. Do not drop tables or rerun partial sections. Migration is transactional.
7. If migration already succeeded, do not run it again. Use the SELECT below to inspect.

```sql
select name, area, monthly_price, total_rooms, available_rooms,
       listed, deleted, revision, cardinality(photo_paths) as photo_count,
       updated_at
from public.kostku_properties
order by updated_at desc;
```

## Run web at the existing origin
Use the same regular Chrome browser/profile and http://localhost:8082 used in T12 to keep existing browser-local database. Stop any prior flutter run with q. Paste URL and publishable key values into the prompts (not the secret key). 

```powershell
cd "$env:USERPROFILE\kostku"
$sbUrl = (Read-Host "Supabase Project URL").Trim()
$sbKey = (Read-Host "Supabase Publishable Key").Trim()
if ($sbUrl -notmatch '^https://[a-z0-9-]+\.supabase\.co/?$' -or -not $sbKey.StartsWith('sb_publishable_')) { throw 'Invalid Supabase configuration' }
Start-Process powershell -ArgumentList '-NoProfile','-Command','Start-Sleep -Seconds 45; Start-Process chrome.exe http://localhost:8082'
flutter run -d web-server -t lib/main.dart --web-port=8082 "--dart-define=SUPABASE_URL=$sbUrl" "--dart-define=SUPABASE_PUBLISHABLE_KEY=$sbKey"
```

The browser may open before compilation has finished; refresh once after terminal serves http://localhost:8082. Alternative: flutter run -d chrome opens a temporary browser profile; use a separate demo account or browser for cross-device testing.
 
## Manual end-to-end verification (record actual outcomes, don't mark before testing)

| ID | Scenario | Expected | Actual |
|---|---|---|---|
| T14-01 | Sign in as owner | Correct owner dashboard, same Auth identity | |
| T14-02 | Add a named kost, price, rooms, Wi-Fi, photo, location; publish | Local save then Dipublikasikan; row listed=true, deleted=false and photo_count>=1 in dashboard | |
| T14-03 | Tenant signs in on another device/incognito/private browser | Same listing visible with price/facilities/photo; location search remains functional | |
| T14-04 | Owner edits price while tenant catalogue is open | Revision increases in dashboard; tenant receives changed price without manual refresh (note measured elapsed time) | |
| T14-05 | Disable network after signing in; add new property and photo | Kost tersimpan; pending change shown; no new cloud row yet | |
| T14-06 | Re-enable network | Automatic retry; pending count returns to 0; row appears only once in Supabase | |
| T14-07 | Owner unpublishes property | Tenant catalogue no longer displays it; owner still sees private draft | |
| T14-08 | Owner deletes property | Local row hidden; server deleted=true, listed=false; tenant cannot access listing | |
| T14-09 | Owner signs in on another device | Acknowledged owner data restored from cloud, including photos | |
| T14-10 | Different owner and tenant account | Cannot edit/delete other owner's property, private listing not shown | |
| T14-11 | Guest mode | Still uses local storage only | |
| T14-12 | Analyze/tests | Actual terminal shows no issues / all tests passed | |

For offline simulation on Chrome use DevTools Network > Offline on owner tab only. Stay logged in; do not refresh while offline. Re-enable Online. Capturing before/after is important. To verify Realtime (rather than periodic fallback), observe within 30 seconds while both apps are open, and repeat with a second price change.

## Screenshot captions (use only after each result really occurs)
1. Owner add/edit: "Pemilik menambahkan dan memublikasikan data kost melalui KostKu. Informasi properti, fasilitas, foto, lokasi, serta harga tersimpan dan dikirim ke database cloud."
2. Supabase Table Editor: "Data kost yang sama terlihat pada tabel kostku_properties. Kolom listed, revision dan waktu pembaruan menunjukkan hasil penyimpanan cloud."
3. Tenant separate browser/device: "Akun penyewa pada perangkat berbeda dapat melihat properti yang dipublikasikan oleh pemilik beserta informasi harga, fasilitas, dan foto."
4. Offline/online before and after: "Saat koneksi terputus, perubahan disimpan lokal dan menunggu sinkronisasi. Setelah koneksi kembali, perubahan dikirim ulang dan data tampil pada dashboard Supabase."
5. Realtime: "Perubahan harga/ketersediaan dari pemilik muncul di katalog penyewa tanpa pemuatan ulang manual." 
6. Tests: "Pengujian otomatis memeriksa logika sinkronisasi, kondisi offline, pengulangan operasi tanpa duplikasi, dan perlindungan konflik data. Lampirkan hasil terminal yang sebenarnya."

## Progress note template (fill according to actual contributions)
- Dara: [contoh: integrasi Supabase Auth, migration/RLS, pengujian lintas akun].
- Amel: [contoh: CRUD pemilik, foto, status penyimpanan, uji offline/online].
- Arel: [contoh: katalog penyewa, pencarian/filter/lokasi, uji lintas perangkat dan realtime].
- Kendala: [actual issue and fix].
- Bukti: [repository main URL after validated commit and screenshots].
- This is a suggested division only; confirm what each member actually did.

## Notes/limitations
- The patch preserves existing SQLite data, but opening the new app upgrades its schema from v2 to v3. Do not launch an older binary against the upgraded database. Back up important browser/device data before migration. Source backup does not back up the DB.
- Initial login/profile validation still requires internet; authenticated session already open can save offline. Pending data is device-specific until acknowledged. Tenant catalogue needs internet; fallback polling is not offline browsing.
- Conflicting changes are kept locally and marked. Owner can explicitly use the server version, which discards conflicting local edits only after fetching server data; do not resolve if the local changes must be retained. Advanced merge/export is not provided.
- Photos use immutable operation paths; old/unreferenced photo objects remain in the private bucket until a controlled cleanup is implemented. Don't remove referenced files manually.
- This patch is designed for the project-scale catalogue; Supabase API row limits apply. Pagination/large-catalogue optimization is not provided.
- Flutter SDK, actual device, and actual Supabase project must be used to validate the patch. The provided automated tests use a fake gateway and real local SQLite, not a live cloud project. No APK, Play Store deployment, or booking system is included.
- Supabase official documentation: https://supabase.com/docs/reference/dart/stream ; https://supabase.com/docs/reference/dart/storage-from-upload ; https://supabase.com/docs/guides/storage/security/access-control.
