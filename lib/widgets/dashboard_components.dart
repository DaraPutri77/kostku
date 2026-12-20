import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../modules/workspace_preview/preview_fixtures.dart';
import 'kostku_components.dart';

class DashboardSectionTitle extends StatelessWidget {
  const DashboardSectionTitle(this.title, {super.key, this.actionLabel, this.onAction});
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
      if (actionLabel != null && onAction != null)
        TextButton(onPressed: onAction, child: Text(actionLabel!)),
    ],
  );
}

// Responsive equal-width cards without fixed text or card heights.
class DashboardGrid extends StatelessWidget {
  const DashboardGrid({
    super.key,
    required this.children,
    this.minWidth = 240,
    this.maxColumns = 3,
    this.gap = 12,
  });
  final List<Widget> children;
  final double minWidth;
  final int maxColumns;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = ((constraints.maxWidth + gap) / (minWidth + gap))
          .floor()
          .clamp(1, maxColumns)
          .toInt();
      final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final item in children) SizedBox(width: width, child: item),
        ],
      );
    },
  );
}

class DashboardMetric extends StatelessWidget {
  const DashboardMetric({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.tone = AppColors.primary,
    this.background = AppColors.primaryContainer,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color tone;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return KostKuCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: tone, size: 22),
          ),
          const SizedBox(height: 12),
          Text(value, style: text.headlineLarge?.copyWith(color: AppColors.primary)),
          const SizedBox(height: 4),
          Text(label, style: text.bodySmall?.copyWith(color: AppColors.muted)),
        ],
      ),
    );
  }
}

class PreviewPropertyCard extends StatelessWidget {
  const PreviewPropertyCard({super.key, required this.property, this.owner = false});
  final PreviewProperty property;
  final bool owner;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return KostKuCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: Image.asset(
              property.image,
              fit: BoxFit.cover,
              width: double.infinity,
              semanticLabel: 'Ilustrasi ${property.name}',
              errorBuilder: (_, _, _) => const ColoredBox(
                color: AppColors.primaryContainer,
                child: Center(child: Icon(Icons.home_work_outlined, size: 48, color: AppColors.primary)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    KostKuBadge(label: property.type, tone: StatusTone.success),
                    const KostKuBadge(label: 'Data contoh'),
                  ],
                ),
                const SizedBox(height: 10),
                Text(property.name, style: text.titleMedium),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, color: AppColors.muted, size: 16),
                    const SizedBox(width: 4),
                    Expanded(child: Text(property.district, style: text.bodySmall?.copyWith(color: AppColors.muted))),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final facility in property.facilities) KostKuBadge(label: facility),
                  ],
                ),
                const SizedBox(height: 12),
                Text.rich(
                  TextSpan(
                    text: property.priceLabel,
                    style: text.titleMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                    children: [TextSpan(text: ' /bulan', style: text.bodySmall?.copyWith(color: AppColors.muted))],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  owner ? '${property.freeRooms} dari ${property.totalRooms} kamar tersedia' : '${property.freeRooms} kamar tersedia',
                  style: text.bodySmall?.copyWith(color: AppColors.success),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardActionTile extends StatelessWidget {
  const DashboardActionTile({
    super.key,
    required this.label,
    required this.description,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final String description;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: AppColors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(description, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    ),
  );
}
