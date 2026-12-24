import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

import '../../domain/failure.dart';
import '../records.dart';

/// The backup file: a plain header, then AES-256-GCM encrypted JSON.
///
/// ```text
/// "PENNYLEAF"  9 bytes   file type
/// version      1 byte    format of everything that follows
/// salt        16 bytes
/// nonce       12 bytes
/// length       4 bytes   ciphertext bytes, so a cut file is recognized
/// ciphertext + 16-byte authentication tag
/// ```
///
/// The header is authenticated together with the content.
abstract final class BackupCodec {
  static const version = 1;

  /// OWASP's recommendation for Argon2id. Files of version 1 always use it, so
  /// other values need a new version. It runs in the background already, so it
  /// needs neither isolates nor pauses of its own.
  static const _keyDerivation = DartArgon2id(
    memory: 19 * 1024,
    iterations: 2,
    parallelism: 1,
    hashLength: 32,
    maxIsolates: 0,
    blocksPerProcessingChunk: -1,
  );

  static final _magic = ascii.encode('PENNYLEAF');
  static const _headerLength = 9 + 1 + 16 + 12 + 4;
  static const _tagLength = 16;

  static Future<Uint8List> encode(
    Map<RecordType, List<StoredRecord>> records,
    String password,
  ) async {
    final source = Random.secure();
    List<int> bytes(int n) => [for (var i = 0; i < n; i++) source.nextInt(256)];
    final plain = utf8.encode(
      jsonEncode({
        for (final MapEntry(key: type, value: list) in records.entries)
          type.name: [
            for (final r in list)
              {
                'id': recordId(r.value),
                if (r.deleted) 'deleted': true,
                'data': recordToJson(r.value),
              },
          ],
      }),
    );
    final salt = bytes(16);
    final nonce = bytes(12);
    final header = BytesBuilder()
      ..add(_magic)
      ..addByte(version)
      ..add(salt)
      ..add(nonce)
      ..add(_uint32(plain.length));
    final box = await AesGcm.with256bits().encrypt(
      plain,
      secretKey: await _key(password, salt),
      nonce: nonce,
      aad: header.toBytes(),
    );
    return (header
          ..add(box.cipherText)
          ..add(box.mac.bytes))
        .toBytes();
  }

  /// Decrypts and fully validates a file before anything touches the
  /// database. Throws an [AppFailure] that says what is wrong.
  static Future<Map<RecordType, List<StoredRecord>>> decode(
    Uint8List file,
    String password,
  ) async {
    if (file.length < _headerLength || !_same(file.sublist(0, 9), _magic)) {
      throw const BackupUnreadable();
    }
    if (file[9] > version) throw const BackupTooNew();
    final data = ByteData.sublistView(file);
    final length = data.getUint32(38);
    if (file.length != _headerLength + length + _tagLength) {
      throw const BackupUnreadable();
    }
    final salt = file.sublist(10, 26);
    final List<int> plain;
    try {
      plain = await AesGcm.with256bits().decrypt(
        SecretBox(
          file.sublist(_headerLength, _headerLength + length),
          nonce: file.sublist(26, 38),
          mac: Mac(file.sublist(_headerLength + length)),
        ),
        secretKey: await _key(password, salt),
        aad: file.sublist(0, _headerLength),
      );
    } on SecretBoxAuthenticationError {
      throw const BackupPasswordWrong();
    }
    try {
      final json = jsonDecode(utf8.decode(plain)) as Json;
      return {
        for (final type in RecordType.values)
          type: [
            for (final entry
                in (json[type.name]! as List<Object?>).cast<Json>())
              (
                value: recordFromJson(
                  type,
                  entry['id']! as String,
                  entry['data']! as Json,
                ),
                deleted: entry['deleted'] == true,
              ),
          ],
      };
    } on FormatException {
      throw const BackupUnreadable();
    } on TypeError {
      throw const BackupUnreadable();
    }
  }

  static Future<SecretKey> _key(String password, List<int> salt) =>
      _keyDerivation.deriveKeyFromPassword(password: password, nonce: salt);

  static Uint8List _uint32(int value) =>
      Uint8List(4)..buffer.asByteData().setUint32(0, value);

  static bool _same(List<int> a, List<int> b) =>
      [for (var i = 0; i < b.length; i++) a[i] == b[i]].every((x) => x);
}
