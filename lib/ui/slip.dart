/// The "I smoked" window (#slipDlg, js/features/sos.js): how many (1 to 200) and what set it off, then
/// the slip saved and on we go, or saved and the counter started again from now.
library;

import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import 'icons.dart';
import 'pickers.dart';
import 'scope.dart';
import 'theme.dart';
import 'toast.dart';
import 'widgets.dart';

/// Opens the window anew: 1 cigarette and no trigger.
Future<void> openSlip(BuildContext context) => showNDialog<void>(context, (context) => const _Slip());

class _Slip extends StatefulWidget {
  const _Slip();

  @override
  State<_Slip> createState() => _SlipState();
}

class _SlipState extends State<_Slip> {
  var _count = 1;
  String? _trigger;

  void _step(int by) => setState(() => _count = (_count + by).clamp(1, 200));

  /// Saves the slip (with no trigger key when none is picked) and closes; with [restart] the counter
  /// starts again from now.
  void _save({bool restart = false}) {
    final store = NafasScope.read(context).store;
    showToast(context, context.t(restart ? 'toast.restart' : 'toast.slip'));
    Navigator.pop(context);
    store.record('slip', count: _count, trigger: _trigger);
    if (restart) store.restart();
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final muted = text(context, 16, color: c.muted);
    return NDialog(
      title: context.t('slip.title'),
      children: [
        Text(context.t('slip.sub'), style: muted),
        Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 16, children: [
          _StepButton(key: const Key('slipMinus'), label: '−', onTap: () => _step(-1)),
          _Count(key: const Key('slipCount'), value: _count),
          _StepButton(key: const Key('slipPlus'), label: '+', onTap: () => _step(1)),
        ]),
        Text(context.t('slip.count'), textAlign: TextAlign.center, style: muted),
        Text(context.t('trig.q'), style: text(context, 14, weight: FontWeight.w600, color: c.muted)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final id in triggers)
            NChip(
              key: Key('trig-$id'),
              label: context.t('trig.$id'),
              icon: Glyph.triggers[id],
              selected: _trigger == id,
              onTap: () => setState(() => _trigger = _trigger == id ? null : id),
            ),
        ]),
        NButton(key: const Key('slipSave'), label: context.t('slip.save'), onPressed: _save),
        NButton(
          key: const Key('slipRestart'),
          label: context.t('slip.restart'),
          kind: ButtonKind.ghost,
          onPressed: () => _save(restart: true),
        ),
        LinkButton(
            key: const Key('slipCancel'), label: context.t('slip.cancel'), onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

/// .stepper button: a 52 px circle on the card colour, its sign in the display font.
class _StepButton extends StatelessWidget {
  const _StepButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    const round = BorderRadius.all(Radius.circular(26));
    return Pressable(
      onTap: onTap,
      radius: round,
      child: Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.card, border: Border.all(color: c.line), borderRadius: round),
        child: Text(label, style: display(context, 24, color: c.ink, tracking: 0, height: 1, rtlHeight: null)),
      ),
    );
  }
}

/// .stepper output: the count, 40 px, at least two digits wide.
class _Count extends StatelessWidget {
  const _Count({super.key, required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    final style = display(context, 40, color: NafasColors.of(context).ink, tracking: 0, height: displayNormal(40),
            rtlHeight: null)
        .copyWith(fontFeatures: tabular);
    // min-width: 2ch: two of the font's own zeros (Chromium measures ch without tabular-nums).
    final zero = TextPainter(
      text: TextSpan(text: '0', style: style.copyWith(fontFeatures: const [])),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final ch = zero.width;
    zero.dispose();
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: 2 * ch),
      child: Semantics(
        liveRegion: true,
        child: Text(context.fmtInt(value), textAlign: TextAlign.center, style: style),
      ),
    );
  }
}
