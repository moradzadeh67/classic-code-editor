/// Open / close animations of the panels, drawn on a picture of the panel.
///
/// The layout changes once, at once; only a snapshot moves on top of it. So
/// nothing is laid out per frame and the real widgets (their state, focus and
/// scroll positions) are never touched by an animation.
library;

import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import '../debugger/live_values_controller.dart';
import '../player/player_view.dart';
import 'crt_effect.dart';
import 'eraser_effect.dart';
import 'flicker_effect.dart';
import 'fold_effect.dart';
import 'fx_side.dart';
import 'genie_effect.dart';
import 'scroll_effect.dart';
import 'zoom_effect.dart';

/// The panels that can animate.
enum FxSlot {
  explorer,
  console,
  liveDocked,
  liveFloating,
  playerPanel,
  visualizer,

  /// Only its button is marked: the window is a dialog, see `showGenieDialog`.
  baseConverter,
}

/// The kinds of animation.
enum FxKind {
  /// A tube switched off and on.
  crt,

  /// Poured into the button that opens the panel, and springing out of it.
  genie,

  /// Dissolving in blocks behind a flying outline.
  zoom,

  /// Paper folding up inside a pencil line.
  fold,

  /// Wiped away by a board eraser.
  eraser,

  /// A neon sign going out.
  flicker,

  /// A scroll rolling up.
  scroll,
}

/// The animation [slot] gets in [theme].
FxKind fxKindFor(FxSlot slot, ThemeType theme) => switch (slot) {
  FxSlot.playerPanel ||
  FxSlot.visualizer ||
  FxSlot.baseConverter => FxKind.genie,
  _ => switch (theme) {
    ThemeType.vc6 ||
    ThemeType.delphi ||
    ThemeType.vb6 ||
    ThemeType.turboPascal => FxKind.crt,
    ThemeType.sketchbook => FxKind.zoom,
    ThemeType.handDrawn => FxKind.fold,
    ThemeType.neonConcrete => FxKind.eraser,
    ThemeType.chalkboard => FxKind.flicker,
    ThemeType.quest => FxKind.scroll,
  },
};

/// The side [slot] retreats to when it closes.
FxSide _sideOf(FxSlot slot) => switch (slot) {
  FxSlot.explorer => FxSide.left,
  FxSlot.console => FxSide.bottom,
  FxSlot.liveDocked => FxSide.right,
  FxSlot.liveFloating ||
  FxSlot.playerPanel ||
  FxSlot.visualizer ||
  FxSlot.baseConverter => FxSide.top,
};

/// The entry point for the widgets that take part in the animations.
abstract final class PanelFx {
  /// Off under `flutter test`, so that the suite sees panels change at once;
  /// the tests of the animations switch it on.
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');

  /// Whether anything should animate at all.
  static bool get animating =>
      enabled &&
      !WidgetsBinding
          .instance
          .platformDispatcher
          .accessibilityFeatures
          .disableAnimations;

  /// The speed of the genie animations.
  static Duration genieDuration({required bool opening}) =>
      Duration(milliseconds: opening ? 1350 : 1140);

  /// The button marked for [slot] by an [FxAnchor].
  static BuildContext? anchorContext(FxSlot slot) => _anchors[slot];

  static _PanelFxLayerState? _layer;
  static final Map<FxSlot, _FxTargetState> _targets =
      <FxSlot, _FxTargetState>{};
  static final Map<FxSlot, BuildContext> _anchors = <FxSlot, BuildContext>{};

  /// Call right **before** a state change that may show or hide a panel: the
  /// panels on screen are photographed now and compared after the next frame.
  static void watch() => _layer?._watch();

  /// Animations running at the moment.
  @visibleForTesting
  static Map<FxSlot, bool> get running => {
    for (final entry in (_layer?._runs ?? const <FxSlot, _FxRun>{}).entries)
      entry.key: entry.value.opening,
  };
}

