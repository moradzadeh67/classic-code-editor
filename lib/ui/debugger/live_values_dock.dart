import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../services/base_debugger.dart';
import '../../services/theme_service.dart';
import '../fx/panel_fx.dart';
import '../player/player_view.dart';
import 'live_values_controller.dart';
import 'live_values_panel.dart';

/// Lays the floating Live Values window over the IDE shell when the bottom
/// area is collapsed or too narrow to dock it.
///
/// The dock keeps the controller's position and size inside the shell and
/// opens the window at the lower right of the editor area reported by
/// `PanelLayout`.
class LiveValuesDock extends StatefulWidget {
  /// Creates the dock around [child] (the shell content).
  const LiveValuesDock({
    super.key,
    required this.child,
    required this.controller,
    required this.debugger,
  });

  /// The shell content under the floating window.
  final Widget child;

  /// Shared Live Values state, including the floating window's geometry.
  final LiveValuesController controller;

  /// The debugger whose state the pane shows, or null when none is active.
  final BaseDebugger? debugger;

  @override
  State<LiveValuesDock> createState() => _LiveValuesDockState();
}

class _LiveValuesDockState extends State<LiveValuesDock> {
  final GlobalKey _stackKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return LayoutBuilder(
      builder: (context, constraints) {
        return ListenableBuilder(
          listenable: Listenable.merge([
            controller,
            ThemeService.instance,
            // The visualizer can bring the collapsed bottom area back.
            PlayerViewController.instance,
          ]),
          builder: (context, _) {
            final window = Size(constraints.maxWidth, constraints.maxHeight);
            controller.clampFloatSize = (size) => Size(
              size.width.clamp(
                LiveValuesController.minFloatSize.width,
                math.max(
                  LiveValuesController.minFloatSize.width,
                  window.width * 0.8,
                ),
              ),
              size.height.clamp(
                LiveValuesController.minFloatSize.height,
                math.max(
                  LiveValuesController.minFloatSize.height,
                  window.height * 0.8,
                ),
              ),
            );
            controller.keepInside = (position) {
              final size = controller.floatSize;
              return Offset(
                position.dx.clamp(0.0, _atLeastZero(window.width - size.width)),
                position.dy.clamp(
                  0.0,
                  _atLeastZero(window.height - size.height),
                ),
              );
            };

            final debugger = widget.debugger ?? controller.debugger;
            final showFloat =
                controller.isOpen && !controller.isDocked && debugger != null;
            final size = controller.floatSize;
            Offset? at;
            if (showFloat) {
              final stored = controller.floatAt;
              final raw = stored ?? _defaultPosition(controller, size, window);
              at = controller.keepInside(raw);
              final placed = at;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                controller.syncFloatSize();
                if (stored == null || stored != placed) {
                  controller.rememberFloatPosition(placed);
                }
              });
            }

            return Stack(
              key: _stackKey,
              children: [
                Positioned.fill(child: widget.child),
                if (showFloat && at != null)
                  Positioned(
                    left: at.dx,
                    top: at.dy,
                    child: FxTarget(
                      slot: FxSlot.liveFloating,
                      child: _FloatingLiveValues(
                        controller: controller,
                        debugger: debugger,
                        size: size,
                        at: at,
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  /// Lower right of the editor area, or of the shell when the editor area has
  /// not been reported yet.
  Offset _defaultPosition(
    LiveValuesController controller,
    Size size,
    Size window,
  ) {
    final editor = controller.editorRect;
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (editor == null || box == null || !box.hasSize) {
      return Offset(
        window.width - size.width - 12,
        window.height - size.height - 12,
      );
    }
    final origin = box.localToGlobal(Offset.zero);
    final local = editor.shift(-origin);
    // In a short window the editor is lower than the pane: start at the
    // editor's top then, rather than cover the toolbar.
    return Offset(
      local.right - size.width - 12,
      math.max(local.top, local.bottom - size.height - 12),
    );
  }

  static double _atLeastZero(double value) => value < 0 ? 0 : value;
}

/// The floating Live Values window: a 2 px square frame, draggable by its
/// title bar, resizable from the lower right grip, never taking focus and
/// never unfocusing the editor when clicked or dragged.
class _FloatingLiveValues extends StatelessWidget {
  const _FloatingLiveValues({
    required this.controller,
    required this.debugger,
    required this.size,
    required this.at,
  });

  final LiveValuesController controller;
  final BaseDebugger debugger;
  final Size size;
  final Offset at;

  @override
  Widget build(BuildContext context) {
    return TextFieldTapRegion(
      child: ExcludeFocus(
        child: SizedBox(
          key: const ValueKey<String>('live-values-floating'),
          width: size.width,
          height: size.height,
          child: Container(
            decoration: BoxDecoration(
              color: ThemeService.liveValuesBackground,
              border: Border.all(color: ThemeService.liveValuesText, width: 2),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: LiveValuesPanel(
                    debugger: debugger,
                    controller: controller,
                    onClose: controller.hide,
                    onDrag: (delta) => controller.moveFloatTo(
                      (controller.floatAt ?? at) + delta,
                    ),
                  ),
                ),
                Positioned(
                  right: 2,
                  bottom: 2,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.resizeDownRight,
                    child: GestureDetector(
                      key: const ValueKey<String>('live-values-resize'),
                      behavior: HitTestBehavior.opaque,
                      onPanUpdate: (details) => controller.resizeFloat(
                        Size(details.delta.dx, details.delta.dy),
                      ),
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CustomPaint(
                          painter: _GripPainter(
                            color: ThemeService.liveValuesText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The diagonal lines of the resize grip.
class _GripPainter extends CustomPainter {
  const _GripPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (final fraction in const <double>[0.35, 0.6, 0.85]) {
      canvas.drawLine(
        Offset(size.width * (1 - fraction), size.height - 2),
        Offset(size.width - 2, size.height * (1 - fraction)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_GripPainter oldDelegate) => oldDelegate.color != color;
}
