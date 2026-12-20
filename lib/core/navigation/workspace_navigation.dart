import 'package:flutter/material.dart';

// Presentation-only workspace selection. Never use these values for auth.
enum WorkspacePreviewRole {
  tenant('Pencari Kost', 'Jelajahi hunian dan pantau pesanan.', Icons.search_rounded),
  owner('Pemilik Kost', 'Kelola properti dan permintaan booking.', Icons.home_work_outlined),
  admin('Admin', 'Pantau data contoh platform secara read-only.', Icons.admin_panel_settings_outlined);

  const WorkspacePreviewRole(this.label, this.description, this.icon);
  final String label;
  final String description;
  final IconData icon;
}

class WorkspaceDestination {
  const WorkspaceDestination(this.label, this.screenId, this.futureRoute, this.icon, this.selectedIcon);
  final String label;
  final String screenId;
  final String futureRoute;
  final IconData icon;
  final IconData selectedIcon;
}

abstract final class WorkspaceNavigation {
  static const tenant = [
    WorkspaceDestination('Beranda', 'TEN-01', '/tenant/home', Icons.home_outlined, Icons.home_rounded),
    WorkspaceDestination('Jelajah', 'TEN-02', '/tenant/explore', Icons.search_outlined, Icons.search_rounded),
    WorkspaceDestination('Favorit', 'TEN-06', '/tenant/favorites', Icons.favorite_border, Icons.favorite_rounded),
    WorkspaceDestination('Pesanan', 'TEN-10', '/tenant/bookings', Icons.receipt_long_outlined, Icons.receipt_long_rounded),
    WorkspaceDestination('Profil', 'TEN-14', '/tenant/profile', Icons.person_outline, Icons.person_rounded),
  ];
  static const owner = [
    WorkspaceDestination('Dashboard', 'OWN-01', '/owner/dashboard', Icons.dashboard_outlined, Icons.dashboard_rounded),
    WorkspaceDestination('Kost Saya', 'OWN-02', '/owner/properties', Icons.apartment_outlined, Icons.apartment_rounded),
    WorkspaceDestination('Booking', 'OWN-12', '/owner/bookings', Icons.calendar_month_outlined, Icons.calendar_month_rounded),
    WorkspaceDestination('Promo', 'OWN-17', '/owner/promos', Icons.local_offer_outlined, Icons.local_offer_rounded),
    WorkspaceDestination('Profil', 'OWN-21', '/owner/profile', Icons.person_outline, Icons.person_rounded),
  ];
  static const admin = [
    WorkspaceDestination('Dashboard', 'ADM-01', '/admin/dashboard', Icons.dashboard_outlined, Icons.dashboard_rounded),
    WorkspaceDestination('Pengguna', 'ADM-02', '/admin/users', Icons.group_outlined, Icons.group_rounded),
    WorkspaceDestination('Kost', 'ADM-04', '/admin/properties', Icons.apartment_outlined, Icons.apartment_rounded),
    WorkspaceDestination('Booking', 'ADM-06', '/admin/bookings', Icons.calendar_month_outlined, Icons.calendar_month_rounded),
    WorkspaceDestination('Lainnya', 'ADM-09', '/admin/profile', Icons.more_horiz, Icons.more_horiz_rounded),
  ];

  static List<WorkspaceDestination> destinations(WorkspacePreviewRole role) =>
      switch (role) {
        WorkspacePreviewRole.tenant => tenant,
        WorkspacePreviewRole.owner => owner,
        WorkspacePreviewRole.admin => admin,
      };
}
