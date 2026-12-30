import 'package:material_ui/material_ui.dart';

import '../../models/debugger_models.dart';
import '../../services/base_debugger.dart';
import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';

class CallStackPanel extends StatelessWidget {
  final BaseDebugger debugger;

  const CallStackPanel({super.key, required this.debugger});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        debugger,
        ThemeService.instance,
        EditorSettingsService.instance,
      ]),
      builder: (context, _) {
        final uiColors = ThemeService.instance.uiColors;
        final isActive = debugger.state != DebugState.inactive;
        final callStack = debugger.callStack;

        return Container(
          decoration: RetroBorder.sunken(backgroundColor: uiColors['panel']),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: PanelText.titleBarHeight,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                color: PanelText.titleBarFill,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Call Stack',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PanelText.title,
                ),
              ),
              Expanded(
                child: !isActive
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            'No active debug session.',
                            textAlign: TextAlign.center,
                            style: PanelText.secondary,
                          ),
                        ),
                      )
                    : callStack.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            'Call stack is empty.',
                            textAlign: TextAlign.center,
                            style: PanelText.secondary,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: callStack.length,
                        itemBuilder: (context, index) {
                          final frame = callStack[index];
                          return Container(
                            constraints: const BoxConstraints(
                              minHeight: PanelText.minRowHeight,
                            ),
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            child: Text(
                              '${frame.name} at ${frame.filePath}:${frame.line}',
                              style: PanelText.code,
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
