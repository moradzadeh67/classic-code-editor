import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import 'retro_colors.dart';
import 'retro_border.dart';

/// Height shared by the small action buttons in a panel header (the Console's
/// Copy All / Copy Errors / Clear and the File Explorer's Open Folder...), so
/// they can never drift apart by a stray number.
const double kRetroHeaderButtonHeight = 22;

/// A retro (3D raised / sunken) push button.
///
/// Height defaults to the authentic VCL tool-button height (22px) or can be customized.
/// Sharp corners only ([RetroBorder] uses [BorderRadius.zero]).
class RetroButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final bool isPressed;
  final EdgeInsetsGeometry padding;
  final double? height;

  /// Asks for a shadow where panels stand flat. Every button has one anyway.
  final bool shadow;

  /// Replaces the theme's shadow color, for a button on a colored band.
  final Color? shadowColor;

  /// Replaces the theme's button face, for a button that must stand out.
  final Color? faceColor;

  const RetroButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.isPressed = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
    this.height,
    this.shadow = false,
    this.shadowColor,
    this.faceColor,
  });

  @override
  State<RetroButton> createState() => _RetroButtonState();
}

class _RetroButtonState extends State<RetroButton>
    with
        SingleTickerProviderStateMixin<RetroButton>,
        RetroPressMixin<RetroButton> {
  @override
  bool get latchedDown => widget.isPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final buttonHeight = widget.height ?? kRetroHeaderButtonHeight;
    // Buttons cast a shadow in every brutalist theme, also where panels only
    // do on request.
    final shadow =
        widget.shadow || ThemeService.instance.colors.frame.shadowsOnRequest;

    return GestureDetector(
      onTapDown: enabled ? (_) => pressDown() : null,
      onTapUp: enabled
          ? (_) {
              pressUp();
              widget.onPressed?.call();
            }
          : null,
      onTapCancel: enabled ? pressUp : null,
      child: AnimatedBuilder(
        animation: pressAnimation,
        builder: (context, _) => Container(
          constraints: BoxConstraints.tightFor(height: buttonHeight),
          padding: widget.padding,
          decoration: pressDecoration(
            RetroBorder.raised(
              backgroundColor: widget.faceColor,
              shadow: shadow,
              shadowColor: widget.shadowColor,
            ),
            RetroBorder.pressed(
              backgroundColor: widget.faceColor,
              shadow: shadow,
              shadowColor: widget.shadowColor,
            ),
          ),
          child: DefaultTextStyle(
            style: TextStyle(
              fontSize: 12.0,
              fontWeight: FontWeight.w500,
              fontFamily: 'Arial',
              height: 1.2,
              color: enabled ? RetroColors.text : RetroColors.shadow,
            ),
            child: Center(
              widthFactor: 1.0,
              child: Transform.translate(
                offset: pressOffset(
                  RetroBorder.contentShift(shadow: shadow),
                  RetroBorder.contentShift(pressed: true, shadow: shadow),
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
