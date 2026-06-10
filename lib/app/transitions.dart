import 'package:flutter/material.dart';

import 'design.dart';

/// A shared-axis (horizontal) page transition: the incoming page fades in while
/// gliding a few percent from the trailing edge, and the page it covers fades
/// out while easing the other way. Calm, directional, and reversible on pop.
///
/// Wired into [ThemeData.pageTransitionsTheme] so every `Navigator.push` —
/// opening a note, the search screen, an editor — animates consistently with no
/// per-call-site changes.
class SharedAxisPageTransitionsBuilder extends PageTransitionsBuilder {
  const SharedAxisPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _SharedAxisTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

class _SharedAxisTransition extends StatelessWidget {
  const _SharedAxisTransition({
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enter = CurvedAnimation(parent: animation, curve: Motion.emphasized);
    final leave =
        CurvedAnimation(parent: secondaryAnimation, curve: Motion.emphasized);

    final slideIn = Tween<Offset>(
      begin: const Offset(0.06, 0),
      end: Offset.zero,
    ).animate(enter);
    final slideOut = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.04, 0),
    ).animate(leave);
    final fadeOut = Tween<double>(begin: 1, end: 0).animate(leave);

    return SlideTransition(
      position: slideOut,
      child: FadeTransition(
        opacity: fadeOut,
        child: SlideTransition(
          position: slideIn,
          child: FadeTransition(opacity: enter, child: child),
        ),
      ),
    );
  }
}

/// A fade-through (cross-fade + gentle scale) used for in-place content swaps
/// such as switching bottom-nav tabs. Outgoing content settles back slightly as
/// the incoming content rises to meet it.
class FadeThroughSwitcher extends StatelessWidget {
  const FadeThroughSwitcher({
    super.key,
    required this.child,
    this.duration = Motion.medium,
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Motion.emphasized,
      switchOutCurve: Motion.emphasized,
      transitionBuilder: (child, animation) {
        final scale = Tween<double>(begin: 0.97, end: 1).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: scale, child: child),
        );
      },
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        children: [
          ...previousChildren,
          ?currentChild,
        ],
      ),
      child: child,
    );
  }
}
