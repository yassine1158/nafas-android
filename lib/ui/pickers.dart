/// The pop-up pickers (the web app's `<dialog>`s): the language (#langDlg) and the currency
/// (#curDlg, js/features/currency.js). Back closes them first.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'widgets.dart';

/// Shows [builder]'s dialog over a dimmed screen (dialog::backdrop), fading in.
Future<T?> showNDialog<T>(BuildContext context, WidgetBuilder builder) {
  final fade = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: const Color(0x99050E2E),
    transitionDuration: fade,
    pageBuilder: (context, _, _) => AnnotatedRegion(value: bandBars, child: Builder(builder: builder)),
    transitionBuilder: (context, a, _, child) => FadeTransition(opacity: a, child: child),
  );
}

/// A dialog's card: the page colour, round corners, a deep shadow, at most 420 wide and clear of the
/// screen's edges and the keyboard. [title] (h2, its lines balanced) comes first, under [icon] if there
/// is one. Like a modal `<dialog>`, it is never
/// wider than the screen less 38 px (the browser's max-width: calc(100% - 6px - 2em)), and when it is
/// taller than the room its content scrolls, padding and all (overflow: auto).
class NDialog extends StatelessWidget {
  const NDialog({
    super.key,
    required this.title,
    required this.children,
    this.padding = const EdgeInsets.all(22),
    this.maxHeight = double.infinity,
    this.gap = 14,
    this.scroll = true,
    this.icon,
    this.center = false,
    this.titleKey,
  });

  final String title;
  final List<Widget> children;
  final EdgeInsets padding;
  final double maxHeight;
  final double gap;

  /// False for a window that fits its content itself (a Flexible list in [children]).
  final bool scroll;

  /// A picture above the title, in the middle (.winI).
  final Widget? icon;

  /// The title in the middle.
  final bool center;
  final Key? titleKey;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final media = MediaQuery.of(context);
    // Between the system bars (and above the keyboard), and like a browser's dialog never taller than
    // what is shown less 38 px (max-height: calc(100% - 6px - 2em)).
    final shown = media.size.height - media.viewInsets.bottom;
    final room = math.min(shown - media.padding.vertical, shown - 38);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        if (icon case final icon?) Center(child: icon),
        Semantics(
          header: true,
          child: BalancedText(title,
              key: titleKey,
              style: display(context, 19, color: c.ink),
              textAlign: center ? TextAlign.center : TextAlign.start),
        ), // h2
        ...children,
      ],
    );
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom) + media.padding,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: math.min(420, media.size.width - 38),
            maxHeight: math.max(0, math.min(maxHeight, room)),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: const BorderRadius.all(Radius.circular(22)),
                boxShadow: [cssShadow(0, 30, 80, -20, const Color.fromRGBO(3, 10, 40, .5))],
              ),
              child: scroll
                  ? SingleChildScrollView(padding: padding, child: content)
                  : Padding(padding: padding, child: content),
            ),
          ),
        ),
      ),
    );
  }
}

/// The ten languages; picking one changes the app's language at once.
Future<void> showLangPicker(BuildContext context) => showNDialog<void>(context, (context) {
      final scope = NafasScope.of(context);
      return NDialog(
        title: context.t('ob.lang.title'),
        children: [
          LayoutBuilder(builder: (context, box) {
            // .langs: as many 128 px columns as fit, 8 apart.
            final cols = math.max(1, ((box.maxWidth + 8) / 136).floor());
            final w = (box.maxWidth - 8 * (cols - 1)) / cols;
            return Wrap(spacing: 8, runSpacing: 8, children: [
              for (final l in I18n.langs)
                SizedBox(
                  width: w,
                  child: _LangButton(
                    key: Key('lang-${l.code}'),
                    code: l.code,
                    label: l.label,
                    on: l.code == scope.store.lang,
                    onTap: () {
                      scope.store.pickLang(l.code);
                      Navigator.pop(context);
                    },
                  ),
                ),
            ]);
          }),
          LinkButton(label: context.t('sos.close'), onPressed: () => Navigator.pop(context)),
        ],
      );
    });

class _LangButton extends StatelessWidget {
  const _LangButton({super.key, required this.code, required this.label, required this.on, required this.onTap});

