/// A short line at the bottom of the screen, over every page (base.js toast, #toast in index.html).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'widgets.dart';

/// What a toast's button says and does, such as Undo.
typedef ToastAction = ({String label, VoidCallback onTap});

/// Shows [message] for 3.2 s, or 6 s with an [action], whose button also closes it. A new toast takes
/// the place of the last. Nothing shows outside a [ToastHost].
void showToast(BuildContext context, String message, {ToastAction? action}) =>
    context.findAncestorStateOfType<_ToastHostState>()?._show(message, action);

/// Holds the toast over [child], every page and window: above the tab bar and the phone's own bar, or
/// just above the keyboard while it is open (css/base.css html.kb #toast).
class ToastHost extends StatefulWidget {
  const ToastHost({super.key, required this.child});

  final Widget child;

  @override
  State<ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<ToastHost> {
  ({String message, ToastAction? action})? _toast;
  Timer? _timer;

  void _show(String message, ToastAction? action) {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: action == null ? 3200 : 6000), _hide);
    setState(() => _toast = (message: message, action: action));
  }

  void _hide() {
    _timer?.cancel();
    if (mounted) setState(() => _toast = null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final toast = _toast;
    final mq = MediaQuery.of(context);
    final keyboard = mq.viewInsets.bottom;
    return Stack(fit: StackFit.expand, children: [
      widget.child,
      if (toast != null)
        Positioned(
          left: 16,
          right: 16,
          bottom: keyboard > 0 ? keyboard + 16 : 78 + mq.padding.bottom,
          child: Center(child: _ToastBox(message: toast.message, action: toast.action, onAction: _hide)),
        ),
    ]);
  }
}

/// The toast itself: the ink colour with the page colour's words (#toast), and its button (#toastUndo).
class _ToastBox extends StatelessWidget {
  const _ToastBox({required this.message, required this.action, required this.onAction});

  final String message;
  final ToastAction? action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final action = this.action;
    return Semantics(
      key: const Key('toast'),
      container: true,
      liveRegion: true,
      child: Material(
        type: MaterialType.transparency,
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 10, 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: Text(message, style: text(context, 16, weight: FontWeight.w500, color: c.bg))),
              if (action != null) ...[
                const SizedBox(width: 12),
                Pressable(
                  onTap: () {
                    action.onTap();
                    onAction();
                  },
                  radius: BorderRadius.circular(8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 40),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Center(
                        widthFactor: 1,
                        child: Text(action.label,
                            style: text(context, 16, weight: FontWeight.w700, color: c.bg)
                                .copyWith(decoration: TextDecoration.underline, decorationColor: c.bg)),
                      ),
                    ),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
