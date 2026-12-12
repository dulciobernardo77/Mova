import 'dart:math';

final Random _random = Random.secure();

/// UUIDv4 used as the `clientId` of write requests.
///
/// The server treats a repeated id as the same write, so an offline queue can retry after a
/// timeout without risking a duplicate meal or water entry. The value only has to be unique.
String newClientId() {
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    var byte = _random.nextInt(256);
    if (i == 6) {
      byte = (byte & 0x0f) | 0x40; // version 4
    }
    if (i == 8) {
      byte = (byte & 0x3f) | 0x80; // RFC 4122 variant
    }
    buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    if (i == 3 || i == 5 || i == 7 || i == 9) {
      buffer.write('-');
    }
  }
  return buffer.toString();
}

/// `yyyy-MM-dd` in local time, the format the diary endpoints expect for `date`.
String isoDate(DateTime day) {
  final month = day.month.toString().padLeft(2, '0');
  final dayOfMonth = day.day.toString().padLeft(2, '0');
  return '${day.year.toString().padLeft(4, '0')}-$month-$dayOfMonth';
}
