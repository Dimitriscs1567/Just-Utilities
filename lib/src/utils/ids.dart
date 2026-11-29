import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// A new random id (a version 4 UUID). Unlike a database key, it stays the
/// same on every device the item reaches through a backup.
String newUuid() => _uuid.v4();
