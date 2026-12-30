import 'package:material_ui/material_ui.dart';

import '../../services/base_debugger.dart';
import '../../services/theme_service.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import 'breakpoints_panel.dart';
import 'call_stack_panel.dart';
import 'variables_panel.dart';

class DebuggerSidebar extends StatefulWidget {
  final BaseDebugger debugger;

  /// Sidebar width in logical pixels, dragged wider or narrower by its
  /// splitter; PanelLayout may pass a smaller value when room is short.
  final double width;

  const DebuggerSidebar({super.key, required this.debugger, this.width = 240});

  @override
  State<DebuggerSidebar> createState() => _DebuggerSidebarState();
}

class _DebuggerSidebarState extends State<DebuggerSidebar> {
  int _selectedTab = 0; // 0: Breakpoints, 1: Variables, 2: Call Stack

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        final uiColors = ThemeService.instance.uiColors;

        return Container(
          width: widget.width,
          decoration: RetroBorder.panel(
            backgroundColor: uiColors['panel'],
            raised: true,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Title / Header
              Container(
                height: PanelText.titleBarHeight,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                color: PanelText.titleBarFill,
                alignment: Alignment.centerLeft,
                child: Text(
                  'DEBUGGER',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PanelText.title,
                ),
              ),
              // Sub-tabs for Debugger panels
              Container(
                padding: const EdgeInsets.all(4),
                color: uiColors['panel'],
                child: Row(
                  children: [
                    Expanded(
                      child: RetroButton(
                        isPressed: _selectedTab == 0,
                        onPressed: () => setState(() => _selectedTab = 0),
                        child: Text('Bps', style: PanelText.body),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: RetroButton(
                        isPressed: _selectedTab == 1,
                        onPressed: () => setState(() => _selectedTab = 1),
                        child: Text('Vars', style: PanelText.body),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: RetroButton(
                        isPressed: _selectedTab == 2,
                        onPressed: () => setState(() => _selectedTab = 2),
                        child: Text('Stack', style: PanelText.body),
                      ),
                    ),
                  ],
                ),
              ),
              // Active panel
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: _selectedTab == 0
                      ? BreakpointsPanel(debugger: widget.debugger)
                      : _selectedTab == 1
                      ? VariablesPanel(debugger: widget.debugger)
                      : CallStackPanel(debugger: widget.debugger),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
