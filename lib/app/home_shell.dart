import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/notes/notes_screen.dart';
import '../features/tasks/task_editor_sheet.dart';
import '../features/tasks/tasks_screen.dart';
import '../features/tasks/today_screen.dart';
import '../features/user/user_screen.dart';
import 'design.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  static const _pages = [
    TodayScreen(),
    TasksScreen(),
    NotesScreen(),
    AccountScreen(),
  ];
  static const _destinations = [
    _NavDestination(
      icon: Icons.wb_sunny_outlined,
      selectedIcon: Icons.wb_sunny_rounded,
      label: 'Hôm nay',
    ),
    _NavDestination(
      icon: Icons.checklist_outlined,
      selectedIcon: Icons.checklist_rounded,
      label: 'Việc',
    ),
    _NavDestination(
      icon: Icons.note_alt_outlined,
      selectedIcon: Icons.note_alt_rounded,
      label: 'Ghi chú',
    ),
    _NavDestination(
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      label: 'Tài khoản',
    ),
  ];

  void _select(int i) {
    if (i == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = i);
  }

  void _onFab() {
    if (_index == 2) {
      showCreateNoteSheet(context, ref);
    } else {
      showTaskEditor(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onNotes = _index == 2;
    // The account tab has no quick-create action, so the FAB is hidden there.
    final showFab = _index != 3;

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          for (var i = 0; i < _pages.length; i++)
            _TabView(active: i == _index, child: _pages[i]),
        ],
      ),
      floatingActionButton: showFab
          ? FloatingActionButton(
              onPressed: _onFab,
              tooltip: onNotes ? 'Ghi chú mới' : 'Công việc mới',
              child: AnimatedSwitcher(
                duration: Motion.medium,
                switchInCurve: Motion.emphasized,
                transitionBuilder: (child, anim) => ScaleTransition(
                  scale: anim,
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: Icon(
                  onNotes ? Icons.add_rounded : Icons.add_task_rounded,
                  key: ValueKey(onNotes),
                ),
              ),
            )
          : null,
      bottomNavigationBar: _BottomNavBar(
        currentIndex: _index,
        destinations: _destinations,
        onSelected: _select,
      ),
    );
  }
}

class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({
    required this.currentIndex,
    required this.destinations,
    required this.onSelected,
  });

  final int currentIndex;
  final List<_NavDestination> destinations;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: ClipRRect(
        borderRadius: Radii.brXl,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow.withValues(
                alpha: isDark ? 0.82 : 0.9,
              ),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.48),
              ),
              borderRadius: Radii.brXl,
              boxShadow: Shadows.card(theme.brightness),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Insets.xs,
                vertical: Insets.sm,
              ),
              child: SizedBox(
                height: 72,
                child: Row(
                  children: [
                    for (var i = 0; i < destinations.length; i++)
                      Expanded(
                        child: _BottomNavItem(
                          destination: destinations[i],
                          selected: i == currentIndex,
                          onTap: () => onSelected(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final foreground = selected
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Insets.xxs),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: Radii.brLg,
            child: AnimatedContainer(
              duration: Motion.medium,
              curve: Motion.emphasized,
              padding: const EdgeInsets.symmetric(
                horizontal: Insets.sm,
                vertical: Insets.sm,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? colorScheme.primary.withValues(alpha: 0.14)
                    : Colors.transparent,
                borderRadius: Radii.brLg,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    duration: Motion.fast,
                    curve: Motion.standard,
                    scale: selected ? 1.08 : 1,
                    child: Icon(
                      selected ? destination.selectedIcon : destination.icon,
                      color: foreground,
                      size: 24,
                    ),
                  ),
                  const Gap(Insets.xs),
                  AnimatedDefaultTextStyle(
                    duration: Motion.fast,
                    curve: Motion.standard,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium!.copyWith(
                      color: foreground,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                    child: Text(destination.label),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavDestination {
  const _NavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// One bottom-nav tab kept alive in the tree so its scroll position and state
/// survive switches, while cross-fading + easing in when it becomes active.
class _TabView extends StatelessWidget {
  const _TabView({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !active,
      child: AnimatedScale(
        duration: Motion.medium,
        curve: Motion.emphasized,
        scale: active ? 1 : 0.98,
        child: AnimatedOpacity(
          duration: Motion.medium,
          curve: Motion.emphasized,
          opacity: active ? 1 : 0,
          child: TickerMode(enabled: active, child: child),
        ),
      ),
    );
  }
}
