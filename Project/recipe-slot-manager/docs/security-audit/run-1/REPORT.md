# Security Audit Report — `recipe-slot-manager` (`run-1`)

- **Run Profile**: `standard`
- **Target**: `/Users/root1/Projects/playground/Project/recipe-slot-manager`
- **Source Ref**: `d1c3081`
- **Execution Policy**: `sandboxed-source-and-local-only` (No live or shared endpoints probed)
- **Prior Runs**: None (first deterministic coverage ledger for this repository)

## 1. Security Posture Summary

`recipe-slot-manager` demonstrates strong baseline security engineering: Supabase credentials use compile-time environment injection (`--dart-define-from-file`) with only the publishable key, `.gitignore` excludes `supabase.json` and personal `samples/`, PostgreSQL tables revoke default `anon`/`authenticated` privileges and enforce `(select auth.uid()) = user_id` Row-Level Security without granting `DELETE`, Android `MediaStore` queries escape `LIKE` wildcards (`\`, `%`, `_`) with parameter binding, and OCR channels downsample images to `4096px` before recognition.

Three **Low** severity `confirmed` findings were identified in binary/resource boundary handling (JPEG EXIF IFD count & MakerNote slice bounds, Android USB PTP container length upper bound, and macOS security-scoped bookmark re-resolution cleanup), along with one `needs_validation` lead regarding Supabase JSONB column size constraints and three defense-in-depth `hardening` improvements.

## 2. Confirmed Findings (`confirmed`)

| Severity | Fingerprint | Title | Affected Boundary | Observed Result |
|---|---|---|---|---|
| **Low** | `exif-makernote-unbounded-slice` | Unbounded IFD value counts and unscaled MakerNote byte slicing in JPEG EXIF parser | `lib/import/jpeg_exif.dart#readIfd` & `readMakerNote` | Crafted EXIF IFD entries can trigger large list allocations in `ifdValues`/`ifdRationals` or inconsistent slice lengths in `readMakerNote`. |
| **Low** | `ptp-android-unbounded-container-length` | Missing upper bound on PTP container length in `AndroidPtpTransport._readReply` | `lib/camera/android_ptp_transport.dart#_readReply` | A malformed u32 length header (`> 128 MiB`) causes `_readReply` to accumulate USB packets in memory instead of rejecting the header immediately. |
| **Low** | `macos-bookmark-security-scope-leak` | Repeated macOS security-scoped bookmark resolution leaks kernel access reference | `macos/Runner/BookmarkChannel.swift#resolve` | Overwriting `opened[url.path]` without stopping the prior security-scoped URL leaks the macOS kernel access count for that folder. |

## 3. Leads Needing Validation (`needs_validation` — No Severity Assigned)

| Fingerprint | Title | Repository Trace | Exact Blocker | Safe Validation Plan |
|---|---|---|---|---|
| `supabase-jsonb-row-quota-and-body-size` | Unbounded JSONB `body` size in Supabase table definitions | `lib/sync/remote_library.dart:53` → `supabase/setup.sql:6`, `supabase/photo-log.sql:7` | Upstream Supabase API gateway body limits and Auth rate-limit settings are outside repository source visibility. | Add `check (octet_length(body::text) <= 65536)` to `setup.sql` and `photo-log.sql`, and verify request size limits in the Supabase dashboard. |

## 4. Defense-in-Depth Hardening Notes & Positive Patterns

- **Path Confinement on Local Photo Index (`lib/photo/folder_reader.dart`)**: Validate `p.isRelative(file.id) && p.isWithin(base, path)` in `FolderReader.readHead` so a manually corrupted `photos.json` cannot reference files outside the bookmarked source directory, and omit full filesystem paths (`e.path`) from user-facing `PhotoSourceException` messages.
- **File Picker Size Guard (`lib/import/file_pick.dart`)**: Check `await file.length() <= maxPickedFileBytes` before calling `file.readAsBytes()` in `pickImage()` and `pickRaf()` to prevent accidental OOM when a user selects an oversized file.
- **Bounded In-Memory Log History (`lib/camera/camera_log.dart`)**: Cap `CameraLog._entries` (e.g., 500 entries) so long-running sessions do not accumulate log strings indefinitely.

## 5. Coverage Summary

- **Total Ledger Units**: 5
- **Covered**: 1 (`android` MediaStore & USB BroadcastReceiver boundary)
- **Candidate (Resolved to Confirmed / Needs Validation)**: 4
- **Blocked / Deferred**: 0
