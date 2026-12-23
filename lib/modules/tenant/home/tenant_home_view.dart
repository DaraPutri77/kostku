import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../widgets/dashboard_components.dart';
import '../../../widgets/kostku_components.dart';
import '../../../widgets/primary_button.dart';
import '../../workspace_preview/preview_fixtures.dart';

class TenantHomeView extends StatelessWidget {
  const TenantHomeView({
    super.key,
    required this.onExplore,
    required this.onFavorites,
    required this.onBookings,
  });
  final VoidCallback onExplore;
  final VoidCallback onFavorites;
  final VoidCallback onBookings;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Halo, pencari kost!', style: text.headlineLarge),
        const SizedBox(height: 6),
        Text(
          'Temukan tempat tinggal yang sesuai kebutuhan Anda.',
          style: text.bodyMedium?.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        KostKuCard(
          color: AppColors.primary,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    color: AppColors.primaryContainer,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Area contoh: Jombang',
                      style: text.bodySmall?.copyWith(
                        color: AppColors.primaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Kost nyaman, lebih dekat.',
                style: text.headlineLarge?.copyWith(color: AppColors.onPrimary),
              ),
              const SizedBox(height: 8),
              Text(
                'Jelajahi pilihan hunian sesuai lokasi, fasilitas, dan anggaran.',
                style: text.bodyMedium?.copyWith(
                  color: AppColors.primaryContainer,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: onExplore,
                  icon: const Icon(Icons.search_rounded),
                  label: const Text('Jelajahi kost'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        DashboardGrid(
          minWidth: 240,
          maxColumns: 2,
          children: [
            DashboardActionTile(
              label: 'Kost favorit',
              description: 'Hunian yang disimpan',
              icon: Icons.favorite_border,
              onTap: onFavorites,
            ),
            DashboardActionTile(
              label: 'Pesanan saya',
              description: 'Pantau pengajuan booking',
              icon: Icons.receipt_long_outlined,
              onTap: onBookings,
            ),
          ],
        ),
        const SizedBox(height: 24),
        DashboardSectionTitle(
          'Rekomendasi kost',
          actionLabel: 'Lihat semua',
          onAction: onExplore,
        ),
        const SizedBox(height: 10),
        DashboardGrid(
          minWidth: 260,
          maxColumns: 2,
          children: [
            PreviewPropertyCard(property: PreviewFixtures.properties[0]),
            PreviewPropertyCard(property: PreviewFixtures.properties[1]),
          ],
        ),
        const SizedBox(height: 16),
        PrimaryButton(text: 'Temukan kost lainnya', onPressed: onExplore),
      ],
    );
  }
}
