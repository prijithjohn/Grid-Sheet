import 'package:flutter/material.dart';

/// Screen categories supported by Grid Sheet.
enum ScreenType { mobile, tablet, desktop }

/// Standard responsive breakpoints for Grid Sheet.
///
/// - Mobile: width < 600px (smartphones)
/// - Tablet: width 600px - 1023px (tablets, foldables)
/// - Desktop: width >= 1024px (laptops, desktop displays)
class ResponsiveBreakpoints {
  static const double mobileMax = 599.0;
  static const double tabletMax = 1023.0;
  static const double desktopMin = 1024.0;

  /// Returns the current [ScreenType] for the given [width].
  static ScreenType getScreenTypeFromWidth(double width) {
    if (width < 600) return ScreenType.mobile;
    if (width < 1024) return ScreenType.tablet;
    return ScreenType.desktop;
  }

  /// Returns the current [ScreenType] for the given [context].
  static ScreenType getScreenType(BuildContext context) {
    return getScreenTypeFromWidth(MediaQuery.sizeOf(context).width);
  }

  /// Whether current screen width is below 600px (phone).
  static bool isMobile(BuildContext context) =>
      getScreenType(context) == ScreenType.mobile;

  /// Whether current screen width is between 600px and 1023px (tablet).
  static bool isTablet(BuildContext context) =>
      getScreenType(context) == ScreenType.tablet;

  /// Whether current screen width is 1024px or above (desktop).
  static bool isDesktop(BuildContext context) =>
      getScreenType(context) == ScreenType.desktop;

  /// Whether device is in portrait orientation.
  static bool isPortrait(BuildContext context) =>
      MediaQuery.orientationOf(context) == Orientation.portrait;

  /// Whether device is in landscape orientation.
  static bool isLandscape(BuildContext context) =>
      MediaQuery.orientationOf(context) == Orientation.landscape;

  /// Returns whether touchscreen-friendly interactions should be prioritized.
  static bool isTouchPreferred(BuildContext context) =>
      getScreenType(context) != ScreenType.desktop;
}

/// Widget builder that adapts to the active [ScreenType].
class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({
    super.key,
    required this.mobile,
    this.tablet,
    required this.desktop,
  });

  final WidgetBuilder mobile;
  final WidgetBuilder? tablet;
  final WidgetBuilder desktop;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < 600) {
          return mobile(context);
        } else if (width < 1024) {
          return tablet != null ? tablet!(context) : mobile(context);
        } else {
          return desktop(context);
        }
      },
    );
  }
}
