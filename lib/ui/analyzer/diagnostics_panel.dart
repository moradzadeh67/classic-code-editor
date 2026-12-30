import 'package:material_ui/material_ui.dart';

import '../../models/diagnostic.dart';
import '../../services/theme_service.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';

/// Displays a list of [diagnostics] (from the static analyzer and/or the
/// language server) using the retro 3D panel styling.
///
/// This widget is intentionally stateless and data-driven: it renders whatever
/// list it is given, so the caller can decide whether the diagnostics come from
/// `AnalyzerService`, `LspService`, or a merge of both.
class DiagnosticsPanel extends StatelessWidget {
  final List<Diagnostic> diagnostics;
  final bool isAnalyzing;
  final String? sourceLabel;

  const DiagnosticsPanel({
    super.key,
    required this.diagnostics,
    this.isAnalyzing = false,
    this.sourceLabel,
  });

  int get _errorCount => diagnostics.where((d) => d.severity == 'error').length;

  int get _warningCount =>
      diagnostics.where((d) => d.severity == 'warning').length;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        final uiColors = ThemeService.instance.uiColors;

        return Container(
          decoration: RetroBorder.sunken(backgroundColor: uiColors['panel']),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: PanelText.titleBarHeight,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                color: PanelText.titleBarFill,
                child: Row(
                  children: [
                    // The title keeps its natural width; the counts get the
                    // remaining room and are the part that ellipsizes.
                    Text(
                      sourceLabel == null
                          ? 'Diagnostics'
                          : 'Diagnostics ($sourceLabel)',
                      maxLines: 1,
                      style: PanelText.title,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: isAnalyzing
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Analyzing...',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    style: PanelText.secondary,
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              '(Errors: $_errorCount, Warnings: $_warningCount)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: PanelText.secondary,
                            ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: diagnostics.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            isAnalyzing
                                ? 'Running static analysis...'
                                : 'No diagnostics found. Code is clean!',
                            textAlign: TextAlign.center,
                            style: PanelText.secondary,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: diagnostics.length,
                        itemBuilder: (context, index) {
                          return _buildRow(diagnostics[index]);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRow(Diagnostic diagnostic) {
    return Container(
      constraints: const BoxConstraints(minHeight: PanelText.minRowHeight),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: ThemeService.instance.colors.borderDark,
            width: 1,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(diagnostic.icon, style: PanelText.body),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(diagnostic.message, style: PanelText.body),
                const SizedBox(height: 2),
                Text(
                  '${diagnostic.file.split(RegExp(r'[\\/]')).last} • Line ${diagnostic.line}, Col ${diagnostic.column}'
                  '${diagnostic.code.isEmpty ? '' : ' [${diagnostic.code}]'}',
                  style: PanelText.secondary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
