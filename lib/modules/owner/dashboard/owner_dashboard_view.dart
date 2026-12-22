import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../widgets/dashboard_components.dart';
import '../../../widgets/kostku_components.dart';
import '../../../widgets/primary_button.dart';
import '../../workspace_preview/preview_fixtures.dart';

class OwnerDashboardView extends StatelessWidget {
  const OwnerDashboardView({super.key, required this.onProperties, required this.onBookings, required this.onPromos});
  final VoidCallback onProperties;
  final VoidCallback onBookings;
  final VoidCallback onPromos;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = PreviewFixtures.properties.fold<int>(0, (sum, p) => sum + p.totalRooms);
    final free = PreviewFixtures.properties.fold<int>(0, (sum, p) => sum + p.freeRooms);
    final pending = PreviewFixtures.bookingCounts['Menunggu']!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Dashboard Pemilik', style: text.headlineLarge),
        const SizedBox(height: 6),
        Text('Ringkasan properti dan aktivitas booking.', style: text.bodyMedium?.copyWith(color: AppColors.muted)),
        const SizedBox(height: 18),
        DashboardGrid(
          minWidth: 132,
          maxColumns: 4,
          children: [
            DashboardMetric(label: 'Properti', value: '${PreviewFixtures.properties.length}', icon: Icons.apartment_rounded),
            DashboardMetric(label: 'Total kamar', value: '$total', icon: Icons.bed_outlined),
            DashboardMetric(label: 'Kamar tersedia', value: '$free', icon: Icons.meeting_room_outlined),
            DashboardMetric(label: 'Booking menunggu', value: '$pending', icon: Icons.pending_actions, tone: AppColors.warning, background: AppColors.warningContainer),
          ],
        ),
        const SizedBox(height: 20),
        KostKuCard(
          color: AppColors.primary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ketersediaan kamar', style: text.titleMedium?.copyWith(color: AppColors.onPrimary)),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('$free', style: text.headlineLarge?.copyWith(color: AppColors.onPrimary)),
                  const SizedBox(width: 5),
                  Expanded(child: Text('dari $total kamar tersedia', style: text.bodySmall?.copyWith(color: AppColors.primaryContainer))),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: total == 0 ? 0 : free / total,
                minHeight: 9,
                color: AppColors.secondaryContainer,
                backgroundColor: AppColors.primaryDark,
                borderRadius: BorderRadius.circular(8),
              ),
              const SizedBox(height: 12),
              Text('Ringkasan ilustrasi, bukan kuota aktual.', style: text.bodySmall?.copyWith(color: AppColors.primaryContainer)),
            ],
          ),
        ),
        const SizedBox(height: 18),
        PrimaryButton(text: 'Kelola kost saya', onPressed: onProperties),
        const SizedBox(height: 12),
        DashboardGrid(
          minWidth: 250,
          maxColumns: 2,
          children: [
            DashboardActionTile(label: 'Booking masuk', description: '$pending permintaan menunggu konfirmasi', icon: Icons.event_available_outlined, onTap: onBookings),
            DashboardActionTile(label: 'Kelola promo', description: 'Atur penawaran hunian', icon: Icons.local_offer_outlined, onTap: onPromos),
          ],
        ),
        const SizedBox(height: 24),
        DashboardSectionTitle('Properti saya', actionLabel: 'Lihat semua', onAction: onProperties),
        const SizedBox(height: 10),
        DashboardGrid(
          minWidth: 260,
          maxColumns: 2,
          children: [
            for (final property in PreviewFixtures.properties)
              PreviewPropertyCard(property: property, owner: true),
          ],
        ),
      ],
    );
  }
}
