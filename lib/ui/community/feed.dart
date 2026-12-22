/// The community's feed page (index.html section community, js/community/feed.js renderFeed): what it
/// says while it is off or loading, the account card until you are signed in, the rules and a nickname
/// box until you join, a note when nothing can be written, and a word when there are no posts.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../community/community.dart';
import '../../core/community.dart' show Lim, cleanStr;
import '../scope.dart';
import '../sub_page.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account.dart';

class CommunityPage extends StatelessWidget {
  const CommunityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final st = com.st, ready = st == ComState.ready;
    final wait = st == ComState.off || st == ComState.signin || (ready && !com.slow)
        ? ''
        : context.t(com.slow || st == ComState.error ? 'com.slow' : 'com.loading');
    return NafasPage(id: 'community', maxWidth: 620, children: [
      // .ig: 14 px under the bar.
      const SizedBox(height: 14),
      if (st == ComState.off) ComNote(key: const Key('cmOff'), words: context.t('com.offApp')),
      if (wait.isNotEmpty)
        Semantics(
          liveRegion: true,
          child: Text(wait, key: const Key('cmLoad'), style: text(context, 16, color: c.muted)),
        ),
      if (st == ComState.signin) const AccountCard(),
      if (ready && !com.ro && !com.joined) const JoinPanel(),
      if (ready && com.ro) ComNote(key: const Key('cmRO'), words: context.t('com.readOnly')),
      if (ready && com.shown().isEmpty)
        Text(context.t(com.filter == 'follow' ? 'c.noFollowPosts' : 'com.empty'),
            key: const Key('cmEmpty'), style: text(context, 16, color: c.muted)),
    ]);
  }
}

/// A note on the page's soft colour (.cmNote).
class ComNote extends StatelessWidget {
  const ComNote({super.key, required this.words});

  final String words;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(18))),
      child: Text(words, style: text(context, 16, color: c.ink)),
    );
  }
}

/// Before you join (#cmJoin): the rules, and the nickname you will be seen by. When something needs a
/// nickname first, the box takes the focus, in the middle of the screen.
class JoinPanel extends StatefulWidget {
  const JoinPanel({super.key});

  @override
  State<JoinPanel> createState() => _JoinPanelState();
}

class _JoinPanelState extends State<JoinPanel> {
  final _nick = TextEditingController();
  final _focus = FocusNode();
  final _field = GlobalKey();
  late final ValueNotifier<int> _ask = NafasScope.read(context).askNick;

  @override
  void initState() {
    super.initState();
    _ask.addListener(_asked);
  }

  @override
  void dispose() {
    _ask.removeListener(_asked);
    _nick.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _asked() {
    _focus.requestFocus();
    if (_field.currentContext case final field?) unawaited(Scrollable.ensureVisible(field, alignment: .5));
  }

  Future<void> _join() async {
    if (cleanStr(_nick.text, Lim.nick).isEmpty) {
      _focus.requestFocus();
      return;
    }
    await NafasScope.read(context).community.join(_nick.text);
  }

  @override
  Widget build(BuildContext context) => Panel(key: const Key('cmJoin'), children: [
        PanelHeading(context.t('com.rulesT')),
        Text(context.t('com.rules'), style: text(context, 16, color: NafasColors.of(context).ink)),
        NField(
          key: _field,
          label: context.t('com.nick'),
          focus: _focus,
          after: context.t('com.nickHint'),
          child: TextField(
            key: const Key('cmNick'),
            controller: _nick,
            focusNode: _focus,
            autofillHints: const [AutofillHints.nickname],
            inputFormatters: const [Utf16Limit(Lim.nick)],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _join(),
            decoration: nInput(context),
            style: nInputText(context),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: NButton(key: const Key('cmJoinBtn'), label: context.t('com.join'), onPressed: _join),
        ),
      ]);
}
