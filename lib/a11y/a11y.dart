// Accessibility building blocks shared by every screen (ADR-003 §6).
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../theme/metrics.dart';

/// The phone's own reduce-motion setting: bounces, breathing and pulses
/// become still pictures (spec v6 "Motion").
bool reduceMotion(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// One tappable control = one semantics node with a tap action and a label
/// (LIO-41: the touch area is what is measured, not the drawing). The child
/// is drawn without its own semantics. Presses move it down like a real
/// button (style rule 4). A disabled control keeps its node, marked
/// disabled, with no tap action.
class Tappable extends StatefulWidget {
  const Tappable({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.enabled = true,
    this.selected,
    this.press = true,
    this.sortKey,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final bool enabled;
  final bool? selected;

  /// Move down while pressed.
  final bool press;
  final SemanticsSortKey? sortKey;

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    final pressed = _down && widget.press && !reduceMotion(context);
    return Semantics(
      container: true,
      button: true,
      enabled: widget.enabled,
      selected: widget.selected,
      label: widget.label,
      sortKey: widget.sortKey,
      onTap: active ? widget.onTap : null,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: active ? (_) => _set(true) : null,
          onTapUp: active ? (_) => _set(false) : null,
          onTapCancel: active ? () => _set(false) : null,
          onTap: active ? widget.onTap : null,
          child: Transform.translate(
            offset: Offset(0, pressed ? Metrics.lipPressed : 0),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
