import 'backup_file.dart';
import 'local_date.dart';
import 'year_month.dart';

/// Strict reading of a backup's stores: anything that isn't what the
/// database keeps makes the whole file "damaged", so nothing is imported
/// from it.
Never damaged() => throw const BackupException.damaged();

/// The key of a record of an int-keyed store.
int intKeyOf(BackupRecord record) => switch (record.key) {
  final int key => key,
  _ => damaged(),
};

Map<String, Object?> readMap(Object? json) =>
    json is Map<String, Object?> ? json : damaged();

/// The list under [key]; a missing list is empty.
List<Object?> readList(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      null => const [],
      final List<Object?> list => list,
      _ => damaged(),
    };

/// A string that isn't empty.
String readString(Map<String, Object?> json, String key) => switch (json[key]) {
  final String text when text.isNotEmpty => text,
  _ => damaged(),
};

/// A string that may be empty.
String readText(Map<String, Object?> json, String key) => switch (json[key]) {
  final String text => text,
  _ => damaged(),
};

String? readOptionalString(Map<String, Object?> json, String key) =>
    json[key] == null ? null : readString(json, key);

bool readBool(Map<String, Object?> json, String key) => switch (json[key]) {
  final bool value => value,
  _ => damaged(),
};

/// A number above 0.
double readPositive(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      final num value when value.isFinite && value > 0 => value.toDouble(),
      _ => damaged(),
    };

/// A number of 0 or more.
double readNonNegative(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      final num value when value.isFinite && value >= 0 => value.toDouble(),
      _ => damaged(),
    };

/// A number of 0 or more with one decimal at most: 1250.5, not 1250.55.
double readOneDecimal(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      final num value
          when value.isFinite &&
              value >= 0 &&
              (value * 10).roundToDouble() / 10 == value =>
        value.toDouble(),
      _ => damaged(),
    };

/// A `yyyy-MM-dd` date.
LocalDate readDate(Map<String, Object?> json, String key) {
  try {
    return LocalDate.parse(readString(json, key));
  } on FormatException {
    damaged();
  }
}

/// A `yyyy-MM` month.
YearMonth readMonth(Map<String, Object?> json, String key) {
  try {
    return YearMonth.parse(readString(json, key));
  } on FormatException {
    damaged();
  }
}

/// The value of [values] named [name].
T readNamed<T extends Enum>(List<T> values, Object? name) =>
    values.asNameMap()[name] ?? damaged();
