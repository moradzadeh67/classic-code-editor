import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import '../retro/retro_colors.dart';
import '../retro/theme_frame.dart';

class HorizontalSplitter extends StatefulWidget {
  final ValueChanged<double> onDragUpdate;

  /// Added to the theme's splitter height.
  final double grow;

  const HorizontalSplitter({
    super.key,
    required this.onDragUpdate,
    this.grow = 0,
  });

  @override
  State<HorizontalSplitter> createState() => _HorizontalSplitterState();
}

class _HorizontalSplitterState extends State<HorizontalSplitter> {
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeUpDown,
      child: GestureDetector(
        onVerticalDragUpdate: (details) {
          widget.onDragUpdate(details.delta.dy);
        },
        child: Container(
          height: ThemeService.instance.colors.splitterWidth + widget.grow,
          decoration: ThemeService.instance.colors.drawnDividers
              // Painted over the whole layout; the box still takes the drag.
              ? const BoxDecoration()
              : ThemeService.instance.colors.frame.plainSplitters
              // On a paper theme the grain behind shows through the gap.
              ? BoxDecoration(color: RetroColors.chrome)
              : ThemeService.instance.colors.rowSplitter != null
              ? BoxDecoration(
                  color: ThemeService.instance.colors.rowSplitter,
                  border: Border.all(
                    // No chalk outline round the color on a dark theme.
                    color: ThemeService.instance.colors.dark
                        ? ThemeService.instance.colors.rowSplitter!
                        : ThemeService.instance.colors.frame.ink,
                    width: 2,
                  ),
                )
              : ThemeService.instance.colors.frame.isBrutalist
              ? DashedStripDecoration(
                  // On a dark theme chalk white outshines the code.
                  color: ThemeService.instance.colors.dark
                      ? ThemeService.instance.colors.selection
                      : ThemeService.instance.colors.frame.ink,
                  axis: Axis.horizontal,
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
