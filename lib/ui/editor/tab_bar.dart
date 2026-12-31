import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/tab_file.dart';
import '../../services/file_service.dart';
import '../shell/close_guard.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import '../retro/retro_colors.dart';
import '../retro/retro_theme.dart';
import '../../services/theme_service.dart';

/// Height of one editor tab, shared with the "+" button beside the tabs.
const double kEditorTabHeight = 34;

/// Key of the "+" button that opens a new Untitled tab.
const Key kNewTabButtonKey = ValueKey<String>('new-tab-button');

/// Key of the tab at [index] in the strip.
Key editorTabKey(int index) => ValueKey<String>('editor-tab-$index');

/// Every tab is this wide, whatever its file is called; when they no longer
/// fit, the strip scrolls.
const double kEditorTabWidth = 90;

/// The row of open files, with the "+" button right after the last tab.
class TabBarWidget extends StatefulWidget {
  final FileService fileService;

  const TabBarWidget({super.key, required this.fileService});

  @override
  State<TabBarWidget> createState() => _TabBarWidgetState();
}

class _TabBarWidgetState extends State<TabBarWidget> {
  final ScrollController _scroll = ScrollController();

  /// What the active tab was last scrolled into view for.
  (TabFile, double)? _revealed;

  FileService get fileService => widget.fileService;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: fileService,
      builder: (context, child) {
        if (fileService.openTabs.isEmpty) {
          _revealed = null;
          return const SizedBox.shrink();
        }
        return Container(
          height:
              kEditorTabHeight +
              ThemeService.instance.colors.tabTop +
              ThemeService.instance.colors.tabGap,
          padding: EdgeInsets.only(bottom: ThemeService.instance.colors.tabGap),
          color:
              ThemeService.instance.colors.tabStripColor ?? RetroColors.chrome,
          // Brutalist tabs float above the code, so the strip needs its own
          // lower edge.
          // Hand Drawn leaves it out: it doubled the tabs' own lower line.
          foregroundDecoration:
              ThemeService.instance.colors.frame.isBrutalist &&
                  !ThemeService.instance.colors.frame.shadowsOnRequest
              ? BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: ThemeService.instance.colors.frame.ink,
                      width: 2,
                    ),
                  ),
                )
              : null,
          child: LayoutBuilder(builder: _buildStrip),
        );
      },
    );
  }

  Widget _buildStrip(BuildContext context, BoxConstraints constraints) {
    final colors = ThemeService.instance.colors;
    final count = fileService.openTabs.length;
    final spacing = colors.tabSpacing;
    // The first tab stands clear of the frame (Quest adds more).
    final leading = 2 + colors.tabStripLeft;
    // Quest adds room so the "+" clears the right border.
    final trailing = 2 + colors.tabStripRight;
    // Half the size of a tab-high button.
    final plusWidth = colors.frame.shadowsOnRequest ? 19.0 : 23.0;
    final plusHeight = colors.frame.shadowsOnRequest ? 16.0 : 20.0;
    final viewport = math.max(
      0.0,
      constraints.maxWidth -
          (colors.frame.crayon ? 1 : 0) -
          plusWidth -
          trailing,
    );
    const width = kEditorTabWidth;
    final overflows = leading + count * (width + spacing) > viewport;
    _revealActiveTab(leading, width + spacing, viewport);

    return Row(
      // The "+" sits low, at the foot of the last tab.
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: Listener(
            onPointerSignal: _scrollWithWheel,
            child: SingleChildScrollView(
              controller: _scroll,
              padding: EdgeInsets.only(left: leading),
              scrollDirection: Axis.horizontal,
              // With room to spare, the last tab's shadow may spill over.
              clipBehavior: overflows ? Clip.hardEdge : Clip.none,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < count; i++) _buildTab(context, i),
                ],
              ),
            ),
          ),
        ),
        // Outside the scroll view: it follows the last tab, and stays
        // reachable when the tabs overflow. It goes through the same
        // `createNewFile` path as File > New.
        Padding(
          // The last tab's own spacing is the whole gap before the "+". A
          // crayon shadow runs 1px over its box, so it gets that back.
          padding: EdgeInsets.only(
            left: colors.frame.crayon ? 1 : 0,
            right: trailing,
          ),
          child: Tooltip(
            message: 'New File',
            child: SizedBox(
              width: plusWidth,
              child: RetroButton(
                key: kNewTabButtonKey,
                height: plusHeight,
                padding: EdgeInsets.zero,
                onPressed: fileService.createNewFile,
                // Drawn, so its arms are equally long in every theme.
                child: Builder(
                  builder: (context) => CustomPaint(
                    size: const Size.square(9),
                    painter: _PlusPainter(
                      DefaultTextStyle.of(context).style.color ??
                          ThemeService.instance.colors.text,
                      byHand: ThemeService.instance.colors.notebookDetails,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Scrolls the active tab into view when it, or the room for it, changes.
  void _revealActiveTab(double leading, double step, double viewport) {
    final tab = fileService.activeTab;
    if (tab == null) return;
    final wanted = (tab, viewport);
    if (_revealed == wanted) return;
    _revealed = wanted;
    final index = fileService.activeTabIndex;
    final start = leading + index * step;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      var target = position.pixels;
      if (start + step > target + position.viewportDimension) {
        target = start + step - position.viewportDimension;
      }
      if (start < target) target = index == 0 ? 0 : start;
      target = target.clamp(0.0, position.maxScrollExtent);
      if (target != position.pixels) _scroll.jumpTo(target);
    });
  }

  /// A plain mouse wheel only turns vertically; it moves the strip sideways.
  void _scrollWithWheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dx != 0) return;
    if (!_scroll.hasClients || _scroll.position.maxScrollExtent <= 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _scroll.jumpTo(
        (_scroll.offset + event.scrollDelta.dy).clamp(
          0.0,
          _scroll.position.maxScrollExtent,
        ),
      );
    });
  }

  Color? _ink(bool isActive) =>
      (isActive ? ThemeService.instance.colors.activeTabText : null) ??
      ThemeService.instance.uiColors['text'];

  Widget _buildTab(BuildContext context, int index) {
    final tab = fileService.openTabs[index];
    final isActive = index == fileService.activeTabIndex;

    final nameStyle = RetroTheme.heading(
      TextStyle(
        fontSize: 13,
        fontFamily: 'Arial',
        fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
        color: _ink(isActive),
        // Liga Comic Mono has no "…" for a cut name.
        fontFamilyFallback: const ['Arial'],
      ),
    );

    return GestureDetector(
      key: editorTabKey(index),
      onTap: () => fileService.switchTab(index),
      child: Tooltip(
        message: tab.filePath ?? tab.fileName,
        waitDuration: const Duration(milliseconds: 500),
        child: Container(
          width: kEditorTabWidth,
          height: kEditorTabHeight,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          margin: EdgeInsets.only(
            right: ThemeService.instance.colors.tabSpacing,
            top: ThemeService.instance.colors.tabTop,
          ),
          decoration: ThemeService.instance.colors.frame.isBrutalist
              ? RetroBorder.tab(active: isActive, shadow: true)
              : BoxDecoration(
                  color: isActive
                      ? ThemeService.instance.uiColors['editorBackground']
                      : ThemeService.instance.uiColors['panel'],
                  border: Border(
                    top: BorderSide(
                      color: isActive
                          ? ThemeService.instance.uiColors['borderDark']!
                          : ThemeService.instance.uiColors['borderLight']!,
                      width: 2,
                    ),
                    left: BorderSide(
                      color: isActive
                          ? ThemeService.instance.uiColors['borderDark']!
                          : ThemeService.instance.uiColors['borderLight']!,
                      width: 2,
                    ),
                    right: BorderSide(
                      color: ThemeService.instance.uiColors['borderDark']!,
                      width: 2,
                    ),
                    bottom: BorderSide(
                      color: isActive
                          ? ThemeService.instance.uiColors['editorBackground']!
                          : ThemeService.instance.uiColors['borderDark']!,
                      width: 2,
                    ),
                  ),
                  borderRadius: BorderRadius.zero,
                ),
          child: Transform.translate(
            offset: RetroBorder.contentShift(shadow: true),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Text(
                          tab.fileName,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: nameStyle,
                        ),
                      ),
                      // The unsaved-changes mark is drawn larger than the name so
                      // it stays readable at a glance, even beside a cut name.
                      if (tab.isModified)
                        Text(
                          ' *',
                          style: nameStyle.copyWith(
                            fontSize: 18,
                            height: 1.0,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  // Going through the shared guard means a modified tab asks
                  // "Save changes to …?" instead of dropping silently.
                  onTap: () => TabCloseGuard.confirmClose(
                    context,
                    fileService: fileService,
                    index: index,
                  ),
                  child: SizedBox(
                    height: 14,
                    width: 14,
                    child: Center(
                      child: Text(
                        '×',
                        style: TextStyle(
                          color: isActive
                              ? ThemeService.instance.colors.activeTabText
                              : null,
                          fontSize: 14,
                          height: 1.0,
                          fontWeight: FontWeight.bold,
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

/// The "+" of the new-tab button: long arms, thin line. [byHand] draws it
/// crooked, and short of the button's edges.
class _PlusPainter extends CustomPainter {
  _PlusPainter(this.color, {this.byHand = false});

  final Color color;
  final bool byHand;

  @override
  void paint(Canvas canvas, Size size) {
    // Laid out on an 18px square, then fitted to [size].
    canvas.scale(size.width / 18);
    const box = Size.square(18);
    final pen = Paint()
      ..color = color
      ..strokeWidth = 3.4;
    if (byHand) {
      pen
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3;
      canvas.drawPath(
        Path()
          ..moveTo(2.4, 10.1)
          ..cubicTo(6, 7.6, 10.5, 10.3, 15.8, 8.1),
        pen,
      );
      canvas.drawPath(
        Path()
          ..moveTo(10.2, 2.3)
          ..cubicTo(7.7, 6.5, 10.4, 11, 8.4, 15.7),
        pen,
      );
      return;
    }
    final centre = box.center(Offset.zero);
    canvas.drawLine(Offset(0, centre.dy), Offset(box.width, centre.dy), pen);
    canvas.drawLine(Offset(centre.dx, 0), Offset(centre.dx, box.height), pen);
  }

  @override
  bool shouldRepaint(_PlusPainter old) =>
      old.color != color || old.byHand != byHand;
}
