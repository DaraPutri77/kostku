import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../modules/owner/properties/property_draft.dart';
import '../../modules/tenant/explore/explore_filter.dart';
import 'property_draft_repository.dart';

class CloudApplyResult {
  const CloudApplyResult(this.revision, {this.conflict = false});
  final int revision;
  final bool conflict;
}

abstract interface class PropertyCloudGateway {
  Future<CloudApplyResult> apply(PendingProperty item);
  Future<List<Map<String, dynamic>>> ownerRows();
  Future<PropertyDraft> downloadDraft(Map<String, dynamic> row);
}

class SupabasePropertyGateway implements PropertyCloudGateway {
  SupabasePropertyGateway(this.client, this.userId);
  final sb.SupabaseClient client;
  final String userId;
  static const _timeout = Duration(seconds: 15);
  static const _table = 'kostku_properties';
  static const _bucket = 'kostku-property-photos';
  final _catalogPhotos = <String, Uint8List>{};

  void _requireUser() {
    if (client.auth.currentUser?.id != userId) {
      throw StateError('Sesi akun berubah.');
    }
  }

  @override
  Future<CloudApplyResult> apply(PendingProperty item) async {
    _requireUser();
    final d = item.draft;
    final paths = <String>[];
    if (!item.deleted) {
      for (var i = 0; i < d.photos.length; i++) {
        _requireUser();
        final path = '$userId/${item.cloudId}/${item.operation}/$i.bin';
        await client.storage
            .from(_bucket)
            .uploadBinary(
              path,
              d.photos[i],
              fileOptions: const sb.FileOptions(
                upsert: true,
                contentType: 'application/octet-stream',
              ),
            )
            .timeout(_timeout);
        paths.add(path);
      }
    }
    _requireUser();
    final result = await client
        .rpc(
          'kostku_apply_property',
          params: {
            'p_id': item.cloudId,
            'p_expected_revision': item.revision,
            'p_operation': item.operation,
            'p_deleted': item.deleted,
            'p_data': {
              'name': d.name,
              'area': d.area,
              'address': d.address,
              'type': d.type,
              'monthly_price': d.monthlyPrice,
              'total_rooms': d.totalRooms,
              'available_rooms': d.availableRooms,
              'facilities': d.facilities,
              'rules': d.rules,
              'latitude': d.latitude,
              'longitude': d.longitude,
              'accuracy': d.accuracy,
              'listed': d.listedLocally,
            },
            'p_photo_paths': paths,
          },
        )
        .timeout(_timeout);
    _requireUser();
    final row = Map<String, dynamic>.from(result as Map);
    if (row['status'] != 'ok' && row['status'] != 'conflict') {
      throw StateError('Respons sinkronisasi tidak valid.');
    }
    return CloudApplyResult(
      (row['revision'] as num).toInt(),
      conflict: row['status'] == 'conflict',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> ownerRows() async {
    _requireUser();
    final rows = await client
        .from(_table)
        .select()
        .eq('owner_id', userId)
        .order('updated_at', ascending: false)
        .timeout(_timeout);
    _requireUser();
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Uint8List> _photo(String path) async {
    _requireUser();
    final bytes = await client.storage
        .from(_bucket)
        .download(path)
        .timeout(_timeout);
    _requireUser();
    return bytes;
  }

  @override
  Future<PropertyDraft> downloadDraft(Map<String, dynamic> row) async {
    _requireUser();
    if (row['owner_id'] != userId || row['deleted'] == true) {
      throw StateError('Properti bukan milik akun ini.');
    }
    final photos = <Uint8List>[];
    for (final path in List<String>.from(row['photo_paths'] as List)) {
      photos.add(await _photo(path));
    }
    return PropertyDraft(
      name: row['name'] as String,
      area: row['area'] as String,
      address: row['address'] as String,
      type: row['type'] as String,
      monthlyPrice: (row['monthly_price'] as num).toInt(),
      totalRooms: (row['total_rooms'] as num).toInt(),
      availableRooms: (row['available_rooms'] as num).toInt(),
      facilities: List<String>.from(row['facilities'] as List),
      rules: row['rules'] as String,
      latitude: (row['latitude'] as num?)?.toDouble(),
      longitude: (row['longitude'] as num?)?.toDouble(),
      accuracy: (row['accuracy'] as num?)?.toDouble(),
      listedLocally: row['listed'] == true,
      photos: photos,
    );
  }

  // This signal also changes when a listing is removed or made private.
  Stream<int> get catalogUpdates {
    _requireUser();
    return client
        .from('kostku_catalog_state')
        .stream(primaryKey: ['id'])
        .map(
          (rows) => rows.isEmpty ? 0 : (rows.first['version'] as num).toInt(),
        )
        .distinct();
  }

  Future<List<ExploreListing>> catalog() async {
    _requireUser();
    final rows = await client
        .from(_table)
        .select()
        .eq('listed', true)
        .eq('deleted', false)
        .order('updated_at', ascending: false)
        .timeout(_timeout);
    _requireUser();
    final result = <ExploreListing>[];
    for (final row in rows) {
      Uint8List? photo;
      final paths = List<String>.from(row['photo_paths'] as List);
      if (paths.isNotEmpty) {
        try {
          final bytes =
              _catalogPhotos[paths.first] ?? await _photo(paths.first);
          photo = bytes;
          if (_catalogPhotos.length >= 32) {
            _catalogPhotos.remove(_catalogPhotos.keys.first);
          }
          _catalogPhotos[paths.first] = bytes;
        } catch (_) {
          // The listing is still usable if just its image fails to load.
          _requireUser();
        }
      }
      result.add(
        ExploreListing(
          id: (row['catalog_id'] as num).toInt(),
          name: row['name'] as String,
          area: row['area'] as String,
          address: row['address'] as String,
          type: row['type'] as String,
          monthlyPrice: (row['monthly_price'] as num).toInt(),
          availableRooms: (row['available_rooms'] as num).toInt(),
          facilities: List<String>.from(row['facilities'] as List),
          totalRooms: (row['total_rooms'] as num).toInt(),
          rules: row['rules'] as String?,
          galleryLoader: () async {
            _requireUser();
            final images = <Uint8List>[];
            for (final path in paths) {
              final bytes = _catalogPhotos[path] ?? await _photo(path);
              _requireUser();
              images.add(bytes);
            }
            return images;
          },
          latitude: (row['latitude'] as num?)?.toDouble(),
          longitude: (row['longitude'] as num?)?.toDouble(),
          photo: photo,
        ),
      );
    }
    _requireUser();
    return result;
  }
}

class CloudPropertyRepository implements PropertyDraftRepository {
  CloudPropertyRepository(this.local, this.gateway, {bool autoSync = true}) {
    if (autoSync) {
      _timer = Timer.periodic(
        const Duration(seconds: 20),
        (_) => unawaited(sync()),
      );
      unawaited(sync());
    }
  }
  final SqlitePropertyDraftRepository local;
  final PropertyCloudGateway gateway;
  final _changes = StreamController<void>.broadcast();
  Timer? _timer;
  Future<void>? _active;
  bool _closed = false;
  bool busy = false;
  int pendingCount = 0, conflictCount = 0;
  String? errorMessage;
  Stream<void> get changes => _changes.stream;

  void _notify() {
    if (!_closed) {
      _changes.add(null);
    }
  }

  @override
  Future<List<PropertyDraft>> list() async {
    await local.prepareCloud();
    return local.list();
  }

  @override
  Future<int> save(PropertyDraft draft) async {
    if (_closed) {
      throw StateError('Sesi telah ditutup.');
    }
    final id = await local.save(draft);
    unawaited(sync());
    return id;
  }

  @override
  Future<void> delete(int id) async {
    if (_closed) {
      throw StateError('Sesi telah ditutup.');
    }
    await local.delete(id);
    unawaited(sync());
  }

  // Single flight: no overlapping upload/retry. Local writes remain transactional.
  Future<void> sync({bool useServerForConflicts = false}) {
    if (_closed) {
      return Future<void>.value();
    }
    final active = _active;
    if (active != null) {
      if (!useServerForConflicts) {
        return active;
      }
      return active.then((_) => sync(useServerForConflicts: true));
    }
    final future = _run(useServerForConflicts).whenComplete(() {
      _active = null;
    });
    _active = future;
    return future;
  }

  Future<void> _run(bool resolve) async {
    busy = true;
    errorMessage = null;
    _notify();
    try {
      final changes = await local.pending();
      for (final item in changes) {
        if (_closed) {
          return;
        }
        if (item.conflict) {
          continue;
        }
        final result = await gateway.apply(item);
        if (_closed) {
          return;
        }
        if (result.conflict) {
          await local.conflict(item);
        } else {
          await local.acknowledge(item, result.revision);
        }
      }
      if (_closed) {
        return;
      }
      final rows = await gateway.ownerRows();
      for (final row in rows) {
        if (_closed) {
          return;
        }
        final id = row['id'] as String;
        final revision = (row['revision'] as num).toInt();
        if (!await local.needsRemote(id, revision, resolve: resolve)) {
          continue;
        }
        final draft = row['deleted'] == true
            ? null
            : await gateway.downloadDraft(row);
        if (_closed) {
          return;
        }
        await local.importRemote(id, revision, draft, resolve: resolve);
      }
    } catch (_) {
      errorMessage = 'Sinkronisasi belum selesai. Periksa internet atau konfigurasi, lalu coba lagi.';
    } finally {
      if (!_closed) {
        try {
          final remaining = await local.pending();
          pendingCount = remaining.length;
          conflictCount = remaining.where((item) => item.conflict).length;
        } catch (_) {
          errorMessage = 'Penyimpanan belum dapat dibaca.';
        }
      }
      busy = false;
      _notify();
    }
  }

  Future<void> close() async {
    _closed = true;
    _timer?.cancel();
    final active = _active;
    if (active != null) {
      await active;
    }
    await _changes.close();
    await local.close();
  }
}
