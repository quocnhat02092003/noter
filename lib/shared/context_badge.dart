import 'package:flutter/material.dart';

import '../app/design.dart';
import '../core/enums.dart';

/// A soft pill showing a task/note's life context (Cá nhân / Ngoài giờ / Công
/// ty), tinted with that context's accent color.
class ContextBadge extends StatelessWidget {
  const ContextBadge({super.key, required this.context, this.showIcon = true});

  final TaskContext context;
  final bool showIcon;

  @override
  Widget build(BuildContext c) {
    final color = context.color;
    final theme = Theme.of(c);
    final tint = theme.brightness == Brightness.dark
        ? Color.alphaBlend(
            color.withValues(alpha: 0.22),
            theme.colorScheme.surface,
          )
        : color.withValues(alpha: 0.12);
    return Container(
      padding: EdgeInsets.fromLTRB(showIcon ? 7 : 10, 4, 10, 4),
      decoration: BoxDecoration(color: tint, borderRadius: Radii.brPill),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon) ...[
            Icon(context.icon, size: 13, color: color),
            const Gap(4),
          ] else ...[
            Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ],
          Text(
            context.label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.brightness == Brightness.dark
                  ? theme.colorScheme.onSurface
                  : color.withValues(alpha: 0.95),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// A bare accent dot for very compact rows.
class ContextDot extends StatelessWidget {
  const ContextDot({super.key, required this.context, this.size = 9});

  final TaskContext context;
  final double size;

  @override
  Widget build(BuildContext c) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: context.color, shape: BoxShape.circle),
    );
  }
}
