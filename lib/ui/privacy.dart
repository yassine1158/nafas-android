/// The privacy policy (Me → Privacy policy, and the join card's link): who makes the app, what stays on the
/// phone, what joining the community shares and with whom, how long it is kept and how to delete it; the
/// community's rules last. The website's privacy page says the same, from the same texts (tools/site).
library;

import 'package:material_ui/material_ui.dart';

import '../app_info.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'widgets.dart';

/// The policy's sections, in order. Section `s` is titled `priv.<s>.t` and says `priv.<s>`; the rules say the
/// join card's `com.rules`, one rule a line.
const privacySections = [
  'who', 'phone', 'com', 'dm', 'dr', 'mod', 'not', 'google', 'keep', 'safe', 'age', 'change', 'rules', //
];

/// What section [s] says in [t]'s language, with how to reach us and the deletion page filled in.
String privacyBody(String Function(String key, [Map<String, Object?>? vars]) t, String s) =>
    s == 'rules' ? t('com.rules') : t('priv.$s', {'contact': privacyContact, 'deleteUrl': deleteUrl});

/// The privacy policy: when it last changed, then a card a section. Its words can be selected and copied.
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final updated = DateTime.parse('${privacyDate}T12:00:00').millisecondsSinceEpoch;
    return NafasPage(id: 'privacy', children: [
      SelectionArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
            Text(context.t('priv.updated', {'date': context.fmtDate(updated)}),
                key: const Key('privDate'), style: text(context, 14, color: c.muted)),
            for (final s in privacySections)
              Panel(key: Key('priv-$s'), children: [
                PanelHeading(context.t('priv.$s.t'), key: Key('privT-$s')),
                if (s == 'rules')
                  const RulesList()
                else
                  Text(privacyBody(context.t, s), key: Key('privB-$s'), style: text(context, 16, color: c.ink)),
              ]),
          ]),
        ),
      ),
    ]);
  }
}

/// The community's rules (`com.rules`), one a line, each after a teal dot.
class RulesList extends StatelessWidget {
  const RulesList({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final style = text(context, 16, color: c.ink);
    final rules = [for (final r in context.t('com.rules').split('\n')) if (r.trim().isNotEmpty) r.trim()];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
      for (final (i, r) in rules.indexed)
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
          ExcludeSemantics(child: Text('•', style: style.copyWith(color: c.teal, fontWeight: FontWeight.w700))),
          Expanded(child: Text(r, key: Key('rule-$i'), style: style)),
        ]),
    ]);
  }
}
