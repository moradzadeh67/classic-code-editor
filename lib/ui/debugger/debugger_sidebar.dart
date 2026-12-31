import 'package:material_ui/material_ui.dart';

import '../../services/base_debugger.dart';
import '../../services/bytes_service.dart';
import '../../services/theme_service.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import 'breakpoints_panel.dart';
import 'bytes_panel.dart';
import 'call_stack_panel.dart';
import 'registers_panel.dart';

/// The panels the debugger sidebar can show.
///
/// Stored as an enum (not an index) so the selection can be validated when the
/// sidebar is handed another debugger (for example `.s` <-> `.c` tab switch).
enum _DebuggerTab { stack, breakpoints, registers, bytes }

class DebuggerSidebar extends StatefulWidget {
  final BaseDebugger debugger;

  /// Sidebar width in logical pixels, dragged wider or narrower by its
  /// splitter; PanelLayout may pass a smaller value when room is short.
  final double width;

  /// The Bytes tab's request, owned by the shell. When null the sidebar keeps
  /// its own, which is not attached to any debugger.
  final BytesService? bytesService;

  /// A Call Stack row with a source line was clicked: the shell opens it.
  final void Function(String path, int line)? onOpenFrame;

  const DebuggerSidebar({
    super.key,
    required this.debugger,
    this.width = 240,
    this.bytesService,
    this.onOpenFrame,
  });

  @override
  State<DebuggerSidebar> createState() => _DebuggerSidebarState();
}

class _DebuggerSidebarState extends State<DebuggerSidebar> {
  late _DebuggerTab _selectedTab;

  final BytesService _ownBytes = BytesService();
  BytesService get _bytes => widget.bytesService ?? _ownBytes;

  /// The tab a debugger shows first: Registers for register debuggers, Call
  /// Stack for every other language.
  _DebuggerTab get _defaultTab => widget.debugger.showsRegisters
      ? _DebuggerTab.registers
      : _DebuggerTab.stack;

  bool _isAvailable(_DebuggerTab tab) => switch (tab) {
    _DebuggerTab.registers => widget.debugger.showsRegisters,
    _DebuggerTab.bytes => widget.debugger.supportsBytes,
    _DebuggerTab.stack || _DebuggerTab.breakpoints => true,
  };

  @override
  void initState() {
    super.initState();
    _selectedTab = _defaultTab;
  }

  @override
  void dispose() {
    _ownBytes.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant DebuggerSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A register debugger taking over (or leaving) has another default tab.
    // A debugger without the Bytes view, or any tab it does not offer, falls
    // back to the default too.
    if (oldWidget.debugger.showsRegisters != widget.debugger.showsRegisters ||
        !_isAvailable(_selectedTab)) {
      _selectedTab = _defaultTab;
    }
  }

  /// The label of [tab] in a tab slot [slotWidth] wide: the full word when it
  /// fits, otherwise the short one. Only Breakpoints has a full and a short
  /// form; the rest are short already.
  String _tabLabel(_DebuggerTab tab, double slotWidth) => switch (tab) {
    _DebuggerTab.stack => 'Stack',
    _DebuggerTab.breakpoints =>
      _textFits('Breakpoints', slotWidth) ? 'Breakpoints' : 'Brks',
    _DebuggerTab.registers => 'Regs',
    _DebuggerTab.bytes => 'Bytes',
  };

  /// Whether [text] in the tab style fits in [slotWidth], with room for the
  /// tab's own padding and border.
  bool _textFits(String text, double slotWidth) {
    const double chrome = 12;
    final painter = TextPainter(
      text: TextSpan(text: text, style: PanelText.body),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    return painter.width + chrome <= slotWidth;
  }

  String _tooltip(_DebuggerTab tab) => switch (tab) {
    _DebuggerTab.stack => 'Call Stack',
    _DebuggerTab.breakpoints => 'Breakpoints',
    _DebuggerTab.registers => 'Registers',
    _DebuggerTab.bytes => 'Bytes of memory',
  };

  Widget _tabButton(_DebuggerTab tab) {
    return RetroButton(
      isPressed: _selectedTab == tab,
      onPressed: () => setState(() => _selectedTab = tab),
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      child: LayoutBuilder(
        builder: (context, constraints) => Tooltip(
          message: _tooltip(tab),
          child: Text(
            _tabLabel(tab, constraints.maxWidth),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PanelText.body,
          ),
        ),
      ),
    );
  }

  Widget _selectedPanel() => switch (_selectedTab) {
    _DebuggerTab.stack => CallStackPanel(
      debugger: widget.debugger,
      onOpenFrame: widget.onOpenFrame,
    ),
    _DebuggerTab.breakpoints => BreakpointsPanel(debugger: widget.debugger),
    _DebuggerTab.registers => RegistersPanel(debugger: widget.debugger),
    _DebuggerTab.bytes => BytesPanel(debugger: widget.debugger, bytes: _bytes),
  };

  @override
  Widget build(BuildContext context) {
    final tabs = <_DebuggerTab>[
      _DebuggerTab.stack,
      _DebuggerTab.breakpoints,
      if (widget.debugger.showsRegisters) _DebuggerTab.registers,
      if (widget.debugger.supportsBytes) _DebuggerTab.bytes,
    ];

    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        return Container(
          width: widget.width,
          decoration: RetroBorder.panel(
            backgroundColor: PanelText.debuggerFrame,
            raised: true,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Title / Header
              Container(
                height: PanelText.titleBarHeight,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                color: PanelText.debuggerHeader,
                alignment: Alignment.centerLeft,
                child: Text(
                  'DEBUGGER',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PanelText.title.copyWith(
                    color: PanelText.debuggerHeaderText,
                  ),
                ),
              ),
              // Sub-tabs for Debugger panels
              Container(
                padding: const EdgeInsets.all(4),
                color: PanelText.debuggerFrame,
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
