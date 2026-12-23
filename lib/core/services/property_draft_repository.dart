import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite/sqflite.dart' as sqlite;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../../modules/owner/properties/property_draft.dart';

abstract interface class PropertyDraftRepository {
  Future<List<PropertyDraft>> list();
  Future<int> save(PropertyDraft draft);
  Future<void> delete(int id);
}

/// Local SQLite drafts scoped to a supplied owner identifier.
/// Local scope is not server authorization. Account records are kept on
/// this device and only explicitly listed account records enter its catalogue.
class SqlitePropertyDraftRepository implements PropertyDraftRepository {
  SqlitePropertyDraftRepository({
    required String ownerId,
    this.factory,
    this.databaseName = 'kostku_property_drafts_v1.db',
  }) : _ownerId = ownerId {
    if (ownerId.trim().isEmpty) {
      throw ArgumentError('Owner ID is required.');
    }
  }

  final String _ownerId;
  final sqlite.DatabaseFactory? factory;
  final String databaseName;
  Future<sqlite.Database>? _opening;

  Future<sqlite.Database> _database() async {
    final pending = _opening;
    if (pending != null) return pending;
    final future = _open();
    _opening = future;
    try {
      return await future;
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<sqlite.Database> _open() {
    final selectedFactory =
        factory ?? (kIsWeb ? databaseFactoryFfiWeb : sqlite.databaseFactory);
    return selectedFactory.openDatabase(
      databaseName,
      options: sqlite.OpenDatabaseOptions(
        version: 2,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute('ALTER TABLE drafts ADD COLUMN latitude REAL');
            await db.execute('ALTER TABLE drafts ADD COLUMN longitude REAL');
            await db.execute('ALTER TABLE drafts ADD COLUMN accuracy REAL');
            await db.execute(
              'ALTER TABLE drafts ADD COLUMN listed_locally INTEGER NOT NULL DEFAULT 0 CHECK(listed_locally IN (0,1))',
            );
            await db.execute(
              'ALTER TABLE drafts ADD COLUMN is_synced INTEGER NOT NULL DEFAULT 0 CHECK(is_synced IN (0,1))',
            );
          }
        },
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE drafts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              owner_id TEXT NOT NULL,
              name TEXT NOT NULL,
              area TEXT NOT NULL,
              address TEXT NOT NULL,
              type TEXT NOT NULL CHECK(type IN ('Putra','Putri','Campur')),
              monthly_price INTEGER NOT NULL CHECK(monthly_price > 0),
              total_rooms INTEGER NOT NULL CHECK(total_rooms > 0),
              available_rooms INTEGER NOT NULL CHECK(available_rooms >= 0 AND available_rooms <= total_rooms),
              facilities TEXT NOT NULL,
              rules TEXT NOT NULL,
              updated_at INTEGER NOT NULL,
              latitude REAL,
              longitude REAL,
              accuracy REAL,
              listed_locally INTEGER NOT NULL DEFAULT 0 CHECK(listed_locally IN (0,1)),
              is_synced INTEGER NOT NULL DEFAULT 0 CHECK(is_synced IN (0,1))
            )
          ''');
          await db.execute('''
            CREATE TABLE draft_photos (
              draft_id INTEGER NOT NULL REFERENCES drafts(id) ON DELETE CASCADE,
              photo_order INTEGER NOT NULL,
              bytes BLOB NOT NULL,
              PRIMARY KEY(draft_id, photo_order)
            )
          ''');
          await db.execute(
            'CREATE INDEX drafts_owner ON drafts(owner_id, updated_at)',
          );
        },
      ),
    );
  }

  @override
  Future<List<PropertyDraft>> list() =>
      _readRows(where: 'owner_id = ?', whereArgs: [_ownerId]);

  /// Read-only local catalogue across owners that explicitly opted in.
  /// Guest workspace records and unlisted account drafts are excluded.
  Future<List<PropertyDraft>> listAccountCatalog() => _readRows(
    where: 'owner_id LIKE ? AND listed_locally = ?',
    whereArgs: ['account:%', 1],
  );

  Future<List<PropertyDraft>> _readRows({
    required String where,
    required List<Object?> whereArgs,
  }) async {
    final db = await _database();
    return db.transaction((txn) async {
      final rows = await txn.query(
        'drafts',
        where: where,
        whereArgs: whereArgs,
        orderBy: 'updated_at DESC, id DESC',
      );
      final results = <PropertyDraft>[];
      for (final row in rows) {
        final photos = await txn.query(
          'draft_photos',
          where: 'draft_id = ?',
          whereArgs: [row['id']],
          orderBy: 'photo_order',
        );
        results.add(
          PropertyDraft(
            id: row['id'] as int,
            latitude: (row['latitude'] as num?)?.toDouble(),
            longitude: (row['longitude'] as num?)?.toDouble(),
            accuracy: (row['accuracy'] as num?)?.toDouble(),
            listedLocally: row['listed_locally'] == 1,
            isSynced: row['is_synced'] == 1,
            name: row['name'] as String,
            area: row['area'] as String,
            address: row['address'] as String,
            type: row['type'] as String,
            monthlyPrice: row['monthly_price'] as int,
            totalRooms: row['total_rooms'] as int,
            availableRooms: row['available_rooms'] as int,
            facilities: List<String>.from(
              jsonDecode(row['facilities'] as String) as List,
            ),
            rules: row['rules'] as String,
            photos: [
              for (final photo in photos)
                Uint8List.fromList((photo['bytes'] as List).cast<int>()),
            ],
          ),
        );
      }
      return results;
    });
  }

  @override
  Future<int> save(PropertyDraft draft) async {
    final error = draft.validationError;
    if (error != null) {
      throw ArgumentError(error);
    }
    final db = await _database();
    return db.transaction((txn) async {
      final row = <String, Object?>{
        'owner_id': _ownerId,
        'name': draft.name.trim(),
        'area': draft.area.trim(),
        'address': draft.address.trim(),
        'type': draft.type,
        'monthly_price': draft.monthlyPrice,
        'total_rooms': draft.totalRooms,
        'available_rooms': draft.availableRooms,
        'facilities': jsonEncode(draft.facilities),
        'rules': draft.rules.trim(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
        'latitude': draft.latitude,
        'longitude': draft.longitude,
        'accuracy': draft.accuracy,
        'listed_locally': draft.listedLocally ? 1 : 0,
        // Local changes stay pending. No cloud upload is simulated.
        'is_synced': 0,
      };
      final int id;
      if (draft.id == null) {
        id = await txn.insert('drafts', row);
      } else {
        id = draft.id!;
        final count = await txn.update(
          'drafts',
          row,
          where: 'id = ? AND owner_id = ?',
          whereArgs: [id, _ownerId],
        );
        if (count != 1) {
          throw StateError('Draft tidak ditemukan.');
        }
        await txn.delete(
          'draft_photos',
          where: 'draft_id = ?',
          whereArgs: [id],
        );
      }
      for (var i = 0; i < draft.photos.length; i++) {
        await txn.insert('draft_photos', {
          'draft_id': id,
          'photo_order': i,
          'bytes': draft.photos[i],
        });
      }
      // Verify the actual row and photo count inside the same transaction.
      // Any failure rolls back the write rather than reporting fake success.
      final savedRows = await txn.query(
        'drafts',
        columns: [
          'id',
          'name',
          'monthly_price',
          'total_rooms',
          'available_rooms',
        ],
        where: 'id = ? AND owner_id = ?',
        whereArgs: [id, _ownerId],
      );
      if (id <= 0 || savedRows.length != 1) {
        throw StateError(
          'Baris kost tidak ditemukan setelah penulisan SQLite.',
        );
      }
      final saved = savedRows.single;
      if (saved['name'] != draft.name.trim() ||
          saved['monthly_price'] != draft.monthlyPrice ||
          saved['total_rooms'] != draft.totalRooms ||
          saved['available_rooms'] != draft.availableRooms) {
        throw StateError('Isi kost tidak sesuai dengan data yang disimpan.');
      }
      final savedPhotos = await txn.query(
        'draft_photos',
        columns: ['photo_order'],
        where: 'draft_id = ?',
        whereArgs: [id],
      );
      if (savedPhotos.length != draft.photos.length) {
        throw StateError('Jumlah foto yang tersimpan tidak sesuai.');
      }
      return id;
    });
  }

  @override
  Future<void> delete(int id) async {
    final db = await _database();
    await db.delete(
      'drafts',
      where: 'id = ? AND owner_id = ?',
      whereArgs: [id, _ownerId],
    );
  }

  /// The app holds one repository for its module lifetime. Used by tests.
  Future<void> close() async {
    final pending = _opening;
    _opening = null;
    if (pending != null) await (await pending).close();
  }
}
