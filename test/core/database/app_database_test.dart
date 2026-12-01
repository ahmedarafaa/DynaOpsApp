/// Tests that `AppDatabase` creates every migration's tables at the current
/// schema version (`user_version`).
///
/// Status: active — part of `flutter test`.
library;

import 'dart:io';

import 'package:dynaopsapp/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/test_database.dart';

void main() {
  test('creates every store at the current schema version', () async {
    final database = await openTestDatabase();
    final version = (await database.db.rawQuery('PRAGMA user_version')).first.values.first;
    final tables = (await database.db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'"))
        .map((r) => r['name'])
        .toSet();
    expect(version, AppDatabase.schemaVersion);
    expect(tables, containsAll(['location_points', 'sync_meta', 'request_log']));
    await database.close();
  });

  // The tracking service closes its database when it stops (sign-out, user
  // swap); the app's own connection to the same file must survive that.
  test('closing one connection leaves another one to the same file usable', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('dynaops_db_test');
    final path = p.join(dir.path, AppDatabase.fileName);
    final app = await AppDatabase.open(path: path, factory: databaseFactoryFfiNoIsolate);
    final service = await AppDatabase.open(path: path, factory: databaseFactoryFfiNoIsolate);

    await service.db.insert('sync_meta', {'key': 'k', 'value': 'v'});
    await service.close();

    expect(await app.db.query('sync_meta'), [
      {'key': 'k', 'value': 'v'},
    ]);
    await app.close();
    await dir.delete(recursive: true);
  });
}
