# Needs Validation — `recipe-slot-manager` (`run-1`)

## `supabase-jsonb-row-quota-and-body-size`

- **Claimed Root Cause**: `public.recipes`, `public.loadouts`, `public.photos`, and `public.place_logs` define `body jsonb not null` without an explicit SQL byte-length constraint.
- **Source Trace**:
  - `lib/sync/remote_library.dart:53` (`SupabaseRemoteLibrary.upsert`)
  - `lib/sync/remote_photos.dart:92` (`SupabaseRemotePhotos.upsertPhotos`)
  - `supabase/setup.sql:6` (`public.recipes.body`), `supabase/setup.sql:15` (`public.loadouts.body`)
  - `supabase/photo-log.sql:7` (`public.photos.body`), `supabase/photo-log.sql:15` (`public.place_logs.body`)
- **Exact Blocker**: Supabase gateway request payload limits and Auth signup rate-limiting policies are deployment configurations outside repository source visibility.
- **Resolution Plan**:
  - **Local SQL Hardening**: Add `check (octet_length(body::text) <= 65536)` to `body` columns in `supabase/setup.sql` and `supabase/photo-log.sql`.
  - **Owner-Observed Check**: Verify PostgREST max payload size and Auth email confirmation / rate limits in the Supabase project dashboard.
