import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

enum AvatarChange { keep, replace, remove }

class AvatarSelection {
  const AvatarSelection(this.bytes, this.extension, this.mimeType);
  final Uint8List bytes;
  final String extension, mimeType;

  static const maxBytes = 2 * 1024 * 1024;

  static AvatarSelection fromBytes(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('Ukuran foto maksimal 2 MB.');
    }
    bool starts(List<int> signature, [int offset = 0]) =>
        bytes.length >= offset + signature.length &&
        List.generate(
          signature.length,
          (i) => bytes[offset + i] == signature[i],
        ).every((v) => v);
    if (starts([0xff, 0xd8, 0xff])) {
      return AvatarSelection(bytes, 'jpg', 'image/jpeg');
    }
    if (starts([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) {
      return AvatarSelection(bytes, 'png', 'image/png');
    }
    if (starts([0x52, 0x49, 0x46, 0x46]) &&
        starts([0x57, 0x45, 0x42, 0x50], 8)) {
      return AvatarSelection(bytes, 'webp', 'image/webp');
    }
    throw const FormatException('Pilih foto JPG, PNG, atau WebP.');
  }
}

class AccountDetails {
  const AccountDetails({
    required this.name,
    required this.email,
    required this.role,
    this.phone = '',
    this.address = '',
    this.avatarPath,
    this.avatarBytes,
    this.avatarUnavailable = false,
  });
  final String name, email, role, phone, address;
  final String? avatarPath;
  final Uint8List? avatarBytes;
  final bool avatarUnavailable;
}

abstract interface class AccountProfileGateway {
  Future<AccountDetails> load();
  Future<AccountDetails> save({
    required String name,
    required String phone,
    required String address,
    required AvatarChange avatarChange,
    AvatarSelection? avatar,
  });
}

class CloudAccountProfileService implements AccountProfileGateway {
  CloudAccountProfileService(this.client, this.userId);
  final sb.SupabaseClient client;
  final String userId;
  static const bucket = 'kostku-profile-avatars';
  static const _timeout = Duration(seconds: 25);

  void _checkSession() {
    if (client.auth.currentUser?.id != userId) {
      throw StateError('Sesi berubah. Masuk kembali.');
    }
  }

  @override
  Future<AccountDetails> load() async {
    _checkSession();
    final profile = await client
        .from('kostku_profiles')
        .select('full_name,role')
        .eq('id', userId)
        .single()
        .timeout(_timeout);
    final details = await client
        .from('kostku_tenant_details')
        .select('phone,address,avatar_path')
        .eq('user_id', userId)
        .maybeSingle()
        .timeout(_timeout);
    _checkSession();
    final path = details?['avatar_path'] as String?;
    Uint8List? bytes;
    bool unavailable = false;
    if (path != null) {
      try {
        bytes = await client.storage
            .from(bucket)
            .download(path)
            .timeout(_timeout);
      } catch (_) {
        unavailable = true;
      }
    }
    _checkSession();
    return AccountDetails(
      name: profile['full_name'] as String,
      role: profile['role'] as String,
      email: client.auth.currentUser?.email ?? '',
      phone: details?['phone'] as String? ?? '',
      address: details?['address'] as String? ?? '',
      avatarPath: path,
      avatarBytes: bytes,
      avatarUnavailable: unavailable,
    );
  }

  @override
  Future<AccountDetails> save({
    required String name,
    required String phone,
    required String address,
    required AvatarChange avatarChange,
    AvatarSelection? avatar,
  }) async {
    _checkSession();
    String? uploaded;
    if (avatarChange == AvatarChange.replace) {
      if (avatar == null) {
        throw const FormatException('Pilih foto profil.');
      }
      final safe = AvatarSelection.fromBytes(avatar.bytes);
      uploaded =
          '$userId/avatar-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1000000000)}.${safe.extension}';
      await client.storage
          .from(bucket)
          .uploadBinary(
            uploaded,
            safe.bytes,
            fileOptions: sb.FileOptions(
              contentType: safe.mimeType,
              cacheControl: '0',
              upsert: false,
            ),
          )
          .timeout(_timeout);
    }
    _checkSession();
    // Do not remove an uploaded object after an ambiguous network failure:
    // the operation could have committed. The next successful edit can safely
    // remove the formerly referenced object through storage RLS.
    final oldPath = await client
        .rpc(
          'kostku_edit_account_profile',
          params: {
            'p_name': name,
            'p_phone': phone,
            'p_address': address,
            'p_avatar_action': avatarChange.name,
            'p_avatar_path': uploaded,
          },
        )
        .timeout(_timeout);
    final saved = await load();
    if (oldPath is String && oldPath != saved.avatarPath) {
      try {
        await client.storage.from(bucket).remove([oldPath]).timeout(_timeout);
      } catch (_) {
        // A failed cleanup must not turn an already-saved profile into a failure.
      }
    }
    _checkSession();
    if (saved.name != name ||
        saved.phone != phone ||
        saved.address != address ||
        (avatarChange == AvatarChange.replace &&
            saved.avatarPath != uploaded) ||
        (avatarChange == AvatarChange.remove && saved.avatarPath != null)) {
      throw StateError('Profil berubah di perangkat lain. Muat ulang.');
    }
    return saved;
  }
}
