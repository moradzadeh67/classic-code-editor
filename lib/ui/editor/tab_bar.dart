import 'package:material_ui/material_ui.dart';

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

class TabBarWidget extends StatelessWidget {
  final FileService fileService;

  const TabBarWidget({super.key, required this.fileService});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: fileService,
      builder: (context, child) {
        if (fileService.openTabs.isEmpty) {
          return const SizedBox.shrink();
        }
        return Container(
          height: kEditorTabHeight + 2 + ThemeService.instance.colors.tabGap,
          padding: EdgeInsets.only(bottom: ThemeService.instance.colors.tabGap),
          color: RetroColors.chrome,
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
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int i = 0; i < fileService.openTabs.length; i++)
                        _buildTab(context, i),
                    ],
                  ),
                ),
              ),
              // Pinned outside the scroll view: it stays reachable when the
              // tabs overflow, and it goes through the same `createNewFile`
              // path as File > New (one code path, no duplicate logic).
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Tooltip(
                  message: 'New File',
                  child: RetroButton(
                    key: kNewTabButtonKey,
                    height: ThemeService.instance.colors.frame.shadowsOnRequest
                        ? 26
                        : kEditorTabHeight,
                    padding: EdgeInsets.symmetric(
                      horizontal:
                          ThemeService.instance.colors.frame.shadowsOnRequest
                          ? 8
                          : 12,
                    ),
                    onPressed: fileService.createNewFile,
                    // Drawn, so its arms are equally long in every theme.
                    child: Builder(
                      builder: (context) => CustomPaint(
                        size: const Size.square(18),
                        painter: _PlusPainter(
                          DefaultTextStyle.of(context).style.color ??
                              ThemeService.instance.colors.text,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Color? _ink(bool isActive) =>
      (isActive ? ThemeService.instance.colors.activeTabText : null) ??
      ThemeService.instance.uiColors['text'];

  Widget _buildTab(BuildContext context, int index) {
    final tab = fileService.openTabs[index];
    final isActive = index == fileService.activeTabIndex;

    return GestureDetector(
      onTap: () => fileService.switchTab(index),
      child: Container(
        height: kEditorTabHeight,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        margin: const EdgeInsets.only(right: 2, top: 2),
        decoration: ThemeService.instance.colors.frame.isBrutalist
            ? RetroBorder.tab(active: isActive)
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
          offset: RetroBorder.contentShift(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(
                  text: tab.fileName,
                  children: [
                    // The unsaved-changes mark is drawn larger than the name so it
                    // stays readable at a glance.
                    if (tab.isModified)
                      const TextSpan(
                        text: ' *',
                        style: TextStyle(
                          fontSize: 18,
                          height: 1.0,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
                style: RetroTheme.heading(
                  TextStyle(
                    fontSize: 13,
                    fontFamily: 'Arial',
                    fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                    color: _ink(isActive),
                  ),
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
    );
  }
}

/// The "+" of the new-tab button: long arms, thin line.
class _PlusPainter extends CustomPainter {
  _PlusPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = 2.6;
    final centre = size.center(Offset.zero);
    canvas.drawLine(Offset(0, centre.dy), Offset(size.width, centre.dy), pen);
    canvas.drawLine(Offset(centre.dx, 0), Offset(centre.dx, size.height), pen);
  }

  @override
  bool shouldRepaint(_PlusPainter old) => old.color != color;
}
