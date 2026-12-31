/// A dialog that springs out of a button and pours back into it.
library;

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'genie_effect.dart';
import 'panel_fx.dart';

/// Shows the dialog of [builder] with the player's genie animation, at the
/// player's speed. The dialog puts `boxKey` on its visible box; [anchorSlot]
/// names the [FxAnchor] it comes from. With the animations off it is a plain
/// [showDialog].
Future<void> showGenieDialog(
  BuildContext context, {
  required Widget Function(GlobalKey boxKey) builder,
  required FxSlot anchorSlot,
}) {
  final boxKey = GlobalKey();
  if (!PanelFx.animating) {
    return showDialog<void>(context: context, builder: (_) => builder(boxKey));
  }
  return Navigator.of(context, rootNavigator: true).push(
    _GenieRoute(
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      pageBuilder: (_, _, _) => builder(boxKey),
      transitionBuilder: (context, animation, _, child) => _GenieTransition(
        animation: animation,
        boxKey: boxKey,
        anchorSlot: anchorSlot,
        child: child,
      ),
    ),
  );
}

class _GenieRoute extends RawDialogRoute<void> {
  _GenieRoute({
    required super.pageBuilder,
    required super.transitionBuilder,
    required super.barrierLabel,
  }) : super(
         barrierColor: Colors.black54,
         transitionDuration: PanelFx.genieDuration(opening: true),
       );

  @override
  Duration get reverseTransitionDuration =>
      PanelFx.genieDuration(opening: false);
}

/// Swaps the dialog for a moving picture of it while the route animates.
class _GenieTransition extends StatefulWidget {
  const _GenieTransition({
    required this.animation,
    required this.boxKey,
    required this.anchorSlot,
    required this.child,
  });

  final Animation<double> animation;
  final GlobalKey boxKey;
  final FxSlot anchorSlot;
  final Widget child;

  @override
  State<_GenieTransition> createState() => _GenieTransitionState();
}

class _GenieTransitionState extends State<_GenieTransition> {
  final SnapshotController _snapshot = SnapshotController();
  late final _GeniePainter _painter = _GeniePainter(
    widget.animation,
    widget.boxKey,
    widget.anchorSlot,
  );

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_onStatus);
    _onStatus(widget.animation.status);
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    _snapshot.dispose();
    _painter.dispose();
    super.dispose();
  }

  // The dialog at rest is the real one, so that it can be typed into.
  void _onStatus(AnimationStatus status) =>
      _snapshot.allowSnapshotting = status.isAnimating;

  @override
  Widget build(BuildContext context) => SnapshotWidget(
    controller: _snapshot,
    painter: _painter,
    mode: SnapshotMode.permissive,
    child: widget.child,
  );
}

class _GeniePainter extends SnapshotPainter {
  _GeniePainter(this.animation, this.boxKey, this.anchorSlot) {
    animation.addListener(notifyListeners);
  }

  final Animation<double> animation;
  final GlobalKey boxKey;
  final FxSlot anchorSlot;

  @override
  void dispose() {
    animation.removeListener(notifyListeners);
    super.dispose();
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    Size size,
    PaintingContextCallback painter,
  ) => painter(context, offset);

  @override
  void paintSnapshot(
    PaintingContext context,
    Offset offset,
    Size size,
    ui.Image image,
    Size sourceSize,
    double pixelRatio,
  ) {
    final box = boxKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    // The page covers the window, so its places are the window's.
    final panel = box.localToGlobal(Offset.zero) & box.size;
    final opening = animation.status != AnimationStatus.reverse;
    context.canvas.save();
    context.canvas.translate(offset.dx, offset.dy);
    paintGenie(
      context.canvas,
      image,
      panel,
      _button(size),
      t: opening ? animation.value : 1 - animation.value,
      opening: opening,
      source: Rect.fromLTRB(
        panel.left * pixelRatio,
        panel.top * pixelRatio,
        panel.right * pixelRatio,
        panel.bottom * pixelRatio,
      ),
    );
    context.canvas.restore();
  }

  /// The button, or the bottom of the window while it is not on screen.
  Rect _button(Size window) {
    final anchor = PanelFx.anchorContext(anchorSlot);
    if (anchor != null &&
        anchor.mounted &&
        TickerMode.valuesOf(anchor).enabled) {
      final object = anchor.findRenderObject();
      if (object is RenderBox && object.hasSize) {
        return object.localToGlobal(Offset.zero) & object.size;
      }
    }
    return Rect.fromCenter(
      center: Offset(window.width / 2, window.height),
      width: 40,
      height: 4,
    );
  }

  @override
  bool shouldRepaint(_GeniePainter oldPainter) => true;
}
