import 'package:flutter/widgets.dart';

/// Persisted-settings key for the "Horizontal navigation bar" Appearance
/// setting. Stored as a `bool`; **unset means off** (`false`), the long-standing
/// layout — a vertical navigation rail down the left.
///
/// Only a desktop window at least `AppBreakpoints.rail` wide reads it: below
/// that width the bottom bar already spans the window, and the setting is
/// neither offered nor honoured on a phone or tablet.
const String kHorizontalTopNavKey = 'horizontal_top_nav';

/// Persisted-settings key for the "Navigation bar size" Appearance setting,
/// which sizes the horizontal navigation bar's tabs. Stored as a
/// [TopNavSize.name]; **unset, or a value this build does not know, means
/// [TopNavSize.full]**, the scale of the navigation rail.
const String kHorizontalTopNavSizeKey = 'horizontal_top_nav_size';

/// How large the horizontal navigation bar draws its tabs.
enum TopNavSize {
  /// A small icon beside its label: the densest bar.
  compact,

  /// A full-size icon beside its label.
  medium,

  /// The navigation rail's scale: the icon in a full-size pill with its label
  /// underneath. The default.
  full;

  /// The size stored as [name], or [full] when [value] is not one (unset, or
  /// written by a build with sizes this one does not have).
  static TopNavSize decode(Object? value) {
    for (final size in values) {
      if (size.name == value) return size;
    }
    return full;
  }
}

/// Whether [platform] is a desktop with a window whose chrome this setting can
/// rearrange.
///
/// The check is deliberately a plain function over a [TargetPlatform] rather
/// than `Platform.is…`: the value comes from the ambient theme, so a test can
/// override the target platform like the rest of the UI does.
bool isDesktopNavPlatform(TargetPlatform platform) => switch (platform) {
  TargetPlatform.windows ||
  TargetPlatform.macOS ||
  TargetPlatform.linux => true,
  TargetPlatform.android ||
  TargetPlatform.iOS ||
  TargetPlatform.fuchsia => false,
};

/// Exposes the "Horizontal navigation bar" Appearance setting as a live
/// [ValueNotifier] to the widget tree.
///
/// When `true`, a wide desktop window lays its main destinations out in a bar
/// across the top instead of the left rail. When `false` — the default — the
/// rail is unchanged. Descendants that call [HorizontalTopNavScope.of] rebuild
/// automatically when the setting changes (live update), so flipping it in
/// Settings rearranges the shell immediately.
///
/// Use [HorizontalTopNavScope.notifierOf] when you need to *change* the setting
/// (e.g. from the settings screen).
class HorizontalTopNavScope extends InheritedNotifier<ValueNotifier<bool>> {
  const HorizontalTopNavScope({
    super.key,
    required ValueNotifier<bool> notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// Whether a wide desktop layout should put its navigation across the top.
  /// Registers a rebuild dependency so the caller rebuilds whenever the setting
  /// changes.
  ///
  /// Returns `false` (the rail default) when there is no
  /// [HorizontalTopNavScope] ancestor, so callers — and tests that don't wire
  /// the scope — get the product default.
  static bool of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<HorizontalTopNavScope>();
    return scope?.notifier?.value ?? false;
  }

  /// Returns the underlying notifier so callers can change the setting. Does
  /// *not* register a rebuild dependency — for read-and-mutate use only.
  static ValueNotifier<bool> notifierOf(BuildContext context) {
    final scope = context
        .getInheritedWidgetOfExactType<HorizontalTopNavScope>();
    if (scope == null) {
      throw FlutterError(
        'HorizontalTopNavScope.notifierOf() called with a context that has '
        'no HorizontalTopNavScope ancestor.',
      );
    }
    return scope.notifier!;
  }
}

/// Exposes the "Navigation bar size" Appearance setting as a live
/// [ValueNotifier] to the widget tree. Read by the horizontal navigation bar
/// only; the rail and the bottom bar keep their own sizes.
class TopNavSizeScope extends InheritedNotifier<ValueNotifier<TopNavSize>> {
  const TopNavSizeScope({
    super.key,
    required ValueNotifier<TopNavSize> notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// The bar's tab size, registering a rebuild dependency. [TopNavSize.full]
  /// (the default) when there is no [TopNavSizeScope] ancestor.
  static TopNavSize of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<TopNavSizeScope>();
    return scope?.notifier?.value ?? TopNavSize.full;
  }

  /// Returns the underlying notifier so callers can change the setting. Does
  /// *not* register a rebuild dependency — for read-and-mutate use only.
  static ValueNotifier<TopNavSize> notifierOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<TopNavSizeScope>();
    if (scope == null) {
      throw FlutterError(
        'TopNavSizeScope.notifierOf() called with a context that has no '
        'TopNavSizeScope ancestor.',
      );
    }
    return scope.notifier!;
  }
}
