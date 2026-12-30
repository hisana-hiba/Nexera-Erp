import 'package:flutter/material.dart';

/// Shared breakpoints and sizing helpers for phone, tablet, and desktop layouts.
class NexLayout {
  NexLayout._();

  static const compactWidth = 360.0;
  static const tabletWidth = 600.0;
  static const wideWidth = 900.0;
  static const contentMax = 720.0;
  static const wideContentMax = 960.0;

  static Size sizeOf(BuildContext context) => MediaQuery.sizeOf(context);

  static double widthOf(BuildContext context) => sizeOf(context).width;

  static double heightOf(BuildContext context) => sizeOf(context).height;

  static bool isCompact(BuildContext context) =>
      widthOf(context) < compactWidth;

  static bool isTablet(BuildContext context) => widthOf(context) >= tabletWidth;

  static bool isWide(BuildContext context) => widthOf(context) >= wideWidth;

  static double gutter(BuildContext context) => isCompact(context) ? 14 : 18;

  static EdgeInsets pagePadding(
    BuildContext context, {
    double top = 20,
    double bottom = 24,
  }) {
    final side = gutter(context);
    return EdgeInsets.fromLTRB(side, top, side, bottom);
  }

  static double maxContentWidth(BuildContext context) {
    if (isWide(context)) return wideContentMax;
    if (isTablet(context)) return contentMax;
    return double.infinity;
  }

  static int columnsFor(
    double width, {
    double minTile = 160,
    int min = 1,
    int max = 4,
  }) {
    final count = (width / minTile).floor();
    if (count < min) return min;
    if (count > max) return max;
    return count;
  }

  static double dialogWidth(BuildContext context, {double preferred = 420}) {
    final inset = isCompact(context) ? 24.0 : 40.0;
    final available = widthOf(context) - inset * 2;
    if (available <= 0) return preferred;
    return available < preferred ? available : preferred;
  }

  static double pillMaxWidth(BuildContext context) {
    final width = widthOf(context);
    final cap = width * 0.46;
    if (cap < 72) return 72;
    if (cap > 220) return 220;
    return cap;
  }
}

/// Centers page content and caps width on tablets and desktops.
class NexResponsiveBody extends StatelessWidget {
  const NexResponsiveBody({
    super.key,
    required this.child,
    this.maxWidth,
    this.expand = true,
  });

  final Widget child;
  final double? maxWidth;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cap = maxWidth ?? NexLayout.maxContentWidth(context);
        final width =
            constraints.maxWidth < cap ? constraints.maxWidth : cap;
        return Align(
          alignment: Alignment.topCenter,
          heightFactor: expand ? null : 1,
          child: SizedBox(
            width: width,
            height: expand && constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : null,
            child: child,
          ),
        );
      },
    );
  }
}

/// Builds a layout from the local constraints instead of the full screen size.
class NexLayoutBuilder extends StatelessWidget {
  const NexLayoutBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, BoxConstraints constraints)
      builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: builder);
  }
}
