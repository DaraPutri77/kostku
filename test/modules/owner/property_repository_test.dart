import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/property_draft_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:kostku/modules/owner/properties/property_draft.dart';

PropertyDraft draft({
  int? id,
  int available = 2,
  List<Uint8List> photos = const [],
  bool listed = false,
}) => PropertyDraft(
  id: id,
  name: 'Kost Uji',
  area: 'Jombang',
  address: 'Alamat pengujian',
  type: 'Putri',
  monthlyPrice: 1200000,
  totalRooms: 5,
  availableRooms: available,
  facilities: ['Wi-Fi'],
  rules: '',
  photos: photos,
  listedLocally: listed,
  latitude: -7,
  longitude: 112,
  accuracy: 20,
);

void main() {
  sqfliteFfiInit();

  test('SQLite persists draft and photo across reopen; editing and deleting change counts', () async {
    final dir = await Directory.systemTemp.createTemp('kostku_sqlite_test_');
    addTearDown(() => dir.delete(recursive: true));
    final databaseName = '${dir.path}/drafts.db';
    SqlitePropertyDraftRepository repository(String owner) =>
        SqlitePropertyDraftRepository(
          ownerId: owner,
          factory: databaseFactoryFfi,
          databaseName: databaseName,
        );
    final first = repository('owner-a');
    late final int id;
    try {
      expect(await first.list(), isEmpty);
      id = await first.save(
        draft(
          photos: [
            Uint8List.fromList([1, 2, 3]),
          ],
          listed: true,
        ),
      );
      expect((await first.list()).length, 1);
    } finally {
      await first.close();
    }

    final other = repository('owner-b');
    try {
      expect(await other.list(), isEmpty);
      await expectLater(other.save(draft(id: id)), throwsStateError);
      await other.delete(id);
    } finally {
      await other.close();
    }

    final reopened = repository('owner-a');
    try {
      final restored = (await reopened.list()).single;
      expect(restored.id, id);
      expect(restored.photos.single, [1, 2, 3]);
      expect(restored.availableRooms, 2);
      expect(restored.listedLocally, isTrue);
      expect(restored.latitude, -7);
      expect(restored.longitude, 112);
      expect(restored.isSynced, isFalse);
      await reopened.save(draft(id: id, available: 1));
      final updated = (await reopened.list()).single;
      expect(updated.availableRooms, 1);
      expect(updated.photos, isEmpty);
      await reopened.delete(id);
      expect(await reopened.list(), isEmpty);
      await expectLater(
        reopened.save(draft(available: 7)),
        throwsArgumentError,
      );
      expect(await reopened.list(), isEmpty);
    } finally {
      await reopened.close();
    }
  });
}
