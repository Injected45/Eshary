import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Top padding for scrollable content. Behind a transparent [AppBar]
/// (`extendBodyBehindAppBar`) the Scaffold already puts the status bar AND
/// the app bar into `MediaQuery.padding.top`, so this is that plus a gap: the
/// first line always starts fully visible under the app bar, on every phone.
double contentTopPadding(BuildContext context, {double gap = 16}) =>
    MediaQuery.paddingOf(context).top + gap;

/// Bottom padding for scrollable content: the phone's own bottom inset (and,
/// with `extendBody`, the floating bottom bar) plus a gap, so the last line is
/// never hidden behind the navigation bar or the system buttons.
double contentBottomPadding(BuildContext context, {double gap = 24}) =>
    MediaQuery.paddingOf(context).bottom + gap;

/// Frosted-glass surface — backdrop blur + translucent fill + hairline border.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.radius = 20,
    this.blur = 18,
    Color? fill,
    Color? border,
  })  : _fill = fill,
        _border = border;

  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final double radius;
  final double blur;
  // the defaults follow the light / dark mode
  final Color? _fill;
  final Color? _border;
  Color get fill => _fill ?? AppColors.glassFill;
  Color get border => _border ?? AppColors.glassBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        // a deep shadow on black; a soft lift on the light field
        boxShadow: [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: AppColors.isLight ? 12 : 24,
            offset: Offset(0, AppColors.isLight ? 4 : 12),
          ),
        ],
      ),
      // No backdrop blur: over the still, soft background it looked the
      // same, and every card re-blurred its backdrop on every scrolled frame
      // (slow on modest phones). [blur] is kept for the callers.
      child: Container(
        decoration: BoxDecoration(
          // dark: glass fading out; light: a plain white card
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              fill,
              AppColors.isLight ? fill : fill.withValues(alpha: 0.04),
            ],
          ),
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(radius),
        ),
        padding: padding,
        child: child,
      ),
    );
  }
}

/// The veil over the sign-in screens' photo: black in the dark mode (white
/// text on it), a near-opaque white in the light one (dark text on it, the
/// photo still showing through).
List<Color> photoVeil() => AppColors.isLight
    ? [
        Colors.white.withValues(alpha: 0.80),
        Colors.white.withValues(alpha: 0.93),
      ]
    : [
        Colors.black.withValues(alpha: 0.55),
        Colors.black.withValues(alpha: 0.75),
      ];

/// Subtle "section" container without the card chrome — flatter glass.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.radius = 14,
    this.blur = 12,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final double blur;

  @override
  Widget build(BuildContext context) {
    // no backdrop blur (see GlassCard)
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.glassFill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: child,
    );
  }
}

/// Shows a dialog with a slide-up + scale + fade entrance, matching the
/// dark glass aesthetic. Dismiss by tapping the dim backdrop or via the
/// dialog's own close button.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, __, ___) => builder(context),
    transitionBuilder: (_, animation, __, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.12),
        end: Offset.zero,
      ).animate(curved);
      final scale = Tween<double>(begin: 0.94, end: 1.0).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: slide,
          child: ScaleTransition(scale: scale, child: child),
        ),
      );
    },
  );
}

/// AppBar that lets the liquid background show through, with a faint glass blur.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
  });

  final Widget title;
  final List<Widget>? actions;

  /// Replaces the automatic back arrow (which only appears when there is a
  /// screen to go back to).
  final Widget? leading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: AppBar(
          title: title,
          actions: actions,
          leading: leading,
          backgroundColor: AppColors.bgDeep.withValues(alpha: 0.35),
          elevation: 0,
        ),
      ),
    );
  }
}
