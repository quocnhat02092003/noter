import 'package:flutter/material.dart';

import '../app/design.dart';

/// Friendly placeholder shown when a list has no items yet. Animates in gently
/// so an empty screen still feels intentional rather than broken.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.accent,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color? accent;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = accent ?? theme.colorScheme.primary;
    return Center(
      child: TweenAnimationBuilder<double>(
        duration: Motion.slow,
        curve: Motion.emphasized,
        tween: Tween(begin: 0, end: 1),
        builder: (context, t, child) => Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 16),
            child: child,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Insets.xxxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accentColor.withValues(alpha: 0.10),
                ),
                child: Icon(icon, size: 44, color: accentColor),
              ),
              const Gap(Insets.xl),
              Text(title, style: theme.textTheme.titleMedium),
              const Gap(Insets.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (action != null) ...[
                const Gap(Insets.xl),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