  final String code;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    const radius = BorderRadius.all(Radius.circular(14));
    return Pressable(
      onTap: onTap,
      toggled: on,
      radius: radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? c.teal : c.bg,
          border: Border.all(color: on ? c.teal : c.line, width: 1.5),
          borderRadius: radius,
        ),
        // Each name in its own script and direction (lang and dir on the web's buttons).
        child: Text(label,
            textDirection: I18n.dir(code),
            textAlign: TextAlign.center,
            style: display(context, 17, color: on ? c.onTeal : c.ink, height: 1.2, tracking: 0)),
      ),
    );
  }
}

/// Every currency, searchable by code or name; gives the code picked, or null.
Future<String?> showCurrencyPicker(BuildContext context, {required String chosen}) =>
    showNDialog<String>(context, (context) => _CurrencyPicker(chosen: chosen));

class _CurrencyPicker extends StatefulWidget {
  const _CurrencyPicker({required this.chosen});

  final String chosen;

  @override
  State<_CurrencyPicker> createState() => _CurrencyPickerState();
}

class _CurrencyPickerState extends State<_CurrencyPicker> {
  final _query = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = NafasScope.of(context);
    final names = scope.formats.names;
    final lang = scope.store.lang;
    final chosen = widget.chosen;
    // Rows (a code and its key) and headings (a text), as renderCurList made them.
    final rows = <(String?, String)>[];
    if (_query.text.trim().isEmpty) {
      rows.add((null, context.t('cur.suggested')));
      for (final c in names.suggested(chosen, scope.store.deviceLangs)) {
        rows.add((c, 'cur-$c'));
      }
      rows.add((null, context.t('cur.all')));
      for (final c in names.all(chosen)) {
        rows.add((c, 'all-$c'));
      }
    } else {
      for (final c in names.search(_query.text, lang, chosen: chosen)) {
        rows.add((c, 'cur-$c'));
      }
    }
    final c = NafasColors.of(context);
    return NDialog(
      title: context.t('f.currency'),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
      // dialog.curD: at most 640 high, its content (.in) at most 600: 600 and the padding.
      maxHeight: 628,
      gap: 10,
      scroll: false,
      children: [
        FocusRing(
          focus: _focus,
          child: TextField(
            key: const Key('curQ'),
            controller: _query,
            focusNode: _focus,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.search,
            style: nInputText(context),
            decoration: nInput(context, hint: context.t('cur.search')),
          ),
        ),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 200),
            child: rows.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    child: Text(context.t('cur.none'), style: text(context, 16, color: c.muted)),
                  )
                : ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final (code, key) = rows[i];
                      if (code == null) return _Heading(key);
                      return _CurrencyRow(
                        key: Key(key),
                        code: code,
                        name: names.name(code, lang),
                        symbol: names.symbol(code, lang),
                        on: code == chosen,
                        onTap: () => Navigator.pop(context, code),
                      );
                    },
                  ),
          ),
        ),
        LinkButton(label: context.t('pf.cancel'), onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

/// .curList h3: small capitals in the muted colour.
class _Heading extends StatelessWidget {
  const _Heading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Semantics(
          header: true,
          child: Text(upper(label, NafasScope.of(context).store.lang),
              style: text(context, 13, weight: FontWeight.w600, color: NafasColors.of(context).muted, height: 1.2)
                  .copyWith(letterSpacing: Directionality.of(context) == TextDirection.rtl ? 0 : .06 * 13)),
        ),
      );
}

/// .cur: the code, the name, and the symbol when it is not the code.
class _CurrencyRow extends StatelessWidget {
  const _CurrencyRow({
    super.key,
    required this.code,
    required this.name,
    required this.symbol,
    required this.on,
    required this.onTap,
  });

  final String code;
  final String name;
  final String symbol;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final fg = on ? c.teal : c.ink;
    const radius = BorderRadius.all(Radius.circular(12));
    return Pressable(
      onTap: onTap,
      toggled: on,
      radius: radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: on ? c.soft : null, borderRadius: radius),
        child: Row(spacing: 12, children: [
          SizedBox(width: 51, child: Text(code, style: display(context, 15, color: fg, height: 1.2, tracking: 0))),
          Expanded(child: Text(name.isEmpty ? code : name, style: text(context, 15, color: fg, height: 1.3))),
          if (symbol.isNotEmpty)
            Text(symbol, textDirection: TextDirection.ltr, style: text(context, 14, color: c.muted, height: 1.3)),
        ]),
      ),
    );
  }
}

/// [s] in capitals as CSS text-transform wrote it for the page's language: Turkish dots its I.
String upper(String s, String lang) => (lang == 'tr' ? s.replaceAll('i', 'İ') : s).toUpperCase();
