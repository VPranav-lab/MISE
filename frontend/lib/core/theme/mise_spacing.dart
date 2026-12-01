import 'package:material_ui/material_ui.dart';

/// Spacing scale from the handover: 4, 8, 12, 16, 24, 32 px.
abstract final class MiseSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Horizontal screen margin measured on the D2 frames (402 px wide,
  /// 350 px content). Use with SafeArea; it is a proportion, not a fixed layout.
  static const screenHorizontal = 26.0;
}

/// Corner radii from the handover: 8, 12, 16, 24 px.
abstract final class MiseRadius {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;

  static const smAll = BorderRadius.all(Radius.circular(sm));
  static const mdAll = BorderRadius.all(Radius.circular(md));
  static const lgAll = BorderRadius.all(Radius.circular(lg));
  static const xlAll = BorderRadius.all(Radius.circular(xl));
}

/// Minimum size of anything tappable (Material accessibility guideline).
const double kMiseMinTouchTarget = 48;
