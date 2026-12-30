import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../core/services/cloud_property_repository.dart';

import '../../core/services/device_location_service.dart';
import '../../core/services/property_draft_repository.dart';
import '../../core/services/supabase_account_repository.dart';
import '../../widgets/dashboard_components.dart';
import '../../widgets/kostku_components.dart';
import '../local_workspace/local_workspace_view.dart';
import '../owner/properties/owner_properties_view.dart';
import '../tenant/explore/tenant_explore_view.dart';
import 'home_controller.dart';

class AccountHomeView extends StatefulWidget {
  const AccountHomeView({
    super.key,
    required this.repository,
    required this.controller,
  });

  final SupabaseAccountRepository repository;
  final HomeController controller;

  @override
  State<AccountHomeView> createState() => _AccountHomeViewState();
}

class _AccountHomeViewState extends State<AccountHomeView> {
  final _location = DeviceLocationService();
  CloudPropertyRepository? _drafts;
  SupabasePropertyGateway? _catalog;
  Future<List<AccountProfile>>? _profiles;

  @override
  void initState() {
    super.initState();
    final profile = widget.repository.profile;
    if (profile != null &&
        (profile.role == AccountRole.owner ||
            profile.role == AccountRole.tenant)) {
      final gateway = SupabasePropertyGateway(
        sb.Supabase.instance.client,
        profile.id,
      );
      if (profile.role == AccountRole.owner) {
        _drafts = CloudPropertyRepository(
          SqlitePropertyDraftRepository(
            ownerId: 'account:${profile.id}',
            cloudEnabled: true,
          ),
          gateway,
        );
      } else {
        _catalog = gateway;
      }
    } else if (profile?.role == AccountRole.admin) {
      _profiles = _loadProfiles();
    }
  }

  Future<List<AccountProfile>> _loadProfiles() =>
      Future<List<AccountProfile>>.sync(widget.repository.listProfiles)
          .timeout(const Duration(seconds: 20));

  @override
  void dispose() {
    final drafts = _drafts;
    if (drafts != null) unawaited(drafts.close().catchError((Object _) {}));
    super.dispose();
  }

  Future<void> _openOwner() async {
    final drafts = _drafts;
    if (drafts == null ||
        widget.repository.profile?.role != AccountRole.owner) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => OwnerPropertiesView(
          repository: drafts,
          locationReader: () => readPropertyLocation(context, _location),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _openTenant() {
    final catalog = _catalog;
    if (catalog == null ||
        widget.repository.profile?.role != AccountRole.tenant) {
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TenantExploreView(
          locationReader: _location,
          loader: catalog.catalog,
          catalogUpdates: catalog.catalogUpdates,
          catalogLabel: 'Katalog online · Kost dari pemilik terdaftar',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.repository.profile;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('KostKu'),
        actions: [
          Obx(
            () => TextButton.icon(
              onPressed: widget.controller.isLoggingOut.value
                  ? null
                  : widget.controller.logout,
              icon: const Icon(Icons.logout),
              label: const Text('Keluar'),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const KostKuBrand(),
              const SizedBox(height: 24),
              if (profile == null)
                const KostKuNotice(
                  message:
                      'Profil sesi tidak tersedia. Keluar dan masuk kembali.',
                )
              else ...[
                Text(
                  'Halo, ${profile.fullName}',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  profile.role.label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 20),
                if (profile.role == AccountRole.owner) ...[
                  const KostKuNotice(
                    message: 'Publikasikan kost untuk menampilkannya kepada penyewa. Perubahan lokal akan disinkronkan saat koneksi tersedia.',
                  ),
                  const SizedBox(height: 16),
                  DashboardActionTile(
                    label: 'Kost saya',
                    description: 'Tambah, lihat, ubah dan hapus kost, foto serta lokasi.',
                    icon: Icons.home_work_outlined,
                    onTap: _openOwner,
                  ),
                ] else if (profile.role == AccountRole.tenant) ...[
                  DashboardActionTile(
                    label: 'Jelajah kost',
                    description: 'Cari kost berdasarkan area, harga, fasilitas, dan lokasi.',
                    icon: Icons.search_outlined,
                    onTap: _openTenant,
                  ),
                  const SizedBox(height: 16),
                  const KostKuNotice(
                    message: 'Jelajahi kost yang dipublikasikan oleh pemilik. Pemesanan online belum tersedia.',
                  ),
                ] else ...[
                  const Text('Daftar akun server'),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      final next = _loadProfiles();
                      setState(() {
                        _profiles = next;
                      });
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Muat ulang akun'),
                  ),
                  FutureBuilder<List<AccountProfile>>(
                    future: _profiles,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return const Text(
                          'Daftar akun gagal dimuat. Periksa koneksi dan hak akses admin.',
                        );
                      }
                      final profiles = snapshot.data ?? [];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('${profiles.length} akun terdaftar'),
                          for (final account in profiles)
                            ListTile(
                              leading: const Icon(Icons.person_outline),
                              title: Text(account.fullName),
                              subtitle: Text(account.role.label),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
