// A tiny "stored" (no compression) zip writer, enough to bundle page pictures
// that are already compressed. Dart port of web/src/pdf/zip.ts.

import 'dart:convert';
import 'dart:typed_data';

final List<int> _table = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int crc32(List<int> bytes) {
  var c = 0xffffffff;
  for (final b in bytes) {
    c = _table[(c ^ b) & 0xff] ^ (c >> 8);
  }
  return c ^ 0xffffffff;
}

Uint8List zipStore(List<({String name, Uint8List bytes})> entries) {
  final body = BytesBuilder();
  final central = BytesBuilder();
  // 1 Jan 2020 in DOS format; the files carry no meaningful date.
  const dosDate = ((2020 - 1980) << 9) | (1 << 5) | 1;
  var offset = 0;
  for (final e in entries) {
    final name = utf8.encode(e.name);
    final crc = crc32(e.bytes);
    final local = ByteData(30)
      ..setUint32(0, 0x04034b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 0x0800, Endian.little) // UTF-8 names
      ..setUint16(12, dosDate, Endian.little)
      ..setUint32(14, crc, Endian.little)
      ..setUint32(18, e.bytes.length, Endian.little)
      ..setUint32(22, e.bytes.length, Endian.little)
      ..setUint16(26, name.length, Endian.little);
    body
      ..add(local.buffer.asUint8List())
      ..add(name)
      ..add(e.bytes);
    final cen = ByteData(46)
      ..setUint32(0, 0x02014b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 20, Endian.little)
      ..setUint16(8, 0x0800, Endian.little)
      ..setUint16(14, dosDate, Endian.little)
      ..setUint32(16, crc, Endian.little)
      ..setUint32(20, e.bytes.length, Endian.little)
      ..setUint32(24, e.bytes.length, Endian.little)
      ..setUint16(28, name.length, Endian.little)
      ..setUint32(42, offset, Endian.little);
    central
      ..add(cen.buffer.asUint8List())
      ..add(name);
    offset += 30 + name.length + e.bytes.length;
  }
  final directory = central.takeBytes();
  final end = ByteData(22)
    ..setUint32(0, 0x06054b50, Endian.little)
    ..setUint16(8, entries.length, Endian.little)
    ..setUint16(10, entries.length, Endian.little)
    ..setUint32(12, directory.length, Endian.little)
    ..setUint32(16, offset, Endian.little);
  return (body
        ..add(directory)
        ..add(end.buffer.asUint8List()))
      .takeBytes();
}
