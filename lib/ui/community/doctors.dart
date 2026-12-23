/// Doctors (index.html #doctors, js/community/doctors.js): a doctor asks for the verified badge, then sees
/// where the request stands; and the verified doctors. The app's owner's moderation (#mod): the doctors'
/// requests to approve or reject, the reported posts (hide them, block who wrote them) and the doctors (take
/// their badge back).
library;

import 'dart:ui' show SemanticsValidationResult;

import 'package:material_ui/material_ui.dart';

import '../../community/community.dart';
import '../../core/community.dart' show cleanStr, personOfKey;
import '../../core/core.dart' show cutUnits;
import '../icons.dart';
import '../router.dart' show openUser;
import '../scope.dart';
import '../sub_page.dart';
import '../theme.dart';
import '../widgets.dart';
import 'people.dart';

/// The request's fields (#drForm): the input's id, its words, the most it keeps (maxlength), what the phone
/// may fill it with (autocomplete), and the request's field.
const _fields = [
  ('drName', 'dr.name', 80, AutofillHints.name, 'name'),
  ('drSpec', 'dr.spec', 60, null, 'spec'),
  ('drCountry', 'dr.country', 60, AutofillHints.countryName, 'country'),
  ('drReg', 'dr.reg', 40, null, 'reg'),
];

class DoctorsPage extends StatefulWidget {
  const DoctorsPage({super.key});

  @override
  State<DoctorsPage> createState() => _DoctorsPageState();
}

class _DoctorsPageState extends State<DoctorsPage> {
  final _input = {for (final f in _fields) f.$1: TextEditingController()};
  final _focus = {for (final f in _fields) f.$1: FocusNode()};

  /// The field found empty at the last try (aria-invalid), told to screen readers until the next.
  String? _empty;
  bool _sending = false;

  @override
  void dispose() {
    for (final c in _input.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  /// Every field is needed: the first empty one is marked and takes the focus; else the request goes.
  Future<void> _send() async {
    if (_sending) return;
    final empty = [for (final f in _fields) if (cleanStr(_input[f.$1]!.text, 80).isEmpty) f.$1].firstOrNull;
    setState(() => _empty = empty);
    if (empty != null) {
      _focus[empty]!.requestFocus();
      return;
    }
    _sending = true;
    try {
      await NafasScope.read(context).community.applyDoctor({for (final f in _fields) f.$5: _input[f.$1]!.text});
    } finally {
      _sending = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final ready = com.st == ComState.ready, me = com.me;
    final isDr = me != null && com.mod.doctors.containsKey(me), asked = isDr || com.myApp != null;
    final doctors = [for (final u in com.mod.doctors.keys) if (com.people.containsKey(u)) u];
    Widget muted(String words) => Text(words, style: text(context, 16, color: c.muted));
    return NafasPage(id: 'doctors', children: [
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
          if ((ready && !com.ro) || isDr)
            Panel(key: const Key('drPanel'), children: [
              PanelHeading(context.t('dr.ask'), key: const Key('drAskT')),
              if (asked)
                _Plan(key: const Key('drState'), words: context.t(isDr ? 'dr.ok' : 'dr.pending'))
              else ...[
                Text(context.t('dr.askSub'), key: const Key('drSub'), style: text(context, 16, color: c.muted)),
                _form(context),
              ],
              Text(context.t('dr.note'), key: const Key('drNote'), style: text(context, 14, color: c.muted)),
            ]),
          Panel(key: const Key('drListPanel'), children: [
            PanelHeading(context.t('c.verified')),
            // .people: the rows 2 apart.
            Column(key: const Key('drList'), crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 2, children: [
              if (!ready)
                muted(context.t(com.waitKey))
              else if (doctors.isEmpty)
                muted(context.t('mod.none'))
              else
                for (final u in doctors) PersonRow(uid: u, line: com.mod.doctors[u]!.spec),
            ]),
          ]),
        ]),
      ),
    ]);
  }

  Widget _form(BuildContext context) {
    Widget field(int i) {
      final (id, words, max, fill, _) = _fields[i];
      final last = i == _fields.length - 1;
      return NField(
        label: context.t(words),
        focus: _focus[id],
        child: Semantics(
          validationResult: id == _empty ? SemanticsValidationResult.invalid : SemanticsValidationResult.none,
          child: TextField(
            key: Key(id),
            controller: _input[id],
            focusNode: _focus[id],
            // The registration number: autocomplete="off".
            autocorrect: id != 'drReg',
            enableSuggestions: id != 'drReg',
            autofillHints: fill == null ? null : [fill],
            inputFormatters: [Utf16Limit(max)],
            textInputAction: last ? TextInputAction.go : TextInputAction.next,
            onSubmitted: (_) => last ? _send() : _focus[_fields[i + 1].$1]!.requestFocus(),
            decoration: nInput(context),
            style: nInputText(context),
          ),
        ),
      );
    }

    // .fgrid: two equal columns 12 apart, each pair at the bottom of its row.
    Widget pair(int i) => Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 12, children: [
          Expanded(child: field(i)),
          Expanded(child: field(i + 1)),
        ]);
    return Column(key: const Key('drForm'), crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [pair(0), pair(2)]),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: NButton(key: const Key('drSend'), label: context.t('dr.send'), onPressed: _send),
      ),
    ]);
  }
}

