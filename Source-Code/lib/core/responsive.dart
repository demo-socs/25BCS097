import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Shared responsive breakpoints and layout helpers.
abstract final class Responsive {
  static const double compactBreakpoint = 600;
  static const double mediumBreakpoint = 960;
  static const double maxContentWidth = 1120;

  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < compactBreakpoint;

  static bool isMedium(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= compactBreakpoint && width < mediumBreakpoint;
  }

  static bool isExpanded(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= mediumBreakpoint;

  static double horizontalPadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= mediumBreakpoint) return AppSpacing.xxxl;
    if (width >= compactBreakpoint) return AppSpacing.xxl;
    return AppSpacing.lg;
  }

  static int gridColumns(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= mediumBreakpoint) return 3;
    if (width >= compactBreakpoint) return 2;
    return 1;
  }
}

/// Centers content with a comfortable maximum width and responsive padding.
class ResponsiveContainer extends StatelessWidget {
  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = Responsive.maxContentWidth,
    this.verticalPadding = AppSpacing.xl,
  });

  final Widget child;
  final double maxWidth;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    final hPad = Responsive.horizontalPadding(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: verticalPadding),
          child: child,
        ),
      ),
    );
  }
}
