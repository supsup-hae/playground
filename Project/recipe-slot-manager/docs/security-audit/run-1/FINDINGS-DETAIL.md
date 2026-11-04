# Findings Detail — `recipe-slot-manager` (`run-1`)

## 1. `exif-makernote-unbounded-slice` (Severity: Low)

- **Ordered Trace**:
  1. `entrypoint` — `lib/import/jpeg_exif.dart:111` (`readExif`)
  2. `propagation` — `lib/import/jpeg_exif.dart:27` (`readIfd`)
  3. `sink` — `lib/import/jpeg_exif.dart:152` (`readMakerNote`), `lib/photo/photo_info.dart:129` (`_fujiTags`), `lib/import/jpeg_exif.dart:52` (`ifdValues`)
- **Principal & Resource**: External JPEG file creator → local app memory and EXIF parser stability.
- **Reproduction & Observed Output**: Passing a JPEG header with an IFD entry whose 32-bit `valueCount` exceeds `65536` causes `ifdValues` / `ifdRationals` to allocate a large list immediately; `readMakerNote` slices `makerNote.offset + makerNote.count` directly instead of using `ifdBytes(tiff, makerNote)`.
- **Remediation**: Enforce `maxIfdValueCount = 65536` and non-negative offsets in `readIfd`, and use `ifdBytes(tiff, makerNote)` in `readMakerNote` and `_fujiTags`.

## 2. `ptp-android-unbounded-container-length` (Severity: Low)

- **Ordered Trace**:
  1. `entrypoint` — `lib/camera/android_ptp_transport.dart:100` (`AndroidPtpTransport._readReply`)
  2. `propagation` — `lib/ptp/ptp_container.dart:53` (`ptpContainerHeader`)
  3. `sink` — `lib/camera/android_ptp_transport.dart:112` (`needed = header.length`)
- **Principal & Resource**: USB PTP device responder → Android app heap memory (`unread` `BytesBuilder`).
- **Reproduction & Observed Output**: A 12-byte PTP container header with `length = 0x7FFFFFFF` passes `header.length < ptpHeaderLength` and sets `needed = 0x7FFFFFFF`, causing subsequent USB bulk-in reads to accumulate in `unread` without bound.
- **Remediation**: Reject `header.length > maxPtpContainerLength` (`128 * 1024 * 1024`) with a `FormatException` immediately upon reading the header.

## 3. `macos-bookmark-security-scope-leak` (Severity: Low)

- **Ordered Trace**:
  1. `entrypoint` — `lib/photo/folder_reader.dart:117` (`FolderReader._open`)
  2. `sink` — `macos/Runner/BookmarkChannel.swift:51` (`BookmarkChannel.resolve`)
- **Principal & Resource**: Repeated bookmark resolution on macOS → macOS sandbox security-scoped resource reference count.
- **Remediation**: Call `opened[url.path]?.stopAccessingSecurityScopedResource()` before assigning `opened[url.path] = url`.
