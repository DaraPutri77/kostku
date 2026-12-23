import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/property_draft_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('version 1 draft and photo survive version 2 migration', () async {
    final dir = await Directory.systemTemp.createTemp('kostku_migration_');
    addTearDown(() async {
      await dir.delete(recursive: true);
    });
    final path = '${dir.path}/drafts.db';
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE drafts (id INTEGER PRIMARY KEY AUTOINCREMENT, owner_id TEXT NOT NULL, name TEXT NOT NULL, area TEXT NOT NULL, address TEXT NOT NULL, type TEXT NOT NULL, monthly_price INTEGER NOT NULL, total_rooms INTEGER NOT NULL, available_rooms INTEGER NOT NULL, facilities TEXT NOT NULL, rules TEXT NOT NULL, updated_at INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE draft_photos (draft_id INTEGER NOT NULL REFERENCES drafts(id) ON DELETE CASCADE, photo_order INTEGER NOT NULL, bytes BLOB NOT NULL, PRIMARY KEY(draft_id, photo_order))',
          );
        },
      ),
    );
    final id = await old.insert('drafts', {
      'owner_id': 'owner-a',
      'name': 'Kost lama',
      'area': 'Jombang',
      'address': 'Alamat uji',
      'type': 'Putri',
      'monthly_price': 1000000,
      'total_rooms': 5,
      'available_rooms': 2,
      'facilities': '[]',
      'rules': 'Tenang',
      'updated_at': 1,
    });
    await old.insert('draft_photos', {
      'draft_id': id,
      'photo_order': 0,
      'bytes': Uint8List.fromList([1, 2, 3]),
    });
    await old.close();
    final repo = SqlitePropertyDraftRepository(
      ownerId: 'owner-a',
      factory: databaseFactoryFfi,
      databaseName: path,
    );
    try {
      final preserved = (await repo.list()).single;
      expect(preserved.name, 'Kost lama');
      expect(preserved.photos.single, [1, 2, 3]);
      expect(preserved.availableRooms, 2);
      expect(preserved.listedLocally, isFalse);
      expect(preserved.isSynced, isFalse);
      expect(preserved.latitude, isNull);
    } finally {
      await repo.close();
    }
  });
}