/// Where the request stands (p.plan): words on the soft colour, in a box with round corners.
class _Plan extends StatelessWidget {
  const _Plan({super.key, required this.words});

  final String words;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(16))),
        child: Text(words, style: text(context, 16, color: c.ink)),
      ),
    );
  }
}

/// The owner's moderation. Only the owner has the row to it; anyone else finds nothing here (the web app
/// sends them back to Me).
class ModPage extends StatelessWidget {
  const ModPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    if (!com.owner) return const NafasPage(id: 'mod');
    final none = Text(context.t('mod.none'), style: text(context, 16, color: c.muted));
    final apps = [
      for (final MapEntry(key: uid, value: a) in com.apps.entries)
        if (!com.mod.doctors.containsKey(uid)) (uid, a),
    ];
    // Reported: how many reported each post, reply or story still up, and each person still in the community,
    // most first (in the order they came when as many). People blocked on this phone are in it too.
    final count = <String, int>{};
    for (final keys in com.reps.values) {
      for (final k in keys) {
        count[k] = (count[k] ?? 0) + 1;
      }
    }
    final items = com.modItems;
    final stories = {
      for (final p in com.modPeople.values)
        for (final s in p.stories) s.key: (p, s),
    };
    int most((int, Object, int) a, (int, Object, int) b) => a.$3 != b.$3 ? b.$3 - a.$3 : a.$1 - b.$1;
    final reported = [
      for (final (i, MapEntry(key: k, value: n)) in count.entries.indexed)
        if (items[k] case final x?)
          (i, (key: k, uid: x.uid, name: x.nick, text: x.text, story: false), n)
        else if (stories[k] case (final p, final s)?)
          (i, (key: k, uid: p.uid, name: p.name, text: s.story.text, story: true), n),
    ]..sort(most);
    final reportedPeople = [
      for (final (i, MapEntry(key: k, value: n)) in count.entries.indexed)
        if (personOfKey(k) case final uid?)
          if (com.modPeople[uid] case final p?) (i, p, n),
    ]..sort(most);
    final doctors = com.mod.doctors.entries.toList();
    Widget list(String id, List<Widget> rows) => Column(
        key: Key(id), crossAxisAlignment: CrossAxisAlignment.stretch, children: rows.isEmpty ? [none] : rows);
    return NafasPage(id: 'mod', children: [
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Panel(key: const Key('modPanel'), children: [
          PanelHeading(context.t('mod.title'), key: const Key('modT')),
          _SubHeading(context.t('mod.requests'), key: const Key('modReqT')),
          Text(context.t('mod.verify'), key: const Key('modVerify'), style: text(context, 14, color: c.muted)),
          list('modReq', [
            for (final (i, (uid, a)) in apps.indexed)
              _Item(id: 'req-$uid', first: i == 0, children: [
                _words(context, a.name, 'reqName-$uid', weight: FontWeight.w700),
                if ([a.spec, a.country].where((s) => s.isNotEmpty).join(' · ') case final sub when sub.isNotEmpty)
                  _words(context, sub, 'reqSub-$uid', color: c.muted),
                _words(context, '${context.t('dr.reg')}: ${a.reg}', 'reqReg-$uid'),
                _Buttons(children: [
                  NButton(
                      key: Key('approve-$uid'),
                      label: context.t('mod.approve'),
                      minHeight: 40,
                      onPressed: () => com.approve(uid)),
                  NButton(
                      key: Key('reject-$uid'),
                      label: context.t('mod.reject'),
                      kind: ButtonKind.ghost,
                      minHeight: 40,
                      onPressed: () => com.reject(uid)),
                ]),
              ]),
          ]),
          _SubHeading(context.t('mod.reports'), key: const Key('modRepT')),
          list('modRep', [
            for (final (i, (_, x, n)) in reported.indexed)
              _Item(id: 'rep-${x.key}', first: i == 0, children: [
                _Reporter(id: x.key, uid: x.uid, name: x.name, times: n),
                if (x.story)
                  Text(context.t('c.story'),
                      key: Key('repStory-${x.key}'), style: text(context, 14, color: c.muted)),
                _words(context, cutUnits(x.text, 300), 'repText-${x.key}'),
                _Buttons(children: [
                  NButton(
                      key: Key('hide-${x.key}'),
                      label: context.t('mod.hide'),
                      kind: ButtonKind.ghost,
                      minHeight: 40,
                      onPressed: () => com.hide(x.key)),
                  if (x.uid != com.me)
                    NButton(
                        key: Key('ban-${x.key}'),
                        label: context.t('mod.ban'),
                        kind: ButtonKind.danger,
                        minHeight: 40,
                        onPressed: () => com.ban(x.uid)),
                ]),
              ]),
          ]),
          _SubHeading(context.t('mod.people'), key: const Key('modPplT')),
          list('modPpl', [
            for (final (i, (_, p, n)) in reportedPeople.indexed)
              _Item(id: 'ppl-${p.uid}', first: i == 0, children: [
                _Reporter(id: p.uid, prefix: 'ppl', uid: p.uid, name: p.name, times: n),
                if (p.bio.isNotEmpty) _words(context, p.bio, 'pplBio-${p.uid}', color: c.muted),
                _Buttons(children: [
                  NButton(
                      key: Key('pplView-${p.uid}'),
                      label: context.t('c.viewProfile'),
                      kind: ButtonKind.ghost,
                      minHeight: 40,
                      onPressed: () => openUser(context, p.uid)),
                  if (p.uid != com.me)
                    NButton(
                        key: Key('banp-${p.uid}'),
                        label: context.t('mod.ban'),
                        kind: ButtonKind.danger,
                        minHeight: 40,
                        onPressed: () => com.ban(p.uid)),
                ]),
              ]),
          ]),
          _SubHeading(context.t('com.dr'), key: const Key('modDrT')),
          list('modDr', [
            for (final (i, MapEntry(key: uid, value: d)) in doctors.indexed)
              _Item(id: 'dr-$uid', first: i == 0, children: [
                _words(context, d.name, 'drName-$uid', weight: FontWeight.w700),
                if (d.spec.isNotEmpty) _words(context, d.spec, 'drSpec-$uid', color: c.muted),
                _Buttons(children: [
                  NButton(
                      key: Key('revoke-$uid'),
                      label: context.t('mod.revoke'),
                      kind: ButtonKind.ghost,
                      minHeight: 40,
                      onPressed: () => com.revoke(uid)),
                ]),
              ]),
          ]),
        ]),
      ),
    ]);
  }

  /// Someone's words on their own line, running their own way (dir="auto"), long words broken anywhere.
  static Widget _words(BuildContext context, String words, String id, {FontWeight? weight, Color? color}) => Text(
        words,
        key: Key(id),
        textDirection: autoDir(context, words),
        style: text(context, 16,
            weight: weight ?? FontWeight.w400, color: color ?? NafasColors.of(context).ink),
      );
}

