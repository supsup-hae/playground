import 'dart:convert';
import 'dart:typed_data';

/// One GATT characteristic: its service, its UUID and a name for the log.
class GattChar {
  const GattChar(this.service, this.uuid, this.name);

  final String service;
  final String uuid;
  final String name;

  @override
  String toString() => name;
}

/// The Fujifilm Bluetooth LE layout the settings backup uses (phase 7a).
///
/// Sources, all MIT: maam00/fujikit `docs/FUJIFILM-PROTOCOL.md` §3 and
/// daveroz/Fuji_Remote `ble/FujiGatt.kt`, which cite fffw, furble,
/// fuji-bridge and GeoShutter. The camera is the GATT server; every value is
/// little-endian and every write is a write with response.
abstract final class FujiGatt {
  /// Bluetooth SIG company id in Fujifilm's manufacturer data.
  static const companyId = 0x04D8;

  /// Secure pairing (firmware with OS bonding: X-T5 4.30 and later).
  static const connectedDevice = '123d8f06-62a1-4935-9322-833c531ee225';

  /// Token pairing of older ("basic") firmware. Not supported here.
  static const legacyPairing = '91f1de68-dff6-466e-8b65-ff13b0f16fb8';

  static const cameraSetting = '4e941240-d01d-46b9-a5ea-67636806830b';
  static const cameraState = '4c0020fe-f3b6-40de-acc9-77d129067b14';
  static const cameraControl = '6514eb81-4e8f-458d-aa2a-e691336cdfac';
  static const file = 'af854c2e-b214-458e-97e2-912c4ecf2cb8';

  /// 4 bytes, read and written back with byte 3 = 0x20 ([ackStatus]).
  static const identification = GattChar(
    connectedDevice,
    'f557d96b-8284-4667-8793-b971c1deca2a',
    'Status',
  );

  /// This phone's name as the camera shows it: UTF-8 and one NUL.
  static const clientName = GattChar(
    connectedDevice,
    '85b9163e-62d1-49ff-a6f5-054b4630d4a1',
    'Client name',
  );

  static const cameraName = GattChar(
    cameraSetting,
    'bf6dc9cf-3606-4ec9-a4c8-d77576e93ea4',
    'Camera name',
  );
  static const loggingSetting = GattChar(
    cameraSetting,
    '75823784-fbb7-4b71-abae-cd9a34072e3c',
    'Logging setting',
  );
  static const apState = GattChar(
    cameraState,
    'a68e3f66-0fcc-4395-8d4c-aa980b5877fa',
    'AP state',
  );
  static const transferState = GattChar(
    cameraState,
    'bd17ba04-b76b-4892-a545-b73ba1f74dae',
    'Transfer state',
  );
  static const dateSyncState = GattChar(
    cameraState,
    'f9150137-5d40-4801-a8dc-f7fc5b01da50',
    'Date sync state',
  );
  static const locationSyncState = GattChar(
    cameraState,
    'ad06c7b7-f41a-46f4-a29a-712055319122',
    'Location sync state',
  );

  /// u16 indication: 1 = backup ready, 0 = busy.
  static const backupState = GattChar(
    cameraState,
    '11438c83-cfb0-4511-841b-759e0d2321c8',
    'Backup state',
  );

  /// u16: 1 = camera settings.
  static const backupRequest = GattChar(
    cameraControl,
    'f14e7a88-6f57-4872-a69b-b47ef3295c9b',
    'Backup request',
  );

  static const fileIndex = GattChar(
    file,
    '051dd980-df9d-4472-a2e1-35811dd24ee1',
    'File index',
  );

  /// 44 bytes: name (40, NUL padded) and u32 size.
  static const fileInformation = GattChar(
    file,
    'c922ac69-9480-4348-8f4b-9ee29bc30d1d',
    'File information',
  );
  static const partialSize = GattChar(
    file,
    '7f3400fe-17e7-4b80-8a0e-81b0343c1b49',
    'Partial size',
  );

  /// One chunk: u16 sequence, u32 length, data.
  static const partialData = GattChar(
    file,
    'ac0c799a-fa6c-4df5-bbc5-bb95cce7e6ea',
    'Partial data',
  );

  /// u16: 0 fail, 1 success, 2 cancel, 3 finish.
  static const transferResult = GattChar(
    file,
    '68052e8a-fb91-404f-8847-0eb4be24308c',
    'Transfer result',
  );

  /// Notify, 4 bytes: u16 state and u16 sequence.
  static const transactionState = GattChar(
    file,
    '2e27ed9f-5506-41cd-ba48-dac06669ad95',
    'Transaction state',
  );

  /// Subscribed while registering, indications first. Without the location
  /// sync state an X100VI left requests unanswered (Fuji_Remote field log).
  static const registration = [
    apState,
    transferState,
    dateSyncState,
    locationSyncState,
    cameraName,
    loggingSetting,
  ];

  /// What this app calls itself to the camera. It never presents itself as
  /// FUJIFILM's app (fujikit §3.3).
  static const appName = 'Recipe Slot Manager';

  /// [appName] as the camera stores it: at most 29 bytes and one NUL.
  static Uint8List clientNameValue([String name = appName]) {
    var utf8Name = utf8.encode(name);
    if (utf8Name.length > 29) utf8Name = utf8Name.sublist(0, 29);
    return Uint8List.fromList([...utf8Name, 0]);
  }

  /// The status read from [identification] with byte 3 set to 0x20, the
  /// marker FUJIFILM XApp writes back (`07 96 00 00` → `07 96 00 20`).
  static Uint8List ackStatus(Uint8List status) {
    if (status.length != 4) {
      throw FormatException('식별 번호는 4바이트여야 합니다 (${status.length})');
    }
    return Uint8List.fromList(status)..[3] = 0x20;
  }
}

/// Which Bluetooth pairing a camera's advertisement announces.
enum FujiPairing {
  /// OS bonding with a 6-digit comparison (X-T5 4.30 and later).
  secure,

  /// A 4-byte token (older firmware). Not supported.
  legacy,
  unknown,
}

/// A Fujifilm camera heard advertising.
class FujiAdvert {
  const FujiAdvert({
    required this.address,
    required this.name,
    required this.pairing,
    required this.tag,
    required this.bonded,
  });

  /// Reads the platform's scan row. [data] is the manufacturer data after
  /// the company id: a type byte, then 5 ASCII characters (0x01, secure) or
  /// a 4-byte token (0x02, legacy).
  factory FujiAdvert.fromScan(Map<Object?, Object?> row) {
    final data = row['data'] as Uint8List? ?? Uint8List(0);
    final type = data.isEmpty ? -1 : data[0];
    final rest = data.length > 1 ? data.sublist(1) : Uint8List(0);
    return FujiAdvert(
      address: row['address']! as String,
      name: row['name'] as String?,
      pairing: switch (type) {
        0x01 => FujiPairing.secure,
        0x02 => FujiPairing.legacy,
        _ => FujiPairing.unknown,
      },
      // A legacy token is a secret: keep only printable tags.
      tag: type == 0x02
          ? ''
          : String.fromCharCodes(rest.where((b) => b >= 0x20 && b <= 0x7E)),
      bonded: row['bonded'] == true,
    );
  }

  final String address;
  final String? name;
  final FujiPairing pairing;

  /// The short serial a secure camera advertises.
  final String tag;
  final bool bonded;

  String get label => name ?? (tag.isEmpty ? address : tag);
}
