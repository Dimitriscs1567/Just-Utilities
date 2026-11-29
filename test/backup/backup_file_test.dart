import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/backup_file.dart';
import 'package:just_utilities/src/services/backup/backup_codec.dart';

List<int> jsonBytes(Object? json) => utf8.encode(jsonEncode(json));

Matcher throwsBackup(Object message) => throwsA(
  isA<BackupException>().having((e) => e.message, 'message', message),
);

const damaged = "It isn't a Just Utilities backup, or it's damaged.";

void main() {
  test('a backup says what it is and its version, 1, and reads back', () {
    final exportedAt = DateTime.utc(2026, 11, 28, 10, 42);
    final file = BackupFile(
      exportedAt: exportedAt,
      parts: {
        'stocks': {
          'stocks': [
            {'symbol': 'VUAA.DE'},
          ],
        },
      },
    );

    final json =
        jsonDecode(utf8.decode(encodeBackup(file))) as Map<String, Object?>;
    expect(json['app'], 'just_utilities');
    expect(json['version'], 1);
    expect(json['exportedAt'], '2026-11-28T10:42:00.000Z');

    final read = decodeBackup(encodeBackup(file));
    expect(read.exportedAt, exportedAt);
    expect(read.parts, file.parts);
  });

  test('a file that is not a backup is refused', () {
    expect(() => decodeBackup(utf8.encode('hello')), throwsBackup(damaged));
    expect(() => decodeBackup([0xff, 0xfe, 0x00]), throwsBackup(damaged));
    expect(() => decodeBackup(jsonBytes([1, 2])), throwsBackup(damaged));
    expect(
      () => decodeBackup(jsonBytes({'app': 'other', 'version': 1})),
      throwsBackup(damaged),
    );
    for (final version in [null, '1', 0, 1.5]) {
      expect(
        () => decodeBackup(
          jsonBytes({'app': 'just_utilities', 'version': version}),
        ),
        throwsBackup(damaged),
      );
    }
  });

  test('a backup from a newer version asks for an update', () {
    expect(
      () => decodeBackup(
        jsonBytes({
          'app': 'just_utilities',
          'version': 2,
          'stocks': <String, Object?>{},
        }),
      ),
      throwsBackup(
        "It's from a newer version of Just Utilities (backup version 2). "
        'Update the app, then import it again.',
      ),
    );
  });

  test('a backup without its export time still reads', () {
    final read = decodeBackup(
      jsonBytes({
        'app': 'just_utilities',
        'version': 1,
        'stocks': <String, Object?>{},
      }),
    );
    expect(read.exportedAt, isNull);
    expect(read.parts, {'stocks': <String, Object?>{}});
  });
}
