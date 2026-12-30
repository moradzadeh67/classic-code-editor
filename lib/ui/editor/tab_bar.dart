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

/// Every tab is this wide while there is room, whatever its file is called.
const double kEditorTabMaxWidth = 180;

/// Tabs shrink together down to this width; past it the strip scrolls.
const double kEditorTabMinWidth = 120;

/// The row of open files, with the "+" button right after the last tab.
///
/// All tabs share one width. Closing a tab with its "×" keeps that width until
/// the pointer leaves the strip, so the next "×" arrives under the pointer.
class TabBarWidget extends StatefulWidget {
  final FileService fileService;

  const TabBarWidget({super.key, required this.fileService});

  @override
  State<TabBarWidget> createState() => _TabBarWidgetState();
}

class _TabBarWidgetState extends State<TabBarWidget> {
  final ScrollController _scroll = ScrollController();
  bool _hovering = false;

  /// The tab width kept while the pointer closes tabs; null sizes to fit.
  double? _heldWidth;
  int _tabCount = 0;

  /// What the active tab was last scrolled into view for.
  (TabFile, double, double)? _revealed;

  FileService get fileService => widget.fileService;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _pointerLeft() {
    _hovering = false;
    if (_heldWidth != null) setState(() => _heldWidth = null);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: fileService,
      builder: (context, child) {
        final count = fileService.openTabs.length;
        // A new tab has to be fitted in, so it ends the hold.
        if (count > _tabCount) _heldWidth = null;
        _tabCount = count;
        if (count == 0) {
          // The strip is gone, so no exit event will follow.
          _hovering = false;
          _revealed = null;
          return const SizedBox.shrink();
        }
        return MouseRegion(
          onEnter: (_) => _hovering = true,
          onExit: (_) => _pointerLeft(),
          child: Container(
            height:
                kEditorTabHeight +
                ThemeService.instance.colors.tabTop +
                ThemeService.instance.colors.tabGap,
            padding: EdgeInsets.only(
              bottom: ThemeService.instance.colors.tabGap,
            ),
            color:
                ThemeService.instance.colors.tabStripColor ??
                RetroColors.chrome,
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
          ),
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
    final plusWidth = colors.frame.shadowsOnRequest ? 38.0 : 46.0;
    final viewport = math.max(
      0.0,
      constraints.maxWidth - 2 - plusWidth - trailing,
    );
    final width =
        _heldWidth ??
        ((viewport - leading) / count - spacing).clamp(
          kEditorTabMinWidth,
          kEditorTabMaxWidth,
        );
    final overflows = leading + count * (width + spacing) > viewport;
    _revealActiveTab(leading, width, spacing, viewport);

    return Row(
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
                  for (int i = 0; i < count; i++)
                    _buildTab(context, i, width, overflows),
                ],
              ),
            ),
          ),
        ),
        // Outside the scroll view: it follows the last tab, and stays
        // reachable when the tabs overflow. It goes through the same
        // `createNewFile` path as File > New.
        Padding(
          // In Quest the "+" comes down with the tabs, clear of the frame's
          // top line.
          padding: EdgeInsets.only(
            left: 2,
            right: trailing,
            top: colors.stitchedLeather != null ? colors.tabTop : 0,
          ),
          child: Tooltip(
            message: 'New File',
            child: SizedBox(
              width: plusWidth,
              child: RetroButton(
                key: kNewTabButtonKey,
                height: colors.frame.shadowsOnRequest ? 26 : kEditorTabHeight,
                padding: EdgeInsets.zero,
                onPressed: fileService.createNewFile,
                // Drawn, so its arms are equally long in every theme.
                child: Builder(
                  builder: (context) => CustomPaint(
                    size: const Size.square(18),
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
  /// Never while a width is held: the tabs must not move under the pointer.
  void _revealActiveTab(
    double leading,
    double width,
    double spacing,
    double viewport,
  ) {
    final tab = fileService.activeTab;
    if (tab == null || _heldWidth != null) return;
    final wanted = (tab, width, viewport);
    if (_revealed == wanted) return;
    _revealed = wanted;
    final index = fileService.activeTabIndex;
    final start = leading + index * (width + spacing);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      final end = start + width + spacing;
      var target = position.pixels;
      if (end > target + position.viewportDimension) {
        target = end - position.viewportDimension;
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

  void _closeTab(int index, double width, bool overflows) {
    if (_hovering) {
      final count = fileService.openTabs.length;
      var held = width;
      // With no tab to the right, the others widen so the new last "×" takes
      // the old one's place.
      if (index == count - 1 && count > 1 && !overflows) {
        final spacing = ThemeService.instance.colors.tabSpacing;
        held = math.min(
          kEditorTabMaxWidth,
          width + (width + spacing) / (count - 1),
        );
      }
      setState(() => _heldWidth = held);
    }
    // Going through the shared guard means a modified tab asks
    // "Save changes to …?" instead of dropping silently.
    TabCloseGuard.confirmClose(context, fileService: fileService, index: index);
  }

  Color? _ink(bool isActive) =>
      (isActive ? ThemeService.instance.colors.activeTabText : null) ??
      ThemeService.instance.uiColors['text'];

  Widget _buildTab(
    BuildContext context,
    int index,
    double width,
    bool overflows,
  ) {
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
          width: width,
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
                  onTap: () => _closeTab(index, width, overflows),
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
    final pen = Paint()
      ..color = color
      ..strokeWidth = 2.6;
    if (byHand) {
      pen
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.3;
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
    final centre = size.center(Offset.zero);
    canvas.drawLine(Offset(0, centre.dy), Offset(size.width, centre.dy), pen);
    canvas.drawLine(Offset(centre.dx, 0), Offset(centre.dx, size.height), pen);
  }

  @override
  bool shouldRepaint(_PlusPainter old) =>
      old.color != color || old.byHand != byHand;
}