/// A part's title in the panel (h3): the display face, bold, 1.17 times the text.
class _SubHeading extends StatelessWidget {
  const _SubHeading(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: BalancedText(words,
            textAlign: TextAlign.start,
            style: display(context, 18.72, weight: FontWeight.w700, color: NafasColors.of(context).ink)),
      );
}

/// One thing to moderate (.modI): its lines 6 apart, 12 above and under, a line over all but the first.
class _Item extends StatelessWidget {
  const _Item({required this.id, required this.first, required this.children});

  final String id;
  final bool first;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        key: Key(id),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration:
            BoxDecoration(border: first ? null : Border(top: BorderSide(color: NafasColors.of(context).line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: children),
      );
}

/// The item's buttons (.btns): 10 apart, on more lines when they don't fit.
class _Buttons extends StatelessWidget {
  const _Buttons({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 10, runSpacing: 10, children: children);
}

/// Who wrote a reported post (.cmWho): their picture, then their nickname with the flag and how many
/// reported it.
class _Reporter extends StatelessWidget {
  const _Reporter({required this.id, required this.uid, required this.name, required this.times, this.prefix = 'rep'});

  /// What was reported (a post's, reply's or story's key, or a person's id): keys `<prefix>Av-<id>` and
  /// `<prefix>Who-<id>`.
  final String id, prefix;
  final String uid, name;
  final int times;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final name = this.name.isNotEmpty ? this.name : '…';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      KeyedSubtree(key: Key('${prefix}Av-$id'), child: ComAvatar(uid: uid, name: this.name)),
      Text.rich(
        key: Key('${prefix}Who-$id'),
        TextSpan(children: [
          // b dir="auto": the nickname runs its own way, whatever the line does.
          TextSpan(text: '\u2068$name\u2069', style: const TextStyle(fontWeight: FontWeight.w700)),
          WidgetSpan(
            alignment: PlaceholderAlignment.aboveBaseline,
            baseline: TextBaseline.alphabetic,
            child: Svg(Glyph.flag, size: 16, color: c.muted),
          ),
          TextSpan(text: ' ${context.fmtInt(times)}', style: TextStyle(color: c.muted)),
        ]),
        style: text(context, 16, color: c.ink),
      ),
    ]);
  }
}
