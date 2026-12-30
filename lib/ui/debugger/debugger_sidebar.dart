import 'package:material_ui/material_ui.dart';

import '../../services/base_debugger.dart';
import '../../services/theme_service.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import 'breakpoints_panel.dart';
import 'call_stack_panel.dart';
import 'registers_panel.dart';

/// The panels the debugger sidebar can show.
///
/// Stored as an enum (not an index) so the selection can be validated when the
/// sidebar is handed another debugger (for example `.s` <-> `.c` tab switch).
enum _DebuggerTab { stack, breakpoints, registers }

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
  late _DebuggerTab _selectedTab;

  /// The tab a debugger shows first: Registers for register debuggers, Call
  /// Stack for every other language.
  _DebuggerTab get _defaultTab => widget.debugger.showsRegisters
      ? _DebuggerTab.registers
      : _DebuggerTab.stack;

  bool _isAvailable(_DebuggerTab tab) => switch (tab) {
    _DebuggerTab.registers => widget.debugger.showsRegisters,
    _DebuggerTab.stack || _DebuggerTab.breakpoints => true,
  };

  @override
  void initState() {
    super.initState();
    _selectedTab = _defaultTab;
  }

  @override
  void didUpdateWidget(covariant DebuggerSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A register debugger taking over (or leaving) has another default tab.
    if (oldWidget.debugger.showsRegisters != widget.debugger.showsRegisters ||
        !_isAvailable(_selectedTab)) {
      _selectedTab = _defaultTab;
    }
  }

  /// Three tabs do not leave room for the full word at the minimum width.
  String _shortLabel(_DebuggerTab tab) => switch (tab) {
    _DebuggerTab.stack => 'Stack',
    _DebuggerTab.breakpoints =>
      widget.debugger.showsRegisters ? 'Brks' : 'Breakpoints',
    _DebuggerTab.registers => 'Regs',
  };

  String _tooltip(_DebuggerTab tab) => switch (tab) {
    _DebuggerTab.stack => 'Call Stack',
    _DebuggerTab.breakpoints => 'Breakpoints',
    _DebuggerTab.registers => 'Registers',
  };

  Widget _tabButton(_DebuggerTab tab) {
    return RetroButton(
      isPressed: _selectedTab == tab,
      onPressed: () => setState(() => _selectedTab = tab),
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      child: Tooltip(
        message: _tooltip(tab),
        child: Text(
          _shortLabel(tab),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PanelText.body,
        ),
      ),
    );
  }

  Widget _selectedPanel() => switch (_selectedTab) {
    _DebuggerTab.stack => CallStackPanel(debugger: widget.debugger),
    _DebuggerTab.breakpoints => BreakpointsPanel(debugger: widget.debugger),
    _DebuggerTab.registers => RegistersPanel(debugger: widget.debugger),
  };

  @override
  Widget build(BuildContext context) {
    final tabs = <_DebuggerTab>[
      _DebuggerTab.stack,
      _DebuggerTab.breakpoints,
      if (widget.debugger.showsRegisters) _DebuggerTab.registers,
    ];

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
                    for (var i = 0; i < tabs.length; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(child: _tabButton(tabs[i])),
                    ],
                  ],
                ),
              ),
              // Active panel
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: _selectedPanel(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
