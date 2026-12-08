import 'package:flutter/material.dart';

/// Screen-width breakpoints shared across responsive POS and catalog views.
abstract final class ResponsiveBreakpoints {
  static const double tabletWidth = 600;
  static const double wideTabletWidth = 900;
  static const double desktopWidth = 960;

  /// Returns 2 columns on phones, 3 on small tablets, and 4 on wide viewports.
  static int catalogGridColumns(double width) {
    if (width >= desktopWidth) return 4;
    if (width >= tabletWidth) return 3;
    return 2;
  }

  /// Returns 1 column on phones, 2 on tablets, and 3 on wide landscape screens.
  static int kasirGridColumns(double width) {
    if (width >= wideTabletWidth) return 3;
    if (width >= tabletWidth) return 2;
    return 1;
  }
}

/// Centers [child] within [maxWidth] using [LayoutBuilder] on wide screens.
class ResponsiveCenter extends StatelessWidget {
  const ResponsiveCenter({
    super.key,
    required this.maxWidth,
    this.padding = EdgeInsets.zero,
    required this.child,
  });

  final double maxWidth;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveMaxWidth = constraints.maxWidth > maxWidth
            ? maxWidth
            : double.infinity;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: effectiveMaxWidth),
            child: Padding(padding: padding, child: child),
          ),
        );
      },
    );
  }
}
