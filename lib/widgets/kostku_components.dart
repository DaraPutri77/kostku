import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/constants/app_spacing.dart';

class KostKuCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;

  const KostKuCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = AppColors.surface,
    this.borderColor = AppColors.border,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      side: BorderSide(color: borderColor),
    ),
    child: Padding(padding: padding, child: child),
  );
}

enum StatusTone { success, warning, error, info, neutral, accent }

class KostKuBadge extends StatelessWidget {
  final String label;
  final StatusTone tone;
  const KostKuBadge({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      StatusTone.success => (
        AppColors.successContainer,
        AppColors.onSuccessContainer,
      ),
      StatusTone.warning => (
        AppColors.warningContainer,
        AppColors.onWarningContainer,
      ),
      StatusTone.error => (
        AppColors.errorContainer,
        AppColors.onErrorContainer,
      ),
      StatusTone.info => (AppColors.infoContainer, AppColors.onInfoContainer),
      StatusTone.accent => (
        AppColors.accentContainer,
        AppColors.onAccentContainer,
      ),
      StatusTone.neutral => (AppColors.surfaceVariant, AppColors.muted),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg),
        ),
      ),
    );
  }
}

class KostKuNotice extends StatelessWidget {
  final String message;
  final IconData icon;
  const KostKuNotice({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.infoContainer,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.onInfoContainer),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.onInfoContainer),
          ),
        ),
      ],
    ),
  );
}

Future<bool> showKostKuConfirmation(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(backgroundColor: AppColors.error)
                  : null,
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ) ??
      false;
}

class KostKuBrand extends StatelessWidget {
  final bool inverse;
  const KostKuBrand({super.key, this.inverse = false});

  @override
  Widget build(BuildContext context) {
    final fg = inverse ? AppColors.surface : AppColors.primary;
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: inverse ? AppColors.surface : AppColors.primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            Icons.home_work_rounded,
            color: inverse ? AppColors.primary : AppColors.surface,
            size: 29,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'KostKu',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: fg, fontWeight: FontWeight.w700),
              ),
              Text(
                'Temukan kost nyaman, booking lebih mudah.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: inverse ? AppColors.primaryContainer : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// A single scrollable, width-limited content area. No fixed form heights.
class KostKuFormPage extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const KostKuFormPage({super.key, required this.child, this.maxWidth = 480});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth >= 768 ? 32.0 : 16.0;
        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.all(padding),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        );
      },
    ),
  );
}
