import 'package:material_ui/material_ui.dart';

import '../../services/base_debugger.dart';
import '../../services/theme_service.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';

class BreakpointsPanel extends StatelessWidget {
  final BaseDebugger debugger;

  const BreakpointsPanel({super.key, required this.debugger});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([debugger, ThemeService.instance]),
      builder: (context, _) {
        final uiColors = ThemeService.instance.uiColors;
        final breakpoints = debugger.breakpoints;

        return Container(
          decoration: RetroBorder.sunken(backgroundColor: uiColors['panel']),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: PanelText.titleBarHeight,
                padding: const EdgeInsets.only(left: 8, right: 4),
                color: PanelText.titleBarFill,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Breakpoints (${breakpoints.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PanelText.title,
                      ),
                    ),
                    if (breakpoints.isNotEmpty)
                      RetroButton(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 0,
                        ),
                        onPressed: () => debugger.clearBreakpoints(),
                        child: Text('Clear All', style: PanelText.body),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: breakpoints.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            'No breakpoints set.\nClick line gutter to add.',
                            textAlign: TextAlign.center,
                            style: PanelText.secondary,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: breakpoints.length,
                        itemBuilder: (context, index) {
                          final bp = breakpoints[index];
                          final fileName = bp.filePath
                              .split(RegExp(r'[\\/]'))
                              .last;
                          return Container(
                            constraints: const BoxConstraints(
                              minHeight: PanelText.minRowHeight,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color:
                                      ThemeService.instance.colors.borderDark,
                                  width: 1,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.circle,
                                  size: 8,
                                  color: PanelText.errorColor,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '$fileName : line ${bp.line}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: PanelText.body,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => debugger.removeBreakpoint(
                                    bp.filePath,
                                    bp.line,
                                  ),
                                  child: Icon(
                                    Icons.close,
                                    size: 14,
                                    color: PanelText.bodyColor,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