/// Marks a panel that can animate.
class FxTarget extends StatefulWidget {
  const FxTarget({
    super.key,
    required this.slot,
    this.visible = true,
    required this.child,
  });

  final FxSlot slot;

  /// False while the panel stays in the tree but is not shown.
  final bool visible;
  final Widget child;

  @override
  State<FxTarget> createState() => _FxTargetState();
}

class _FxTargetState extends State<FxTarget> {
  final GlobalKey _boundary = GlobalKey();

  @override
  void initState() {
    super.initState();
    PanelFx._targets[widget.slot] = this;
  }

  @override
  void didUpdateWidget(covariant FxTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    PanelFx._targets[widget.slot] = this;
  }

  @override
  void dispose() {
    if (identical(PanelFx._targets[widget.slot], this)) {
      PanelFx._targets.remove(widget.slot);
    }
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  _RenderFxBoundary? get renderBoundary {
    if (!mounted || !widget.visible) return null;
    final object = _boundary.currentContext?.findRenderObject();
    if (object is! _RenderFxBoundary) return null;
    if (!object.attached || !object.hasSize || object.size.isEmpty) return null;
    return object;
  }

  @override
  Widget build(BuildContext context) {
    final hidden = PanelFx._layer?._hides(widget.slot) ?? false;
    // Not 0: a fully transparent child is not painted, and then there is no
    // picture to take of the panel that is opening.
    return Opacity(
      opacity: hidden ? 0.004 : 1,
      child: _FxBoundary(key: _boundary, child: widget.child),
    );
  }
}

/// A repaint boundary that can hand out its last painted picture.
class _FxBoundary extends SingleChildRenderObjectWidget {
  const _FxBoundary({super.key, super.child});

  @override
  _RenderFxBoundary createRenderObject(BuildContext context) =>
      _RenderFxBoundary();
}

class _RenderFxBoundary extends RenderProxyBox {
  @override
  bool get isRepaintBoundary => true;

  /// The panel as it was painted last, or null if it never was.
  ///
  /// Not `RenderRepaintBoundary.toImageSync`, which refuses a panel that is
  /// waiting to be repainted: the button that was just clicked inside it is
  /// enough for that, and the picture from before the click is the one wanted.
  ui.Image? capture(double pixelRatio) {
    final painted = layer;
    if (painted is! OffsetLayer) return null;
    return painted.toImageSync(Offset.zero & size, pixelRatio: pixelRatio);
  }
}

/// Marks the button a genie panel pours into.
class FxAnchor extends StatefulWidget {
  const FxAnchor({super.key, required this.slot, required this.child});

  final FxSlot slot;
  final Widget child;

  @override
  State<FxAnchor> createState() => _FxAnchorState();
}

class _FxAnchorState extends State<FxAnchor> {
  @override
  void initState() {
    super.initState();
    PanelFx._anchors[widget.slot] = context;
  }

