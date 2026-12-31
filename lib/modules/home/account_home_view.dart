import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../core/services/cloud_property_repository.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/device_location_service.dart';
import '../../core/services/property_draft_repository.dart';
import '../../core/services/supabase_account_repository.dart';
import '../../widgets/dashboard_components.dart';
import '../../widgets/kostku_components.dart';
import '../local_workspace/local_workspace_view.dart';
import '../owner/properties/owner_properties_view.dart';
import '../tenant/explore/tenant_explore_view.dart';
import 'home_controller.dart';
import '../rental/rental_workspace_view.dart';
import '../profile/account_profile_panel.dart';
import '../../core/services/account_profile_service.dart';
import '../../core/services/rental_service.dart';
import '../../core/services/favorite_store.dart';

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
    if (drafts != null) {
      unawaited(drafts.close().catchError((Object _) {}));
    }
    super.dispose();
  }

  int _tab = 0;
  String _accountQuery = '';
  AccountRole? _accountRole;

  Widget _admin() => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: const Text('Administrator'),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: FutureBuilder<List<AccountProfile>>(
          future: _profiles,
          builder: (context, snapshot) {
            final accounts = snapshot.data ?? const <AccountProfile>[];
            final filtered = accounts
                .where(
                  (a) =>
                      (_accountRole == null || a.role == _accountRole) &&
                      a.fullName.toLowerCase().contains(
                        _accountQuery.toLowerCase().trim(),
                      ),
                )
                .toList();
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pusat pengelolaan',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Pantau akun KostKu berdasarkan data server.',
                        style: TextStyle(color: Color(0xFFD6E8C1)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final next = _loadProfiles();
                      setState(() {
                        _profiles = next;
                      });
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Muat ulang akun'),
                  ),
                ),
                const SizedBox(height: 16),
                if (snapshot.connectionState != ConnectionState.done)
                  const Center(child: CircularProgressIndicator())
                else if (snapshot.hasError)
                  const KostKuNotice(
                    message: 'Daftar akun gagal dimuat. Periksa koneksi dan hak akses admin.',
                  )
                else ...[
                  Text(
                    '${accounts.length} akun terdaftar',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  DashboardGrid(
                    minWidth: 150,
                    children: [
                      for (final role in AccountRole.values)
                        DashboardMetric(
                          label: role.label,
                          value:
                              '${accounts.where((a) => a.role == role).length}',
                          icon: role == AccountRole.owner
                              ? Icons.apartment
                              : role == AccountRole.admin
                              ? Icons.admin_panel_settings_outlined
                              : Icons.person_outline,
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Cari nama akun',
                    ),
                    onChanged: (v) => setState(() => _accountQuery = v),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Semua akun'),
                        selected: _accountRole == null,
                        onSelected: (_) => setState(() => _accountRole = null),
                      ),
                      for (final role in AccountRole.values)
                        ChoiceChip(
                          label: Text(role.label),
                          selected: role == _accountRole,
                          onSelected: (_) =>
                              setState(() => _accountRole = role),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (filtered.isEmpty)
                    const Text('Tidak ada akun yang cocok.')
                  else
                    Card(
                      child: Column(
                        children: [
                          for (final account in filtered)
                            ListTile(
                              leading: const CircleAvatar(
                                child: Icon(Icons.person_outline),
                              ),
                              title: Text(account.fullName),
                              subtitle: Text(account.role.label),
                            ),
                        ],
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _profile(AccountProfile? profile) {
    if (profile != null && profile.role != AccountRole.admin) {
      return Obx(
        () => AccountProfilePanel(
          key: ValueKey(profile.id),
          service: CloudAccountProfileService(
            sb.Supabase.instance.client,
            profile.id,
          ),
          initialName: profile.fullName,
          role: profile.role.name,
          onLogout: widget.controller.isLoggingOut.value ? null : _logout,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Profil'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      ProfileAvatar(name: profile?.fullName ?? '', size: 74),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile?.fullName ?? 'Profil tidak tersedia',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(profile?.role.label ?? 'Masuk kembali'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Obx(
                () => OutlinedButton.icon(
                  onPressed: widget.controller.isLoggingOut.value
                      ? null
                      : _logout,
                  icon: const Icon(Icons.logout),
                  label: const Text('Keluar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _logout() async {
    if (await confirmKostKuLogout(context) && mounted) {
      await widget.controller.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.repository.profile;
    if (profile == null) {
      return _profile(null);
    }
    final role = profile.role;
    final label = role == AccountRole.tenant
        ? 'Jelajah'
        : role == AccountRole.owner
        ? 'Kost saya'
        : 'Akun';
    final icon = role == AccountRole.tenant
        ? Icons.explore_outlined
        : role == AccountRole.owner
        ? Icons.apartment
        : Icons.group_outlined;
    final Widget main;
    if (role == AccountRole.owner && _drafts != null) {
      main = OwnerPropertiesView(
        repository: _drafts!,
        locationReader: () => readPropertyLocation(context, _location),
      );
    } else if (role == AccountRole.tenant && _catalog != null) {
      final catalog = _catalog!;
      main = TenantExploreView(
        locationReader: _location,
        loader: catalog.catalog,
        catalogUpdates: catalog.catalogUpdates,
        catalogLabel: 'Katalog online',
        favoriteRepository: CloudFavoriteRepository(
          sb.Supabase.instance.client,
          profile.id,
        ),
        favoritesPage: _tab == 1,
        onOpenFavorites: () => setState(() => _tab = 1),
        onOpenBrowse: () => setState(() => _tab = 0),
      );
    } else if (role == AccountRole.admin) {
      main = _admin();
    } else {
      main = const Center(child: Text('Sesi belum siap. Masuk kembali.'));
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        // Jelajah and Favorit deliberately share the same mounted catalog state.
        final activityIndex = role == AccountRole.tenant ? 2 : 1;
        final pageIndex = role == AccountRole.tenant && _tab > 0
            ? _tab - 1
            : _tab;
        final pages = IndexedStack(
          index: pageIndex,
          children: [
            main,
            if (role != AccountRole.admin)
              _tab == activityIndex
                  ? RentalWorkspaceView(
                      service: RentalService(
                        sb.Supabase.instance.client,
                        profile.id,
                      ),
                      owner: role == AccountRole.owner,
                      onBrowse: () => setState(() => _tab = 0),
                    )
                  : const SizedBox.shrink(),
            _profile(profile),
          ],
        );
        return Scaffold(
          body: Row(
            children: [
              if (wide)
                NavigationRail(
                  extended: constraints.maxWidth >= 1100,
                  minExtendedWidth: 200,
                  labelType: constraints.maxWidth >= 1100
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  backgroundColor: AppColors.surface,
                  leading: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Icon(
                      Icons.home_work,
                      color: AppColors.primary,
                      size: 32,
                    ),
                  ),
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  destinations: [
                    NavigationRailDestination(
                      icon: Icon(icon),
                      label: Text(label),
                    ),
                    if (role == AccountRole.tenant)
                      const NavigationRailDestination(
                        icon: Icon(Icons.favorite_border),
                        selectedIcon: Icon(Icons.favorite),
                        label: Text('Favorit'),
                      ),
                    if (role != AccountRole.admin)
                      const NavigationRailDestination(
                        icon: Icon(Icons.receipt_long_outlined),
                        label: Text('Aktivitas'),
                      ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.person_outline),
                      label: Text('Profil'),
                    ),
                  ],
                ),
              if (wide) const VerticalDivider(width: 1),
              Expanded(child: pages),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  destinations: [
                    NavigationDestination(icon: Icon(icon), label: label),
                    if (role == AccountRole.tenant)
                      const NavigationDestination(
                        icon: Icon(Icons.favorite_border),
                        selectedIcon: Icon(Icons.favorite),
                        label: 'Favorit',
                      ),
                    if (role != AccountRole.admin)
                      const NavigationDestination(
                        icon: Icon(Icons.receipt_long_outlined),
                        label: 'Aktivitas',
                      ),
                    const NavigationDestination(
                      icon: Icon(Icons.person_outline),
                      label: 'Profil',
                    ),
                  ],
                ),
        );
      },
    );
  }
}
