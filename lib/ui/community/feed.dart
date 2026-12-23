/// The community's feed page (index.html section community, js/community/feed.js renderFeed): what it
/// says while it is off or loading, the account card until you are signed in, the rules and a nickname
/// box until you join, a note when nothing can be written; then the stories, the filter and the posts, or a
/// word when there are none. And a post's own page (renderPostPage).
library;

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../community/community.dart';
import '../../core/community.dart' show FeedItem, Lim, cleanStr;
import '../scope.dart';
import '../sub_page.dart';
import '../theme.dart';
import '../privacy.dart' show RulesList;
import '../widgets.dart';
import 'account.dart';
import 'post_card.dart';
import 'stories.dart';

class FeedPage extends StatelessWidget {
  const FeedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final st = com.st, ready = st == ComState.ready;
    final wait = st == ComState.off || st == ComState.signin || (ready && !com.slow)
        ? ''
        : context.t(com.slow || st == ComState.error ? 'com.slow' : 'com.loading');
    final posts = ready ? com.shown().take(60).toList() : const <FeedItem>[];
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
      if (ready) const Bleed(key: ValueKey('stories'), child: StoriesRow()),
      if (ready)
        Seg(
          key: const Key('cmFilter'),
          keyPrefix: 'f',
          stretch: false,
          items: [
            ('all', context.t('com.all')),
            ('follow', context.t('c.following')),
            ('dr', context.t('com.doctors')),
            ('saved', context.t('c.saved')),
          ],
          value: com.filter,
          onChanged: (v) => com.filter = v,
        ),
      if (ready && com.filter == 'dr')
        Text(context.t('dr.note'), key: const Key('cmDrNote'), style: text(context, 14, color: c.muted)),
      // .feed: 6 px between posts. Each keeps its state (a reply being typed) as others come and go.
      for (final (i, p) in posts.indexed)
        Bleed(
          key: ValueKey('feed-${p.key}'),
          child: Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 6), child: PostCard(post: p)),
        ),
      if (ready && posts.isEmpty)
        Text(context.t(com.filter == 'follow' ? 'c.noFollowPosts' : 'com.empty'),
            key: const Key('cmEmpty'), style: text(context, 16, color: c.muted)),
    ]);
  }
}

/// A post on its own page (#poBox): all its comments and the reply box; what to do while the community
/// can't show it, or that it is gone.
class PostPage extends StatelessWidget {
  const PostPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final ready = com.st == ComState.ready, p = ready ? com.items[com.viewPost] : null;
    return NafasPage(id: 'post', maxWidth: 620, children: [
      const SizedBox(height: 14),
      if (!ready)
        Text(context.t(com.waitKey), key: const Key('poWait'), style: text(context, 16, color: c.muted))
      else if (p == null)
        Text(context.t('c.gone'), key: const Key('poGone'), style: text(context, 16, color: c.muted))
      else
        Bleed(key: ValueKey('post-page-${p.key}'), child: PostCard(post: p, full: true)),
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
        const RulesList(),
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
        // Joining accepts the rules and the privacy policy, which is a tap away (and Back returns here).
        Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
          Text(context.t('com.agree'), style: text(context, 14, color: NafasColors.of(context).muted)),
          LinkButton(
            key: const Key('cmPriv'),
            label: context.t('priv.title'),
            start: true,
            onPressed: () => NafasScope.read(context).nav.go('privacy'),
          ),
        ]),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: NButton(key: const Key('cmJoinBtn'), label: context.t('com.join'), onPressed: _join),
        ),
      ]);
}

/// Before you can do something that needs a nickname (#crGate, profile.js's note): join first, with a link to
/// the community, where the nickname is chosen. A .cmNote, its link teal and bold.
class JoinFirstNote extends StatefulWidget {
  const JoinFirstNote({super.key});

  @override
  State<JoinFirstNote> createState() => _JoinFirstNoteState();
}

class _JoinFirstNoteState extends State<JoinFirstNote> {
  final _link = TapGestureRecognizer();

  @override
  void initState() {
    super.initState();
    _link.onTap = () => NafasScope.read(context).nav.go('community');
  }

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(18))),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: '${context.t('c.joinFirst')} '),
          TextSpan(
            text: context.t('com.join'),
            recognizer: _link,
            style: TextStyle(color: c.teal, fontWeight: FontWeight.w700),
          ),
        ]),
        style: text(context, 16, color: c.ink),
      ),
    );
  }
}
