import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/backup_file.dart';
import 'package:just_utilities/src/services/backup/backup_codec.dart';
import 'package:just_utilities/src/services/migrations/migrations.dart';

List<int> jsonBytes(Object? json) => utf8.encode(jsonEncode(json));

Matcher throwsBackup(Object message) => throwsA(
  isA<BackupException>().having((e) => e.message, 'message', message),
);

const damaged = "It isn't a Just Utilities backup, or it's damaged.";

void main() {
  test("a backup says what it is and its version, the database's, and holds "
      'its stores record for record', () async {
    final exportedAt = DateTime.utc(2026, 11, 28, 10, 42);
    final file = BackupFile(
      exportedAt: exportedAt,
      stores: {
        'stocks': [
          const BackupRecord(1, {
            'symbol': 'VUAA.DE',
            'name': 'Vanguard',
            'exchange': 'XETRA',
            'currency': 'EUR',
          }),
        ],
        'charts': [
          const BackupRecord('overview', {'charts': <Object?>[]}),
        ],
      },
    );

    final json =
        jsonDecode(utf8.decode(encodeBackup(file))) as Map<String, Object?>;
    expect(json['app'], 'just_utilities');
    expect(json['version'], schemaVersion);
    expect(json['exportedAt'], '2026-11-28T10:42:00.000Z');
    expect(json['stores'], {
      'stocks': [
        {
          'key': 1,
          'value': {
            'symbol': 'VUAA.DE',
            'name': 'Vanguard',
            'exchange': 'XETRA',
            'currency': 'EUR',
          },
        },
      ],
      'charts': [
        {
          'key': 'overview',
          'value': {'charts': <Object?>[]},
        },
      ],
    });

    final read = await decodeBackup(encodeBackup(file));
    expect(read.exportedAt, exportedAt);
    expect({
      for (final MapEntry(key: name, value: records) in read.stores.entries)
        name: [for (final r in records) r.toJson()],
    }, json['stores']);
  });

  test('a file that is not a backup is refused', () async {
    await expectLater(
      decodeBackup(utf8.encode('hello')),
      throwsBackup(damaged),
    );
    await expectLater(decodeBackup([0xff, 0xfe, 0x00]), throwsBackup(damaged));
    await expectLater(decodeBackup(jsonBytes([1, 2])), throwsBackup(damaged));
    await expectLater(
      decodeBackup(jsonBytes({'app': 'other', 'version': schemaVersion})),
      throwsBackup(damaged),
    );
    for (final version in [null, '3', 0, 3.5]) {
      await expectLater(
        decodeBackup(jsonBytes({'app': 'just_utilities', 'version': version})),
        throwsBackup(damaged),
        reason: '$version',
      );
    }
  });

  test('stores that are not stores of records are damaged', () async {
    for (final stores in <Object?>[
      'stocks',
      {'stocks': 'VUAA.DE'},
      {
        'stocks': [
          {'symbol': 'VUAA.DE'},
        ],
      },
      {
        'stocks': [
          {'key': 1.5, 'value': <String, Object?>{}},
        ],
      },
      {
        'stocks': [
          {'key': 1, 'value': 'VUAA.DE'},
        ],
      },
    ]) {
      await expectLater(
        decodeBackup(
          jsonBytes({
            'app': 'just_utilities',
            'version': schemaVersion,
            'stores': stores,
          }),
        ),
        throwsBackup(damaged),
        reason: '$stores',
      );
    }
  });

  test('a backup from a newer version asks for an update', () async {
    await expectLater(
      decodeBackup(
        jsonBytes({
          'app': 'just_utilities',
          'version': schemaVersion + 1,
          'stores': <String, Object?>{},
        }),
      ),
      throwsBackup(
        "It's from a newer version of Just Utilities (backup version "
        '${schemaVersion + 1}). Update the app, then import it again.',
      ),
    );
  });

  test('a backup from before the database and backups shared their format '
      'is refused', () async {
    expect(firstBackupVersion, 3);
    for (final version in [1, 2]) {
      await expectLater(
        decodeBackup(
          jsonBytes({
            'app': 'just_utilities',
            'version': version,
            'stocks': <String, Object?>{},
          }),
        ),
        throwsBackup(
          "It's from an older version of Just Utilities (backup version "
          "$version), which this version can't import. Make a new backup "
          'with an up-to-date Just Utilities and import that.',
        ),
      );
    }
  });

  test('a backup without its export time or stores still reads', () async {
    final read = await decodeBackup(
      jsonBytes({'app': 'just_utilities', 'version': schemaVersion}),
    );
    expect(read.exportedAt, isNull);
    expect(read.stores, isEmpty);
  });
}