  @override
  void dispose() {
    if (identical(PanelFx._anchors[widget.slot], context)) {
      PanelFx._anchors.remove(widget.slot);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A panel's picture and where it was, in the layer's coordinates.
class _FxShot {
  _FxShot(this.image, this.rect);

  final ui.Image image;
  final Rect rect;
}

class _FxRun {
  _FxRun({
    required this.side,
    required this.kind,
    required this.opening,
    required this.shot,
    required this.anchor,
    required this.controller,
  });

  final FxSide side;
  final FxKind kind;
  final bool opening;
  final _FxShot shot;
  final Rect anchor;
  final AnimationController controller;

  void dispose() {
    controller.dispose();
    shot.image.dispose();
  }
}

/// The layer above the IDE that draws the running animations. It never takes
/// clicks or the focus.
class PanelFxLayer extends StatefulWidget {
  const PanelFxLayer({
    super.key,
    required this.liveValues,
    required this.child,
  });

  final LiveValuesController liveValues;
  final Widget child;

  @override
  State<PanelFxLayer> createState() => _PanelFxLayerState();
}

class _PanelFxLayerState extends State<PanelFxLayer>
    with TickerProviderStateMixin {
  final PlayerViewController _player = PlayerViewController.instance;
  final Map<FxSlot, _FxRun> _runs = <FxSlot, _FxRun>{};
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);

  /// The pictures of the panels as they were before the pending change, or
  /// null when no change is pending. A panel without one was not on screen.
  Map<FxSlot, _FxShot?>? _before;

  // What was open at the last notification. Read in initState: by the first
  // notification the state has already changed.
  bool _liveOpen = false;
  bool _panelOpen = false;
  bool _visualizerOpen = false;

  @override
  void initState() {
    super.initState();
    PanelFx._layer = this;
    _liveOpen = widget.liveValues.isOpen;
    _panelOpen = _player.panelOpen;
    _visualizerOpen = _player.place != VisualizerPlace.closed;
    widget.liveValues.addListener(_onLiveValues);
    _player.addListener(_onPlayer);
  }

  @override
  void dispose() {
    widget.liveValues.removeListener(_onLiveValues);
    _player.removeListener(_onPlayer);
    for (final run in _runs.values) {
      run.dispose();
    }
    _runs.clear();
    _disposeShots(_before);
    _before = null;
    _repaint.dispose();
    if (identical(PanelFx._layer, this)) PanelFx._layer = null;
    super.dispose();
  }

  // The controllers notify before anything is rebuilt, so the panels are
  // still as they were.
  void _onLiveValues() {
    if (widget.liveValues.isOpen == _liveOpen) return;
    _liveOpen = widget.liveValues.isOpen;
    _watch();
  }

  void _onPlayer() {
    final panel = _player.panelOpen;
    final visualizer = _player.place != VisualizerPlace.closed;
    if (panel == _panelOpen && visualizer == _visualizerOpen) return;
    _panelOpen = panel;
    _visualizerOpen = visualizer;
    _watch();
  }

  bool _hides(FxSlot slot) {
    if (_runs[slot]?.opening ?? false) return true;
    final before = _before;
    if (before == null || before.containsKey(slot)) return false;
    // The docked pane is part of the Console's picture when both are opening.
    return !(slot == FxSlot.liveDocked && !before.containsKey(FxSlot.console));
  }

  void _watch() {
    // The first picture of a frame is the one from before the whole change.
    if (!PanelFx.animating || _before != null) return;
    _before = <FxSlot, _FxShot?>{
      for (final entry in PanelFx._targets.entries)
        if (entry.value.renderBoundary != null)
          entry.key: _capture(entry.value),
    };
    for (final target in PanelFx._targets.values) {
      target.refresh();
    }
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _compare())
      ..scheduleFrame();
  }

  void _compare() {
    final before = _before;
    if (!mounted || before == null) return;
    _before = null;
    final theme = ThemeService.instance.currentTheme;
    final consoleChanged =
        before.containsKey(FxSlot.console) !=
        (PanelFx._targets[FxSlot.console]?.renderBoundary != null);
    for (final slot in FxSlot.values) {
      final target = PanelFx._targets[slot];
      final visible = target?.renderBoundary != null;
      final wasVisible = before.containsKey(slot);
      if (visible == wasVisible) continue;
      _end(slot);
      final kind = fxKindFor(slot, theme);
      // The Console's own animation already carries its docked pane.
      if (slot == FxSlot.liveDocked && consoleChanged) {
        continue;
      }
      final shot = visible ? _capture(target!) : before.remove(slot);
      if (shot != null) _start(slot, kind, opening: visible, shot: shot);
    }
    _disposeShots(before);
    for (final target in PanelFx._targets.values) {
      target.refresh();
    }
    _repaint.value++;
  }

  _FxShot? _capture(_FxTargetState target) {
    final boundary = target.renderBoundary;
    final box = context.findRenderObject();
    if (boundary == null || box is! RenderBox) return null;
    final image = boundary.capture(View.of(context).devicePixelRatio);
    if (image == null) return null;
    return _FxShot(image, _rectOf(boundary, box));
  }

  static Rect _rectOf(RenderBox object, RenderBox layer) =>
      MatrixUtils.transformRect(
        object.getTransformTo(layer),
        Offset.zero & object.size,
      );

  Rect _anchorFor(FxSlot slot, Rect panel) {
    final box = context.findRenderObject();
    final anchor = PanelFx._anchors[slot];
    final object = anchor != null && anchor.mounted
        ? anchor.findRenderObject()
        : null;
    if (box is RenderBox && object is RenderBox && object.hasSize) {
      return _rectOf(object, box);
    }
    // Without its button the panel pours into the middle of its top edge.
    return Rect.fromCenter(center: panel.topCenter, width: 20, height: 4);
  }

  void _start(
    FxSlot slot,
    FxKind kind, {
    required bool opening,
    required _FxShot shot,
  }) {
    final controller = AnimationController(
      vsync: this,
      duration: switch (kind) {
        FxKind.genie => PanelFx.genieDuration(opening: opening),
        // The eraser has a long way to go, most of all in the tall explorer.
        FxKind.eraser when slot == FxSlot.explorer => Duration(
          milliseconds: opening ? 2960 : 2500,
        ),
        FxKind.eraser => Duration(milliseconds: opening ? 2340 : 1980),
        _ => Duration(milliseconds: opening ? 1250 : 1060),
      },
    );
    final run = _FxRun(
      side: _sideOf(slot),
      kind: kind,
      opening: opening,
      shot: shot,
      anchor: kind == FxKind.genie ? _anchorFor(slot, shot.rect) : shot.rect,
      controller: controller,
    );
    _runs[slot] = run;
    controller.addListener(() => _repaint.value++);
    controller.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      if (!identical(_runs[slot], run)) return;
      // After the tick, which still uses the controller.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (!mounted || !identical(_runs[slot], run)) return;
          _end(slot);
          PanelFx._targets[slot]?.refresh();
          _repaint.value++;
        })
        ..scheduleFrame();
    });
    controller.forward();
  }

  void _end(FxSlot slot) => _runs.remove(slot)?.dispose();

  static void _disposeShots(Map<FxSlot, _FxShot?>? shots) {
    for (final shot in shots?.values ?? const <_FxShot?>[]) {
      shot?.image.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _FxPainter(_runs, _repaint)),
          ),
        ),
      ],
    );
  }
}

