import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

/// Original KostKu character, independent of real listing photos.
class KostKuWelcomeBanner extends StatelessWidget {
  const KostKuWelcomeBanner({
    super.key,
    required this.title,
    required this.subtitle,
    this.contextLabel,
    this.showCharacter = true,
  });
  final String title, subtitle;
  final String? contextLabel;
  final bool showCharacter;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.primaryContainer,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 500;
        final veryNarrow = constraints.maxWidth < 260;
        final titleStyle = Theme.of(context).textTheme.headlineSmall?.copyWith(
          fontSize: narrow ? 22 : 29,
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
        );
        return Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: titleStyle),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.onSurface),
                  ),
                  if (contextLabel != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      contextLabel!,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ],
              ),
            ),
            if (showCharacter && !veryNarrow) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: narrow ? 115 : 205,
                height: narrow ? 104 : 132,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.96, end: 1),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOut,
                  builder: (context, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: Image.asset(
                    'assets/images/kostku_welcome_character.png',
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.home_work_outlined,
                      color: AppColors.primary,
                      size: 64,
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    ),
  );
}
