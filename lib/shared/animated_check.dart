import 'package:flutter/material.dart';

import '../app/design.dart';

/// A round, tappable completion control that animates between an empty ring and
/// a filled accent circle with a check — softer and more satisfying than a stock
/// [Checkbox].
class AnimatedCheck extends StatelessWidget {
  const AnimatedCheck({
    super.key,
    required this.value,
    required this.onChanged,
    this.color,
    this.size = 24,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? theme.colorScheme.primary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: const EdgeInsets.all(Insets.xs),
        child: AnimatedContainer(
          duration: Motion.fast,
          curve: Motion.standard,
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: value ? accent : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: value ? accent : theme.colorScheme.outline,
              width: 2,
            ),
          ),
          child: AnimatedScale(
            duration: Motion.medium,
            curve: Curves.easeOutBack,
            scale: value ? 1 : 0,
            child: Icon(
              Icons.check_rounded,
              size: size * 0.66,
              color: theme.colorScheme.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
