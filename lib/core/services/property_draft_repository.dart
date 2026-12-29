import 'dart:convert';
import 'dart:typed_data';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite/sqflite.dart' as sqlite;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../../modules/owner/properties/property_draft.dart';

// UUID v4 without a new package dependency.
String newPropertyUuid() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class PendingProperty {
  const PendingProperty({
    required this.draft,
    required this.cloudId,
    required this.operation,
    required this.revision,
    required this.deleted,
    required this.conflict,
  });
  final PropertyDraft draft;
  final String cloudId, operation;
  final int revision;
  final bool deleted, conflict;
}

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
    this.cloudEnabled = false,
  }) : _ownerId = ownerId {
    if (ownerId.trim().isEmpty ||
        (cloudEnabled && !ownerId.startsWith('account:'))) {
      throw ArgumentError('Owner ID is required.');
    }
  }

  final String _ownerId;
  final sqlite.DatabaseFactory? factory;
  final String databaseName;
  final bool cloudEnabled;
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
        version: 3,
        singleInstance: kIsWeb || !cloudEnabled,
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
          if (oldVersion < 3) {
            await db.execute('ALTER TABLE drafts ADD COLUMN cloud_id TEXT');
            await db.execute(
              'ALTER TABLE drafts ADD COLUMN cloud_revision INTEGER NOT NULL DEFAULT 0',
            );
            await db.execute(
              'ALTER TABLE drafts ADD COLUMN sync_operation TEXT',
            );
            await db.execute(
              'ALTER TABLE drafts ADD COLUMN pending_delete INTEGER NOT NULL DEFAULT 0',
            );
            await db.execute(
              'ALTER TABLE drafts ADD COLUMN sync_conflict INTEGER NOT NULL DEFAULT 0',
            );
            await db.execute(
              'CREATE UNIQUE INDEX drafts_cloud_id ON drafts(owner_id, cloud_id)',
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
              is_synced INTEGER NOT NULL DEFAULT 0 CHECK(is_synced IN (0,1)),
              cloud_id TEXT,
              cloud_revision INTEGER NOT NULL DEFAULT 0,
              sync_operation TEXT,
              pending_delete INTEGER NOT NULL DEFAULT 0,
              sync_conflict INTEGER NOT NULL DEFAULT 0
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
          await db.execute(
            'CREATE UNIQUE INDEX drafts_cloud_id ON drafts(owner_id, cloud_id)',
          );
        },
      ),
    );
  }

  @override
  Future<List<PropertyDraft>> list() => _readRows(
    where: 'owner_id = ? AND pending_delete = 0',
    whereArgs: [_ownerId],
  );

  /// Read-only local catalogue across owners that explicitly opted in.
  /// Guest workspace records and unlisted account drafts are excluded.
  Future<List<PropertyDraft>> listAccountCatalog() => _readRows(
    where: 'owner_id LIKE ? AND listed_locally = ? AND pending_delete = 0 AND cloud_id IS NULL',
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
        results.add(await _decode(txn, row));
      }
      return results;
    });
  }

  Future<PropertyDraft> _decode(
    sqlite.DatabaseExecutor txn,
    Map<String, Object?> row,
  ) async {
    final photos = await txn.query(
      'draft_photos',
      where: 'draft_id = ?',
      whereArgs: [row['id']],
      orderBy: 'photo_order',
    );
    return PropertyDraft(
      id: row['id'] as int,
      cloudRevision: row['cloud_revision'] as int,
      syncConflict: row['sync_conflict'] == 1,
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
    );
  }

  @override
  Future<int> save(PropertyDraft draft) async {
    final error = draft.validationError;
    if (error != null) {
      throw ArgumentError(error);
    }
    final db = await _database();
    return db.transaction((txn) async {
      final row = _values(draft);
      if (cloudEnabled) {
        row['sync_operation'] = newPropertyUuid();
        // A legacy local listing has not consented to internet publication.
        // A form save explicitly chooses whether to publish.
        if (draft.id == null) row['cloud_id'] = newPropertyUuid();
      }
      final int id;
      if (draft.id == null) {
        id = await txn.insert('drafts', row);
      } else {
        id = draft.id!;
        if (cloudEnabled) {
          final old = await txn.query(
            'drafts',
            where: 'id = ? AND owner_id = ? AND pending_delete = 0',
            whereArgs: [id, _ownerId],
          );
          if (old.length != 1 ||
              old.single['cloud_revision'] != draft.cloudRevision ||
              old.single['sync_conflict'] == 1) {
            throw StateError('Data berubah. Muat ulang sebelum mengedit.');
          }
          row['cloud_id'] = old.single['cloud_id'] ?? newPropertyUuid();
        }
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

  Map<String, Object?> _values(PropertyDraft draft) => <String, Object?>{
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

  @override
  Future<void> delete(int id) async {
    final db = await _database();
    if (cloudEnabled) {
      await db.transaction((txn) async {
        final rows = await txn.query(
          'drafts',
          where: 'id = ? AND owner_id = ?',
          whereArgs: [id, _ownerId],
        );
        if (rows.isEmpty) return;
        final row = rows.single;
        if (row['sync_conflict'] == 1) {
          throw StateError('Konflik sinkronisasi.');
        }
        await txn.update(
          'drafts',
          {
            'cloud_id': row['cloud_id'] ?? newPropertyUuid(),
            'sync_operation': newPropertyUuid(),
            'pending_delete': 1,
            'is_synced': 0,
            'listed_locally': 0,
          },
          where: 'id = ? AND owner_id = ?',
          whereArgs: [id, _ownerId],
        );
      });
    } else {
      await db.delete(
        'drafts',
        where: 'id = ? AND owner_id = ?',
        whereArgs: [id, _ownerId],
      );
    }
  }

  // Assign stable IDs only to this authenticated owner's legacy records.
  // Keep old photos/fields; old local publication does not imply online consent.
  Future<void> prepareCloud() async {
    if (!cloudEnabled) throw StateError('Cloud mode required');
    final db = await _database();
    await db.transaction((txn) async {
      final rows = await txn.query(
        'drafts',
        where: 'owner_id = ? AND cloud_id IS NULL',
        whereArgs: [_ownerId],
      );
      for (final row in rows) {
        await txn.update(
          'drafts',
          {
            'cloud_id': newPropertyUuid(),
            'sync_operation': newPropertyUuid(),
            'listed_locally': 0,
            'is_synced': 0,
          },
          where: 'id = ? AND owner_id = ?',
          whereArgs: [row['id'], _ownerId],
        );
      }
    });
  }

  Future<List<PendingProperty>> pending() async {
    await prepareCloud();
    final db = await _database();
    return db.transaction((txn) async {
      final rows = await txn.query(
        'drafts',
        where: 'owner_id = ? AND is_synced = 0',
        whereArgs: [_ownerId],
      );
      return [
        for (final row in rows)
          PendingProperty(
            draft: await _decode(txn, row),
            cloudId: row['cloud_id'] as String,
            operation: row['sync_operation'] as String,
            revision: row['cloud_revision'] as int,
            deleted: row['pending_delete'] == 1,
            conflict: row['sync_conflict'] == 1,
          ),
      ];
    });
  }

  Future<void> acknowledge(PendingProperty item, int revision) async {
    final db = await _database();
    await db.transaction((txn) async {
      final rows = await txn.query(
        'drafts',
        where: 'owner_id = ? AND cloud_id = ?',
        whereArgs: [_ownerId, item.cloudId],
      );
      if (rows.isEmpty) return;
      final row = rows.single;
      if (row['cloud_revision'] != item.revision) return;
      final same = row['sync_operation'] == item.operation;
      if (same && item.deleted) {
        await txn.delete(
          'drafts',
          where: 'id = ? AND owner_id = ?',
          whereArgs: [row['id'], _ownerId],
        );
      } else {
        await txn.update(
          'drafts',
          {'cloud_revision': revision, 'is_synced': same ? 1 : 0},
          where: 'id = ? AND owner_id = ?',
          whereArgs: [row['id'], _ownerId],
        );
      }
    });
  }

  Future<void> conflict(PendingProperty item) async {
    final db = await _database();
    await db.update(
      'drafts',
      {'sync_conflict': 1},
      where: 'owner_id = ? AND cloud_id = ? AND cloud_revision = ? AND is_synced = 0',
      whereArgs: [_ownerId, item.cloudId, item.revision],
    );
  }

  Future<bool> needsRemote(
    String cloudId,
    int revision, {
    bool resolve = false,
  }) async {
    final db = await _database();
    final rows = await db.query(
      'drafts',
      where: 'owner_id = ? AND cloud_id = ?',
      whereArgs: [_ownerId, cloudId],
    );
    return rows.isEmpty ||
        (resolve && rows.single['sync_conflict'] == 1) ||
        (rows.single['is_synced'] == 1 &&
            (rows.single['cloud_revision'] as int) < revision);
  }

  // Only replace an acknowledged local copy, never an unsent edit.
  Future<void> importRemote(
    String cloudId,
    int revision,
    PropertyDraft? draft, {
    bool resolve = false,
  }) async {
    final db = await _database();
    await db.transaction((txn) async {
      final rows = await txn.query(
        'drafts',
        where: 'owner_id = ? AND cloud_id = ?',
        whereArgs: [_ownerId, cloudId],
      );
      final previous = rows.isEmpty ? null : rows.single;
      if (previous != null &&
          !(resolve && previous['sync_conflict'] == 1) &&
          (previous['is_synced'] != 1 ||
              (previous['cloud_revision'] as int) >= revision)) {
        return;
      }
      if (draft == null) {
        if (previous != null) {
          await txn.delete(
            'drafts',
            where: 'id = ? AND owner_id = ?',
            whereArgs: [previous['id'], _ownerId],
          );
        }
        return;
      }
      final row = _values(draft)
        ..addAll({
          'cloud_id': cloudId,
          'cloud_revision': revision,
          'is_synced': 1,
          'sync_conflict': 0,
          'pending_delete': 0,
          'sync_operation': null,
        });
      final int id;
      if (previous == null) {
        id = await txn.insert('drafts', row);
      } else {
        id = previous['id'] as int;
        await txn.update(
          'drafts',
          row,
          where: 'id = ? AND owner_id = ?',
          whereArgs: [id, _ownerId],
        );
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
    });
  }

  /// The app holds one repository for its module lifetime. Used by tests.
  Future<void> close() async {
    final pending = _opening;
    _opening = null;
    if (pending != null) await (await pending).close();
  }
}
