import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/account_profile_service.dart';

String roleLabel(String role) => switch (role) {
  'owner' => 'Pemilik Kost',
  'tenant' => 'Penyewa Kost',
  'admin' => 'Administrator',
  _ => 'Akun KostKu',
};

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.photo,
    required this.name,
    this.size = 80,
  });
  final Uint8List? photo;
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2);
    final initials = words
        .map((word) => String.fromCharCode(word.runes.first).toUpperCase())
        .join();
    Widget fallback() => ColoredBox(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Center(
        child: initials.isEmpty
            ? Icon(Icons.person_outline, size: size / 2)
            : Text(
                initials,
                style: TextStyle(
                  fontSize: size / 3.2,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
    return Semantics(
      label: 'Foto profil',
      child: SizedBox.square(
        dimension: size,
        child: ClipOval(
          child: photo == null
              ? fallback()
              : Image.memory(
                  photo!,
                  fit: BoxFit.cover,
                  gaplessPlayback: false,
                  errorBuilder: (_, _, _) => fallback(),
                ),
        ),
      ),
    );
  }
}

class AccountProfilePanel extends StatefulWidget {
  const AccountProfilePanel({
    super.key,
    required this.service,
    required this.initialName,
    required this.role,
    required this.onLogout,
  });
  final AccountProfileGateway service;
  final String initialName, role;
  final Future<void> Function()? onLogout;
  @override
  State<AccountProfilePanel> createState() => _AccountProfilePanelState();
}

class _AccountProfilePanelState extends State<AccountProfilePanel> {
  AccountDetails? _profile;
  bool _loading = true, _failed = false, _saved = false, _opening = false;

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _failed = false;
      _saved = false;
    });
    try {
      final profile = await widget.service.load();
      if (mounted) {
        setState(() => _profile = profile);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _edit() async {
    final profile = _profile;
    if (profile == null || _opening || _loading || _failed) {
      return;
    }
    setState(() => _opening = true);
    try {
      final saved = await Navigator.of(context).push<AccountDetails>(
        MaterialPageRoute(
          builder: (_) =>
              AccountProfileEditor(service: widget.service, initial: profile),
        ),
      );
      if (!mounted || saved == null) {
        return;
      }
      setState(() {
        _profile = saved;
        _saved = true;
        _failed = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil berhasil disimpan.')),
      );
    } finally {
      if (mounted) {
        setState(() => _opening = false);
      }
    }
  }

  Widget _detail(IconData icon, String label, String value) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
    leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
    title: Text(label, style: Theme.of(context).textTheme.bodySmall),
    subtitle: Text(
      value.isEmpty ? 'Belum diisi' : value,
      style: Theme.of(context).textTheme.bodyLarge,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final name = profile?.name ?? widget.initialName;
    final editable = widget.role == 'tenant' || widget.role == 'owner';
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Profil'),
        actions: [
          IconButton(
            onPressed: _loading || _opening ? null : _reload,
            tooltip: 'Muat ulang profil',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final avatar = ProfileAvatar(
                        photo: profile?.avatarBytes,
                        name: name,
                        size: 86,
                      );
                      final identity = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            roleLabel(profile?.role ?? widget.role),
                            style: TextStyle(color: colors.primary),
                          ),
                          if (profile?.email.isNotEmpty == true) ...[
                            const SizedBox(height: 5),
                            Text(
                              profile!.email,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ],
                      );
                      return constraints.maxWidth < 350
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                avatar,
                                const SizedBox(height: 14),
                                identity,
                              ],
                            )
                          : Row(
                              children: [
                                avatar,
                                const SizedBox(width: 18),
                                Expanded(child: identity),
                              ],
                            );
                    },
                  ),
                ),
              ),
              if (_loading) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              if (_failed)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(Icons.wifi_off_outlined, color: colors.error),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Profil belum dapat dimuat. Coba lagi saat terhubung ke internet.',
                          ),
                        ),
                        TextButton(
                          onPressed: _reload,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_saved)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline, color: colors.primary),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text('Profil berhasil diperbarui.'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (profile?.avatarUnavailable == true)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Text('Foto belum dapat dimuat. Muat ulang profil.'),
                ),
              const SizedBox(height: 16),
              Text(
                'Informasi pribadi',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (profile != null)
                Card(
                  child: Column(
                    children: [
                      _detail(
                        Icons.person_outline,
                        'Nama lengkap',
                        profile.name,
                      ),
                      const Divider(height: 1),
                      _detail(Icons.mail_outline, 'Email akun', profile.email),
                      const Divider(height: 1),
                      _detail(
                        Icons.phone_outlined,
                        'Nomor telepon',
                        profile.phone,
                      ),
                      const Divider(height: 1),
                      _detail(
                        Icons.location_on_outlined,
                        'Alamat pribadi',
                        profile.address,
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              if (editable)
                FilledButton.icon(
                  key: const ValueKey('edit-account-profile'),
                  onPressed: profile == null || _loading || _failed || _opening
                      ? null
                      : _edit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit profil'),
                ),
              const SizedBox(height: 24),
              Text('Akun', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: Icon(Icons.logout, color: colors.error),
                  title: Text('Keluar', style: TextStyle(color: colors.error)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: widget.onLogout,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AccountProfileEditor extends StatefulWidget {
  const AccountProfileEditor({
    super.key,
    required this.service,
    required this.initial,
    this.pickPhoto,
  });
  final AccountProfileGateway service;
  final AccountDetails initial;
  final Future<AvatarSelection?> Function(ImageSource)? pickPhoto;
  @override
  State<AccountProfileEditor> createState() => _AccountProfileEditorState();
}

class _AccountProfileEditorState extends State<AccountProfileEditor> {
  final _form = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final _name = TextEditingController(text: widget.initial.name);
  late final _phone = TextEditingController(text: widget.initial.phone);
  late final _address = TextEditingController(text: widget.initial.address);
  AvatarChange _change = AvatarChange.keep;
  AvatarSelection? _picked;
  bool _saving = false, _picking = false;
  String? _error;

  bool get _busy => _saving || _picking;
  Uint8List? get _preview => switch (_change) {
    AvatarChange.keep => widget.initial.avatarBytes,
    AvatarChange.replace => _picked?.bytes,
    AvatarChange.remove => null,
  };

  Future<AvatarSelection?> _choose(ImageSource source) async {
    final pick = widget.pickPhoto;
    if (pick != null) {
      return pick(source);
    }
    final image = await _picker.pickImage(
      source: source,
      maxWidth: 640,
      maxHeight: 640,
      imageQuality: 82,
    );
    if (image == null) {
      return null;
    }
    if (await image.length() > AvatarSelection.maxBytes) {
      throw const FormatException('Ukuran foto maksimal 2 MB.');
    }
    final avatar = AvatarSelection.fromBytes(await image.readAsBytes());
    // Check that the selected file decodes as an image before offering save.
    final codec = await ui.instantiateImageCodec(
      avatar.bytes,
      targetWidth: 64,
      allowUpscaling: false,
    );
    try {
      final frame = await codec.getNextFrame();
      frame.image.dispose();
    } finally {
      codec.dispose();
    }
    return avatar;
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) {
      return;
    }
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final selected = await _choose(source);
      if (mounted && selected != null) {
        setState(() {
          _picked = selected;
          _change = AvatarChange.replace;
        });
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Foto belum dapat dipilih. Periksa izin atau pilih foto lain.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.service.save(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        address: _address.text.trim(),
        avatarChange: _change,
        avatar: _picked,
      );
      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Penyimpanan belum terkonfirmasi. Periksa koneksi, lalu muat ulang profil sebelum mencoba lagi.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nativeCamera =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Edit profil')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: ProfileAvatar(
                      photo: _preview,
                      name: _name.text,
                      size: 104,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _pick(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Pilih foto'),
                        ),
                        if (nativeCamera)
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _pick(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: const Text('Kamera'),
                          ),
                        if (_preview != null ||
                            (_change == AvatarChange.keep &&
                                widget.initial.avatarPath != null))
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                    _picked = null;
                                    _change = AvatarChange.remove;
                                    _error = null;
                                  }),
                            child: const Text('Hapus foto'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'JPG, PNG, WebP · maksimal 2 MB',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Informasi pribadi',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('profile-name'),
                    controller: _name,
                    enabled: !_busy,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Nama lengkap',
                      prefixIcon: Icon(Icons.person_outline),
                      counterText: '',
                    ),
                    validator: (v) => (v ?? '').trim().length < 3
                        ? 'Nama minimal 3 karakter.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Email akun',
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                    child: Text(widget.initial.email),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('profile-phone'),
                    controller: _phone,
                    enabled: !_busy,
                    maxLength: 24,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor telepon (opsional)',
                      prefixIcon: Icon(Icons.phone_outlined),
                      counterText: '',
                    ),
                    validator: (value) {
                      final text = (value ?? '').trim();
                      if (text.isEmpty) {
                        return null;
                      }
                      final length = text
                          .replaceAll(RegExp(r'[^0-9]'), '')
                          .length;
                      return RegExp(r'^[+0-9 ()-]{7,24}$').hasMatch(text) &&
                              length >= 7 &&
                              length <= 15
                          ? null
                          : 'Masukkan nomor telepon yang valid.';
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('profile-address'),
                    controller: _address,
                    enabled: !_busy,
                    maxLength: 300,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Alamat pribadi (opsional)',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Email dan peran akun tidak diubah di sini. Foto dan informasi ini hanya dapat dilihat oleh akunmu.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const ValueKey('save-account-profile'),
                    onPressed: _busy ? null : _save,
                    child: Text(_saving ? 'Menyimpan…' : 'Simpan perubahan'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
