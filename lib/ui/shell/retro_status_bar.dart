import 'package:material_ui/material_ui.dart';

import '../../services/analyzer_service.dart';
import '../../services/diagnostics_source.dart';
import '../../services/git_controller.dart';
import '../../services/lsp_service.dart';
import '../../services/theme_service.dart';
import '../retro/retro_border.dart';
import '../retro/retro_colors.dart';

/// Key of the Git segment (absent when no repository is shown).
const Key kGitSegmentKey = ValueKey<String>('git-segment');

/// Key of the Git segment's label.
const Key kGitSegmentTextKey = ValueKey<String>('git-segment-text');

/// Fixed width of the Git segment.
///
/// A constant keeps the segments beside it from shifting while a refresh
/// resolves; a long branch name is ellipsized instead of overflowing.
const double kGitSegmentWidth = 170;

/// Height of the status bar.
const double kStatusBarHeight = 30;

/// Text size of every status bar segment.
const double kStatusBarFontSize = 14;

class RetroStatusBar extends StatelessWidget {
  final String statusText;
  final String positionText;
  final AnalyzerService? analyzerService;
  final LspService? lspService;

  /// Read-only Git snapshot; when null (or with no repository) the segment is
  /// not drawn at all.
  final GitController? gitController;

  /// Callback invoked when the Git segment is clicked.
  final VoidCallback? onGitSegmentTap;

  const RetroStatusBar({
    super.key,
    this.statusText = 'Ready',
    this.positionText = 'Ln 1, Col 1',
    this.analyzerService,
    this.lspService,
    this.gitController,
    this.onGitSegmentTap,
  });

  @override
  Widget build(BuildContext context) {
    final listenables = <Listenable>[ThemeService.instance];
    if (analyzerService != null) listenables.add(analyzerService!);
    if (lspService != null) listenables.add(lspService!);
    if (gitController != null) listenables.add(gitController!);

    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (context, _) {
        final textColor = ThemeService.instance.uiColors['text'];

        // The same resolver as the Diagnostics panel: a connected server owns
        // the active document's counts, even when it reported nothing at all;
        // the one-shot analyzer is only the fallback when no server serves this
        // document.
        final lsp = lspService;
        final analyzer = analyzerService;
        final int errors;
        final int warnings;
        final bool isAnalyzing;

        if (lsp != null && analyzer != null) {
          final view = resolveDiagnostics(lsp: lsp, analyzer: analyzer);
          errors = view.errorCount;
          warnings = view.warningCount;
          isAnalyzing = view.isAnalyzing;
        } else {
          errors = analyzer?.errorCount ?? 0;
          warnings = analyzer?.warningCount ?? 0;
          isAnalyzing = lsp?.isStarting ?? false;
        }

        // Each non-zero count gets its own color; zero stays plain text.
        TextStyle? countStyle(int count, Color color) => count > 0
            ? TextStyle(color: color, fontWeight: FontWeight.bold)
            : null;
        final analysisText = isAnalyzing
            ? const TextSpan(text: 'Analyzing...')
            : TextSpan(
                children: [
                  TextSpan(
                    text: 'Errors: $errors',
                    style: countStyle(errors, ThemeService.errorCountColor),
                  ),
                  const TextSpan(text: ', '),
                  TextSpan(
                    text: 'Warnings: $warnings',
                    style: countStyle(warnings, ThemeService.warningCountColor),
                  ),
                ],
              );

        final lspText = lsp?.statusLabel ?? 'LSP: Stopped';
        final lspConnected = lsp?.isConnected ?? false;

        // Null while no repository is shown (or Git is unavailable): the
        // segment is not laid out at all, so nothing is left behind.
        final git = gitController;
        final gitLabel = git?.statusLabel;
        final gitTooltip = git?.tooltipText ?? '';

        return Container(
          height: kStatusBarHeight,
          decoration: RetroBorder.bar(
            backgroundColor:
                ThemeService.instance.colors.innerFill ??
                ThemeService.instance.uiColors['panel'],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 2,
                child: _segment(
                  cell: 0,
                  child: _lowered(
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: kStatusBarFontSize,
                        fontWeight: FontWeight.w400,
                        fontFamily: 'Arial',
                        height: 1.0,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 2,
                child: _segment(
                  cell: 1,
                  child: _lowered(
                    Text.rich(
                      analysisText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: kStatusBarFontSize,
                        fontWeight: FontWeight.w400,
                        fontFamily: 'Arial',
                        height: 1.0,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              if (gitLabel != null) ...[
                MouseRegion(
                  cursor: onGitSegmentTap != null
                      ? SystemMouseCursors.click
                      : SystemMouseCursors.basic,
                  child: GestureDetector(
                    onTap: onGitSegmentTap,
                    behavior: HitTestBehavior.opaque,
                    child: _segment(
                      cell: 2,
                      key: kGitSegmentKey,
                      width: kGitSegmentWidth,
                      child: Tooltip(
                        message: gitTooltip,
                        child: _lowered(
                          Text(
                            gitLabel,
                            key: kGitSegmentTextKey,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: kStatusBarFontSize,
                              fontWeight: FontWeight.w400,
                              fontFamily: 'Arial',
                              height: 1.0,
                              color: textColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              _segment(
                cell: 3,
                width: 130,
                child: Tooltip(
                  message: lsp?.statusDetail ?? '',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color:
                                ThemeService.instance.uiColors['borderDark']!,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.zero,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: lspConnected
                                ? const Color(0xFF008000)
                                : const Color(0xFF808080),
                            borderRadius: BorderRadius.zero,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: _lowered(
                          Text(
                            lspText,
                            style: TextStyle(
                              fontSize: kStatusBarFontSize - 1,
                              fontWeight: FontWeight.w400,
                              fontFamily: 'Arial',
                              height: 1.0,
                              color: textColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _segment(
                cell: 4,
                width: 115,
                alignment: Alignment.centerRight,
                child: _lowered(
                  Text(
                    positionText,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: kStatusBarFontSize,
                      fontWeight: FontWeight.w400,
                      fontFamily: 'Arial',
                      height: 1.0,
                      color: textColor,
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

  /// Puts a segment's text 1 px lower, where Arial sits centered. Hand Drawn
  /// is left as it is.
  Widget _lowered(Widget text) => Transform.translate(
    offset: ThemeService.instance.currentTheme == ThemeType.handDrawn
        ? Offset.zero
        : const Offset(0, 1),
    child: text,
  );

  Widget _segment({
    Key? key,
    required Widget child,
    double? width,
    int cell = 0,
    Alignment alignment = Alignment.centerLeft,
  }) {
    return Container(
      key: key,
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: alignment,
      decoration: RetroBorder.sunken(
        backgroundColor:
            ThemeService.instance.colors.statusCells?[cell] ??
            RetroColors.button,
      ),
      child: child,
    );
  }
}
