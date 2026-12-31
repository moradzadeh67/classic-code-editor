import 'package:material_ui/material_ui.dart';

import '../../models/debugger_models.dart';
import '../../services/base_debugger.dart';
import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';

class CallStackPanel extends StatelessWidget {
  final BaseDebugger debugger;

  /// Opens a frame's source line in the editor. Frames without one are inert.
  final void Function(String path, int line)? onOpenFrame;

  const CallStackPanel({super.key, required this.debugger, this.onOpenFrame});

  /// A click on a frame: a C/C++ frame also shows its variables, then the line
  /// opens. Inert frames (no [StackFrame.openPath]) do nothing.
  void _activate(int index, StackFrame frame) {
    final path = frame.openPath;
    if (path == null || frame.line <= 0) return;
    if (debugger.supportsFrameSelection) debugger.selectFrame(index);
    onOpenFrame?.call(path, frame.line);
  }

  static String _baseName(String path) {
    final normalized = path.replaceAll(r'\', '/');
    final index = normalized.lastIndexOf('/');
    return index == -1 ? normalized : normalized.substring(index + 1);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        debugger,
        ThemeService.instance,
        EditorSettingsService.instance,
      ]),
      builder: (context, _) {
        final isActive = debugger.state != DebugState.inactive;
        final callStack = debugger.callStack;

        return Container(
          decoration: RetroBorder.sunken(
            backgroundColor: PanelText.debuggerBackground,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: PanelText.titleBarHeight,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                color: PanelText.debuggerTitleFill,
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
                          final selected = index == debugger.selectedFrameIndex;
                          final openable =
                              frame.openPath != null && frame.line > 0;
                          final row = Container(
                            constraints: const BoxConstraints(
                              minHeight: PanelText.minRowHeight,
                            ),
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            color: selected
                                ? ThemeService.instance.colors.selection
                                : null,
                            child: Tooltip(
                              message: frame.filePath,
                              child: Text(
                                '${frame.name} at '
                                '${_baseName(frame.filePath)}:${frame.line}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PanelText.code,
                              ),
                            ),
                          );
                          if (!openable) return row;
                          return MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _activate(index, frame),
                              child: row,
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
