import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import '../retro/theme_frame.dart';

class VerticalSplitter extends StatefulWidget {
  final ValueChanged<double> onDragUpdate;

  const VerticalSplitter({super.key, required this.onDragUpdate});

  @override
  State<VerticalSplitter> createState() => _VerticalSplitterState();
}

class _VerticalSplitterState extends State<VerticalSplitter> {
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        onHorizontalDragUpdate: (details) {
          widget.onDragUpdate(details.delta.dx);
        },
        child: Container(
          width: 6,
          decoration: ThemeService.instance.colors.drawnDividers
              // Painted over the whole layout; the box still takes the drag.
              ? const BoxDecoration()
              : ThemeService.instance.colors.frame.plainSplitters
              // On a paper theme the grain behind shows through the gap.
              ? BoxDecoration(
                  color: ThemeService.instance.colors.paper
                      ? null
                      : ThemeService.instance.colors.panel,
                )
              : ThemeService.instance.colors.columnSplitter != null
              ? BoxDecoration(
                  color: ThemeService.instance.colors.columnSplitter,
                  border: Border.all(
                    // No chalk outline round the color on a dark theme.
                    color: ThemeService.instance.colors.dark
                        ? ThemeService.instance.colors.columnSplitter!
                        : ThemeService.instance.colors.frame.ink,
                  ),
                )
              : ThemeService.instance.colors.frame.isBrutalist
              ? DashedStripDecoration(
                  // On a dark theme chalk white outshines the code.
                  color: ThemeService.instance.colors.dark
                      ? ThemeService.instance.colors.selection
                      : ThemeService.instance.colors.frame.ink,
                  axis: Axis.vertical,
                )
              : BoxDecoration(
                  color: ThemeService.instance.uiColors['shadow'],
                  border: Border.all(
                    color: ThemeService.instance.uiColors['borderDark']!,
                    width: 1,
                  ),
                  borderRadius: BorderRadius.zero,
                ),
        ),
      ),
    );
  }
}
