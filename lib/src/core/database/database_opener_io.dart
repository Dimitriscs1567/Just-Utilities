import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';

/// Opens the database file [name] in the app support directory.
Future<Database> openDatabaseNamed(
  String name, {
  required int version,
  required OnVersionChangedFunction onVersionChanged,
}) async {
  final directory = await getApplicationSupportDirectory();
  await directory.create(recursive: true);
  return databaseFactoryIo.openDatabase(
    p.join(directory.path, name),
    version: version,
    onVersionChanged: onVersionChanged,
  );
}
