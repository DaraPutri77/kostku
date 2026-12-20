import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/navigation/workspace_navigation.dart';
import '../../widgets/dashboard_components.dart';
import '../../widgets/kostku_components.dart';
import '../admin/dashboard/admin_dashboard_view.dart';
import '../owner/dashboard/owner_dashboard_view.dart';
import '../tenant/home/tenant_home_view.dart';

// Debug-only gallery for local fixture data. This does not authorize any role.
class WorkspacePreviewView extends StatefulWidget {
  const WorkspacePreviewView({super.key});

  @override
  State<WorkspacePreviewView> createState() => _WorkspacePreviewViewState();
}

class _WorkspacePreviewViewState extends State<WorkspacePreviewView> {
  WorkspacePreviewRole? _role;
  int _tab = 0;

  void _selectRole(WorkspacePreviewRole role) => setState(() {
    _role = role;
    _tab = 0;
  });

  void _selectTab(int index) => setState(() => _tab = index);

  void _returnToPicker() => setState(() {
    _role = null;
    _tab = 0;
  });

  Widget _dashboard(WorkspacePreviewRole role) => switch (role) {
    WorkspacePreviewRole.tenant => TenantHomeView(
      onExplore: () => _selectTab(1),
      onFavorites: () => _selectTab(2),
      onBookings: () => _selectTab(3),
    ),
    WorkspacePreviewRole.owner => OwnerDashboardView(
      onProperties: () => _selectTab(1),
      onBookings: () => _selectTab(2),
      onPromos: () => _selectTab(3),
    ),
    WorkspacePreviewRole.admin => AdminDashboardView(
      onUsers: () => _selectTab(1),
      onProperties: () => _selectTab(2),
      onBookings: () => _selectTab(3),
    ),
  };

  Widget _rolePicker() => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: const Text('Preview dashboard')),
    body: KostKuFormPage(
      maxWidth: 560,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const KostKuBrand(),
          const SizedBox(height: 24),
          Text('Pilih ruang kerja', style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 8),
          const KostKuNotice(message: 'Preview pengembangan, hanya untuk melihat data contoh. Tidak mengubah peran akun maupun memberikan hak akses Admin.'),
          const SizedBox(height: 20),
          for (final role in WorkspacePreviewRole.values) ...[
            DashboardActionTile(
              key: ValueKey('preview-role-${role.name}'),
              label: role.label,
              description: role.description,
              icon: role.icon,
              onTap: () => _selectRole(role),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    ),
  );

  Widget _content(WorkspacePreviewRole role, WorkspaceDestination destination) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth >= 768 ? 24.0 : 16.0;
        return SingleChildScrollView(
          key: ValueKey('${role.name}-${destination.screenId}'),
          padding: EdgeInsets.all(padding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1160),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: KostKuBadge(label: 'Preview · Data contoh', tone: StatusTone.info),
                  ),
                  const SizedBox(height: 16),
                  if (_tab == 0)
                    _dashboard(role)
                  else
                    WorkspacePendingSection(
                      destination: destination,
                      onReturn: () => _selectTab(0),
                    ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = _role;
    if (role == null) return _rolePicker();
    final destinations = WorkspaceNavigation.destinations(role);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 768;
        final extended = constraints.maxWidth >= 1280;
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali ke pilihan peran',
              icon: const Icon(Icons.arrow_back),
              onPressed: _returnToPicker,
            ),
            title: Text('KostKu · ${role.label}', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: _selectTab,
                  destinations: [
                    for (final item in destinations)
                      NavigationDestination(
                        key: ValueKey('nav-${item.screenId}'),
                        icon: Icon(item.icon),
                        selectedIcon: Icon(item.selectedIcon),
                        label: item.label,
                      ),
                  ],
                ),
          body: SafeArea(
            top: false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide) ...[
                  NavigationRail(
                    backgroundColor: AppColors.surface,
                    indicatorColor: AppColors.primaryContainer,
                    extended: extended,
                    minWidth: 72,
                    minExtendedWidth: 220,
                    labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                    selectedIndex: _tab,
                    onDestinationSelected: _selectTab,
                    destinations: [
                      for (final item in destinations)
                        NavigationRailDestination(
                          icon: Icon(item.icon, key: ValueKey('nav-${item.screenId}')),
                          selectedIcon: Icon(item.selectedIcon),
                          label: Text(item.label),
                        ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                ],
                Expanded(child: _content(role, destinations[_tab])),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Each team module replaces its own slot with a real page later.
class WorkspacePendingSection extends StatelessWidget {
  const WorkspacePendingSection({super.key, required this.destination, required this.onReturn});
  final WorkspaceDestination destination;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(destination.label, style: text.headlineLarge),
        const SizedBox(height: 20),
        KostKuCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 12),
              Icon(destination.icon, size: 56, color: AppColors.primary),
              const SizedBox(height: 14),
              Text('Modul belum tersedia', style: text.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text('Navigasi siap. Fitur ini akan dihubungkan ketika modulnya selesai.',
                style: text.bodyMedium?.copyWith(color: AppColors.muted),
                textAlign: TextAlign.center),
              const SizedBox(height: 14),
              KostKuBadge(label: destination.screenId),
              const SizedBox(height: 18),
              OutlinedButton(onPressed: onReturn, child: const Text('Kembali ke dashboard')),
            ],
          ),
        ),
      ],
    );
  }
}
