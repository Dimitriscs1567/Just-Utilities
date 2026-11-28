import 'package:sembast_web/sembast_web.dart';

/// Opens the database [name] in the browser's IndexedDB.
Future<Database> openDatabaseNamed(String name, {required int version}) =>
    databaseFactoryWeb.openDatabase(name, version: version);
