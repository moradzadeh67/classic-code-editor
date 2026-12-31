/// Where a panel goes when it closes.
library;

import 'dart:ui' show Offset, Rect;

/// The side of its place a panel retreats to; it comes back from there.
enum FxSide {
  left,
  top,
  right,
  bottom;

  bool get horizontal => this == left || this == right;

  /// The middle of this side of [rect].
  Offset pointOf(Rect rect) => switch (this) {
    left => rect.centerLeft,
    top => rect.topCenter,
    right => rect.centerRight,
    bottom => rect.bottomCenter,
  };

  /// What is left of [rect] when [fraction] of it remains against this side.
  Rect keep(Rect rect, double fraction) => switch (this) {
    left => Rect.fromLTWH(
      rect.left,
      rect.top,
      rect.width * fraction,
      rect.height,
    ),
    top => Rect.fromLTWH(
      rect.left,
      rect.top,
      rect.width,
      rect.height * fraction,
    ),
    right => Rect.fromLTRB(
      rect.right - rect.width * fraction,
      rect.top,
      rect.right,
      rect.bottom,
    ),
    bottom => Rect.fromLTRB(
      rect.left,
      rect.bottom - rect.height * fraction,
      rect.right,
      rect.bottom,
    ),
  };
}
