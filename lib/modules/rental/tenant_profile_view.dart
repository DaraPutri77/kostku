import 'package:flutter/material.dart';

import '../../core/services/rental_service.dart';

class TenantProfileView extends StatefulWidget {
  const TenantProfileView({super.key, required this.service});
  final RentalService service;
  @override
  State<TenantProfileView> createState() => _TenantProfileViewState();
}

class _TenantProfileViewState extends State<TenantProfileView> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _phone = TextEditingController(),
      _address = TextEditingController();
  String _email = '';
  bool _loading = true, _ready = false, _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _ready = false;
    });
    try {
      final profile = await widget.service.ownProfile();
      if (!mounted) return;
      _name.text = profile['full_name']?.toString() ?? '';
      _phone.text = profile['phone']?.toString() ?? '';
      _address.text = profile['address']?.toString() ?? '';
      setState(() {
        _email = profile['email']?.toString() ?? '';
        _ready = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Profil belum dapat dimuat. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_ready || _saving || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.editProfile(
        _name.text.trim(),
        _phone.text.trim(),
        _address.text.trim(),
      );
      if (mounted) Navigator.pop(context, _name.text.trim());
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Perubahan belum terkonfirmasi. Coba lagi atau periksa profil dari server.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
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
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Edit profil penyewa')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_loading) const LinearProgressIndicator(),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (!_loading && !_ready)
                  OutlinedButton(
                    onPressed: _load,
                    child: const Text('Muat ulang'),
                  ),
                if (_ready) ...[
                  TextFormField(
                    controller: _name,
                    enabled: !_saving,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Nama lengkap *',
                    ),
                    validator: (v) => (v ?? '').trim().length < 3
                        ? 'Minimal 3 karakter.'
                        : null,
                  ),
                  const SizedBox(height: 8),
                  Text('Email akun: $_email'),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _phone,
                    enabled: !_saving,
                    maxLength: 24,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor telepon (opsional)',
                    ),
                    validator: (v) {
                      final s = (v ?? '').trim();
                      return s.isEmpty ||
                              RegExp(r'^[+0-9 ()-]{7,24}$').hasMatch(s)
                          ? null
                          : 'Nomor telepon tidak valid.';
                    },
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _address,
                    enabled: !_saving,
                    maxLength: 300,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Alamat pribadi (opsional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Informasi pribadi hanya dapat diakses oleh akun Anda. Email dan peran tidak diubah di formulir ini.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Menyimpan…' : 'Simpan profil'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
