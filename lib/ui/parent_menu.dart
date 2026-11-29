import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Calls [onHeld] after the finger has stayed down for [duration]. Shorter
/// presses are left to other gestures (a tap still counts for the lesson).
class HoldDetector extends StatelessWidget {
  const HoldDetector({super.key, required this.duration, required this.onHeld, this.child});
  final Duration duration;
  final VoidCallback onHeld;
  final Widget? child;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(duration: duration),
            (r) => r.onLongPress = onHeld,
          ),
        },
        child: child,
      );
}

/// The hidden parent menu: language picker and a hold-to-reset button.
class ParentMenu extends StatelessWidget {
  const ParentMenu({
    super.key,
    required this.strings,
    required this.language,
    required this.onLanguage,
    required this.onReset,
    required this.onClose,
    this.resetDone = false,
  });

  /// Labels in the current language (`assets/i18n/<lang>/ui.json`).
  final Map<String, String> strings;
  final String language;
  final ValueChanged<String> onLanguage;
  final VoidCallback onReset;
  final VoidCallback onClose;
  final bool resetDone;

  /// Each language is named in its own language.
  static const languages = {'pt-BR': 'Português (Brasil)', 'en': 'English', 'ja': '日本語'};

  static const _ink = Color(0xFF263238);
  static const _accent = Color(0xFF1E88E5);

  String _t(String key) => strings[key] ?? '';

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xE6FFFFFF),
      child: SafeArea(
        child: DefaultTextStyle(
          style: const TextStyle(color: _ink, fontSize: 20, decoration: TextDecoration.none),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(_t('menuTitle'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 24),
                    Text(_t('language')),
                    const SizedBox(height: 8),
                    for (final e in languages.entries)
                      _Button(
                        key: Key('language-${e.key}'),
                        label: e.value,
                        selected: e.key == language,
                        onTap: () => onLanguage(e.key),
                      ),
                    const SizedBox(height: 24),
                    HoldDetector(
                      key: const Key('reset-progress'),
                      duration: const Duration(seconds: 3),
                      onHeld: onReset,
                      child: _Box(
                        color: const Color(0xFFFFEBEE),
                        border: const Color(0xFFE53935),
                        child: Text(resetDone ? _t('resetDone') : _t('resetHold'),
                            textAlign: TextAlign.center),
                      ),
                    ),
                    const SizedBox(height: 24),
                    _Button(key: const Key('close-menu'), label: _t('close'), onTap: onClose),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({super.key, required this.label, required this.onTap, this.selected = false});
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: _Box(
            color: selected ? const Color(0xFFE3F2FD) : const Color(0xFFFFFFFF),
            border: selected ? ParentMenu._accent : const Color(0xFFB0BEC5),
            child: Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
          ),
        ),
      );
}

class _Box extends StatelessWidget {
  const _Box({required this.color, required this.border, required this.child});
  final Color color, border;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 56),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: border, width: 2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: child,
      );
}