class _FxPainter extends CustomPainter {
  _FxPainter(this.runs, Listenable repaint) : super(repaint: repaint);

  final Map<FxSlot, _FxRun> runs;

  @override
  void paint(Canvas canvas, Size size) {
    for (final run in runs.values) {
      final t = run.controller.value;
      // How far gone the panel is: opening runs the same pictures backwards.
      final off = run.opening ? 1 - t : t;
      final image = run.shot.image;
      final rect = run.shot.rect;
      final colors = ThemeService.instance.colors;
      switch (run.kind) {
        case FxKind.crt:
          paintCrt(canvas, image, rect, off: off);
        case FxKind.genie:
          paintGenie(
            canvas,
            image,
            rect,
            run.anchor,
            t: t,
            opening: run.opening,
          );
        case FxKind.zoom:
          paintZoom(canvas, image, rect, off: off, side: run.side);
        case FxKind.fold:
          paintFold(
            canvas,
            image,
            rect,
            off: off,
            side: run.side,
            ink: colors.frame.ink,
          );
        case FxKind.eraser:
          paintEraser(canvas, image, rect, off: off, chalk: colors.text);
        case FxKind.flicker:
          paintFlicker(canvas, image, rect, off: off, glow: colors.selection);
        case FxKind.scroll:
          paintScroll(
            canvas,
            image,
            rect,
            off: off,
            side: run.side,
            paper: colors.panel,
            ink: colors.frame.ink,
            gold: colors.selection,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_FxPainter oldDelegate) => true;
}
