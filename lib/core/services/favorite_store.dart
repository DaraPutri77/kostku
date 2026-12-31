import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

abstract interface class FavoriteRepository {
  Future<Set<int>> load();
  Future<void> setSaved(int id, bool saved);
}

class DeviceFavoriteRepository implements FavoriteRepository {
  DeviceFavoriteRepository({
    this.key = 'kostku_favorites_local_v1',
    FlutterSecureStorage? storage,
  }) : _storage = storage ?? const FlutterSecureStorage();

  final String key;
  final FlutterSecureStorage _storage;
  Set<int> _ids = {};

  @override
  Future<Set<int>> load() async {
    final raw = await _storage
        .read(key: key)
        .timeout(const Duration(seconds: 5));
    _ids = raw == null
        ? <int>{}
        : (jsonDecode(raw) as List).whereType<int>().toSet();
    return Set<int>.of(_ids);
  }

  @override
  Future<void> setSaved(int id, bool saved) async {
    final next = Set<int>.of(_ids);
    if (saved) {
      next.add(id);
    } else {
      next.remove(id);
    }
    await _storage
        .write(key: key, value: jsonEncode(next.toList()))
        .timeout(const Duration(seconds: 5));
    _ids = next;
  }
}

class MemoryFavoriteRepository implements FavoriteRepository {
  final Set<int> _ids = {};

  @override
  Future<Set<int>> load() async => Set<int>.of(_ids);

  @override
  Future<void> setSaved(int id, bool saved) async {
    if (saved) {
      _ids.add(id);
    } else {
      _ids.remove(id);
    }
  }
}

/// A logged-in tenant always reads and writes server favorites. The old
/// per-device list is offered to the one-time server import, never re-merged.
class CloudFavoriteRepository implements FavoriteRepository {
  CloudFavoriteRepository(this.client, this.userId);

  final sb.SupabaseClient client;
  final String userId;
  static const _timeout = Duration(seconds: 15);

  void _requireUser() {
    if (client.auth.currentUser?.id != userId) {
      throw StateError('Sesi akun berubah.');
    }
  }

  @override
  Future<Set<int>> load() async {
    _requireUser();
    List<int>? legacy;
    try {
      final raw = await const FlutterSecureStorage()
          .read(key: 'kostku_favorites_${userId}_v1')
          .timeout(const Duration(seconds: 3));
      legacy = raw == null
          ? <int>[]
          : (jsonDecode(raw) as List)
                .whereType<int>()
                .where((id) => id > 0)
                .toSet()
                .toList();
    } catch (_) {
      // A blocked local store must not prevent reading the cloud list.
      // A null parameter leaves the one-time import marker unchanged.
    }
    _requireUser();
    final result = await client
        .rpc('kostku_load_favorites', params: {'p_legacy_ids': legacy})
        .timeout(_timeout);
    _requireUser();
    return (result as List).map((id) => (id as num).toInt()).toSet();
  }

  @override
  Future<void> setSaved(int id, bool saved) async {
    _requireUser();
    await client
        .rpc(
          'kostku_set_favorite',
          params: {'p_catalog_id': id, 'p_saved': saved},
        )
        .timeout(_timeout);
    _requireUser();
  }
}

/// Shared by the catalog, dedicated favorites screen and property detail.
class FavoriteStore extends ChangeNotifier {
  FavoriteStore(this.repository);

  final FavoriteRepository repository;
  Set<int> _ids = {};
  bool _closed = false;
  bool ready = false;
  bool busy = false;
  String? error;

  Set<int> get ids => Set<int>.unmodifiable(_ids);
  bool contains(int id) => _ids.contains(id);
  bool get canToggle => ready && !busy && error == null;

  void _emit() {
    if (!_closed) {
      notifyListeners();
    }
  }

  Future<void> reload() async {
    if (_closed || busy) {
      return;
    }
    busy = true;
    error = null;
    _emit();
    try {
      final ids = await repository.load();
      if (_closed) {
        return;
      }
      _ids = ids;
      ready = true;
    } catch (_) {
      error = 'Favorit belum dapat dimuat. Coba lagi.';
    } finally {
      busy = false;
      _emit();
    }
  }

  Future<void> toggle(int id) async {
    if (_closed || !canToggle) {
      return;
    }
    final saved = !contains(id);
    busy = true;
    _emit();
    try {
      await repository.setSaved(id, saved);
      // No optimistic success on a failed or ambiguous network response.
      if (_closed) {
        return;
      }
      if (saved) {
        _ids.add(id);
      } else {
        _ids.remove(id);
      }
    } catch (_) {
      error = 'Perubahan favorit belum terkonfirmasi. Muat ulang sebelum mencoba lagi.';
    } finally {
      busy = false;
      _emit();
    }
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

class FavoriteScope extends InheritedNotifier<FavoriteStore> {
  const FavoriteScope({
    super.key,
    required FavoriteStore super.notifier,
    required super.child,
  });

  static FavoriteStore? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FavoriteScope>()?.notifier;
}
