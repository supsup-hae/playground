# Architecture & Trust Boundary Summary (`recipe-slot-manager`)

## 1. Product, Principals, Authority, and Protected Resources

`recipe-slot-manager` is a Flutter desktop (macOS) and mobile (Android) application for managing Fujifilm X-T5 film simulation recipes (`Recipe`), 7-slot camera configurations (`Loadout`), USB PTP slot reading/writing and in-camera RAW (`RAF`) conversion, local photo EXIF indexing, and cloud synchronization via Supabase.

- **Principals**:
  - **Local Device Owner**: Authenticated or local user operating the app UI, picking local folders/files, and connecting a physical camera.
  - **Untrusted External File/Media Producers**: Authors of third-party JPEG photos (EXIF/MakerNote), RAF files, or recipe card images imported via file picker or indexed from shared folders.
  - **Physical USB Device / PTP Responder**: USB device (`vendorId == 0x04CB`) exchanging raw PTP containers over `ImageCaptureCore` (macOS) or `UsbDeviceConnection.bulkTransfer` (Android).
  - **Remote Cloud Peers / Authenticated Tenants**: Other users registered on the same Supabase project (`public.recipes`, `public.loadouts`, `public.photos`, `public.place_logs`).
- **Protected Resources**:
  - Per-user cloud records in Supabase PostgreSQL (`recipes`, `loadouts`, `photos`, `place_logs`).
  - Local application support JSON stores (`recipes.json`, `loadouts.json`, `photos.json`, `places.json`, `place_logs.json`, `backups/slots-*.json`).
  - Host filesystem outside user-authorized photo source directories and macOS App Sandbox security-scoped bookmarks.
  - Connected camera slot memory (`C1`–`C7`, `0xD18C`–`0xD1A5`) and process memory/availability.

## 2. Tech Stack, Deployment Paths, and Offline Build/Test Limits

- **Stack**: Flutter / Dart (`^3.13.5`), macOS Swift (`ImageCaptureCore`, `Vision`, `CoreLocation`, Security-Scoped Bookmarks), Android Kotlin (`UsbManager`, `MediaStore`, `LocationManager`, `Geocoder`, ML Kit Korean Text Recognition), Supabase (`supabase_flutter ^2.18.3`).
- **Offline Build & Test Commands**:
  - `/opt/homebrew/bin/flutter analyze`
  - `/opt/homebrew/bin/flutter test`

## 3. Entry Surfaces, Transformations, and Sinks

1. **JPEG EXIF & Fujifilm MakerNote Parser**:
   - Entrypoint: `lib/import/jpeg_exif.dart#readExif`, `lib/import/jpeg_exif.dart#readMakerNote`, `lib/photo/photo_info.dart#readPhotoInfo`.
   - Transformation: Big/little-endian TIFF header parsing (`readIfd`), IFD value extraction (`ifdValues`, `ifdRationals`), MakerNote tag decoding (`lib/import/fuji_makernote.dart#readFujiTags`).
   - Sink: In-memory `Uint8List.sublistView` and `List<int>` allocations, `PhotoIndexStore` persistence.
2. **USB PTP Transport & Container Parser**:
   - Entrypoint: `macos/Runner/PtpChannel.swift#send`, `android/app/src/main/kotlin/dev/supsuphae/recipe_slot_manager/PtpChannel.kt#read`, `lib/camera/android_ptp_transport.dart#_readReply`.
   - Transformation: `lib/ptp/ptp_container.dart#ptpContainerHeader`, `lib/ptp/ptp_string.dart#decodePtpString`, `lib/camera/d185_profile.dart#patchD185`.
   - Sink: `BytesBuilder` accumulation in `_readReply`, camera property writes (`0x1016`).
3. **Local Folder Indexing & Security-Scoped Bookmarks**:
   - Entrypoint: `lib/photo/folder_reader.dart#list`, `lib/photo/folder_reader.dart#readHead`, `macos/Runner/BookmarkChannel.swift#resolve`.
   - Sink: `File(p.join(base, file.id)).open()`, `url.startAccessingSecurityScopedResource()`.
4. **Supabase Cloud Sync & Schema**:
   - Entrypoint: `lib/sync/remote_library.dart#fetchAll`, `lib/sync/remote_photos.dart#fetchPhotos`, `supabase/setup.sql`, `supabase/photo-log.sql`.
   - Sink: `LibraryStore.mergeRemote`, `PhotoIndexStore.replaceOtherDevice`, `PlaceLogStore.addAll`, PostgreSQL `upsert`.

## 4. Companion Selection Summary

- `ATTACK-CLASSES.md`: Core injection, access control, resource/file handling, business logic, and obvious-things checks.
- `DESKTOP-MOBILE-AND-LOCAL-IPC.md`: macOS/Android MethodChannel boundaries, security-scoped bookmarks, Android `MediaStore` and `PendingIntent` handling.
- `DATA-ISOLATION-AND-LIFECYCLE.md`: Multi-tenant Supabase RLS isolation and sync merge/delete lifecycle.
- `RESOURCE-EXHAUSTION-AND-AVAILABILITY.md`: Unbounded buffer/list allocations from malformed binary inputs and unbounded JSONB payloads.
