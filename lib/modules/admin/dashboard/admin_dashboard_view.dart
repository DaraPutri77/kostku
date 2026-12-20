import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../widgets/dashboard_components.dart';
import '../../../widgets/kostku_components.dart';
import '../../workspace_preview/preview_fixtures.dart';

class AdminDashboardView extends StatelessWidget {
  const AdminDashboardView({super.key, required this.onUsers, required this.onProperties, required this.onBookings});
  final VoidCallback onUsers;
  final VoidCallback onProperties;
  final VoidCallback onBookings;

  static const _tones = {
    'Menunggu': AppColors.warning,
    'Disetujui': AppColors.secondary,
    'Selesai': AppColors.primary,
    'Ditolak': AppColors.error,
    'Dibatalkan': AppColors.outline,
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = PreviewFixtures.bookingCounts.values.fold<int>(0, (sum, count) => sum + count);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Dashboard Admin', style: text.headlineLarge),
        const SizedBox(height: 6),
        Text('Ringkasan platform (data simulasi read-only).', style: text.bodyMedium?.copyWith(color: AppColors.muted)),
        const SizedBox(height: 20),
        DashboardGrid(
          minWidth: 132,
          maxColumns: 4,
          children: [
            const DashboardMetric(label: 'Penyewa contoh', value: '12', icon: Icons.people_outline),
            const DashboardMetric(label: 'Pemilik contoh', value: '3', icon: Icons.business_outlined),
            DashboardMetric(label: 'Kost contoh', value: '${PreviewFixtures.properties.length}', icon: Icons.apartment_outlined),
            DashboardMetric(label: 'Booking contoh', value: '$total', icon: Icons.receipt_long_outlined),
          ],
        ),
        const SizedBox(height: 20),
        KostKuCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Distribusi status booking', style: text.titleMedium),
              const SizedBox(height: 4),
              Text('$total booking simulasi', style: text.bodySmall?.copyWith(color: AppColors.muted)),
              const SizedBox(height: 18),
              for (final entry in PreviewFixtures.bookingCounts.entries) ...[
                Row(
                  children: [
                    Expanded(child: Text(entry.key, style: text.bodyMedium)),
                    Text('${entry.value}', style: text.titleSmall),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: total == 0 ? 0 : entry.value / total,
                  color: _tones[entry.key] ?? AppColors.primary,
                  backgroundColor: AppColors.surfaceVariant,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 14),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        const DashboardSectionTitle('Pemantauan'),
        const SizedBox(height: 12),
        DashboardGrid(
          minWidth: 240,
          children: [
            DashboardActionTile(label: 'Pengguna', description: 'Lihat manajemen akun', icon: Icons.people_outline, onTap: onUsers),
            DashboardActionTile(label: 'Kost', description: 'Lihat manajemen listing', icon: Icons.apartment_outlined, onTap: onProperties),
            DashboardActionTile(label: 'Booking', description: 'Pantau status pesanan', icon: Icons.receipt_long_outlined, onTap: onBookings),
          ],
        ),
        const SizedBox(height: 20),
        const KostKuNotice(message: 'Tidak ada tindakan moderasi atau akses akun nyata di preview. Otorisasi Admin menunggu backend.'),
      ],
    );
  }
}
