# T14 refresh correction — 30 December 2026

Baseline: main add5a9b. Source evidence: assigning a Future inside an expression-bodied setState callback returns the Future to Flutter. In debug mode Flutter rejects it. In the tenant catalogue the rejection occurs before the old code attaches completion handlers, leaving its busy flag locked. The admin account list and local workspace statistics had the same callback mistake.

## Changes

- Tenant: synchronous setState block for all refresh paths; completion handler registered first; one logical refresh in flight, queued invalidation coalesced, 45-second whole-load deadline (a late response is ignored). Realtime, manual refresh, fallback poll every 30 seconds, and refresh on app resume share this path. Existing results are labelled "Memperbarui..." during a request; when it fails, the screen reports an error instead of passing stale results off as current.
- Admin: refresh uses a synchronous callback and 20-second deadline.
- Guest workspace: refresh statistics on return from owner/tenant or tapping reload.
- Seven new widget tests simulate refresh, realtime signals, polling, burst invalidations, timeout, synchronous exception, and admin/local statistics. These simulate repository responses, not an actual Supabase server.
- No SQL, auth changes, data resets, property model/schema changes, or dependency upgrades. Existing web SQLite singleInstance fix is untouched.

## Installation
Close the old Flutter run with q. Extract the zip into Downloads; run the installer against the project directory. The installer checks the expected source, saves a backup, formats changes, analyzes, runs targeted tests then the full suite. It does not change your branch or commit.
Restart using the same Supabase project URL/key and same localhost:8082 address. Use the existing regular browser profile for owner data and a separate browser/profile for tenant login. Do not clear browser data.

## Live acceptance record (fill in after testing)
| ID | Action | Pass criterion | Actual |
| --- | --- | --- | --- |
| R01 | Open tenant catalogue, reset filters | Rebahan Kost Rp750.000 and Kost Testing Offline Rp550.000 visible; private TURU AE absent | |
| R02 | Change Rebahan Kost owner price to Rp775.000, wait for synced owner status | Supabase shows 775000 and higher revision; tenant updates without touching refresh, record elapsed time | |
| R03 | Change to Rp780.000 and immediately use manual reload after owner sync | Tenant shows new value; no uncaught setState exception; repeat reload successfully | |
| R04 | Temporarily unpublish test property, then publish again | Tenant loses it and regains it; owner keeps draft | |
| R05 | While logged in, use Network Offline on owner, save a unique draft; reconnect | Pending operation then acknowledged, one server row with correct values | |
| R06 | Create disposable property online, then delete it | deleted=true and listed=false on server; disappears from tenant catalogue | |
| R07 | Admin signs in and uses Muat ulang akun | Authorized list responds; non-admin cannot read other users' private profiles | |
| R08 | Guest mode, add/edit a local-only property, return and reload | Local counts update; no cloud row | |
| R09 | Full Flutter suite | No analyzer issues, all tests pass | |

Read-only diagnostics in Supabase SQL Editor (do not rerun prior migrations):
```sql
select name, monthly_price, available_rooms, listed, deleted, revision, updated_at
from public.kostku_properties
order by updated_at desc;
select version from public.kostku_catalog_state where id=1;
select schemaname, tablename
from pg_publication_tables
where pubname='supabase_realtime' and tablename='kostku_catalog_state';
```

If R02 does not update automatically but R03 works, record whether the price changes after the 30-second poll; inspect Supabase Realtime connection and the catalog_state version separately. If R03 fails even though the SQL row has the correct value, open Chrome DevTools > Network and inspect the response for kostku_properties after refresh (never share request headers, bearer tokens or passwords). A filter can hide newly published properties, so reset filters first.
For R07 use a real authorized admin account if one exists; public registration must not permit users to assign themselves admin. Do not promote an existing member account just for testing without authorization.
Do not submit claims of completed realtime, offline synchronization or admin E2E until the live checks pass.

## Next checkpoint
Once R01–R09 are verified: choose design system and navigation contracts; divide independent owner, tenant and core/admin work among team members. APK release and end-to-end testing follow the integrated changes.
