/// Private messages (js/community/messages.js, index.html #inbox and #chat): the inbox, one row per person with
/// the last message and how long ago, those with unread messages in bold with a dot; and a chat, the messages as
/// bubbles (mine at the end) with the time after an hour's gap, and the box to write in at the bottom. What is
/// written is sealed end to end before it leaves the phone (lib/community/community.dart).
library;

import 'package:material_ui/material_ui.dart';

import '../../community/community.dart';
import '../../core/community.dart' show Lim, cleanStr;
import '../icons.dart';
import '../router.dart' show openChat;
import '../scope.dart';
import '../sub_page.dart';
import '../theme.dart';
import '../widgets.dart';
import 'block.dart' show PersonMore;
import 'people.dart';

/// The inbox (renderInbox): why messages are private, then the conversations, the latest first.
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final muted = text(context, 16, color: c.muted);
    final ready = com.st == ComState.ready, all = ready ? com.convos() : const <Convo>[];
    return NafasPage(id: 'inbox', maxWidth: 620, children: [
      const SizedBox(height: 14),
      const _Lock(key: Key('inLock')),
      if (!ready)
        Text(context.t(com.waitKey), key: const Key('inWait'), style: muted)
      else if (all.isEmpty)
        Text(context.t('c.noChats'), key: const Key('inEmpty'), style: muted)
      else
        Column(key: const Key('inList'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final x in all) _Row(key: Key('in-${x.uid}'), convo: x),
        ]),
    ]);
  }
}

/// .note.lock: a lock, then that only the two people can read what they write (14 px, muted).
class _Lock extends StatelessWidget {
  const _Lock({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return Row(spacing: 8, children: [
      Svg(Glyph.lock, size: 18, color: c.muted),
      Expanded(
        child: Text(context.t('c.private'), key: const Key('inLockWords'), style: text(context, 14, color: c.muted)),
      ),
    ]);
  }
}

/// A conversation (.inRow): their picture, their name and the last message with how long ago (mine after
/// "You:", 🔒 while it is not open); in bold with a dot while some are unread. It opens the chat.
class _Row extends StatelessWidget {
  const _Row({required super.key, required this.convo});

  final Convo convo;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final x = convo, uid = x.uid, name = com.nameOf(uid), unread = com.unreadOf(x) > 0;
    final mine = x.last.from == com.me ? '${context.t('c.youSaid')} ' : '';
    final line = '$mine${com.textOf(x.last) ?? '🔒'} · ${ago(context, x.last.at)}';
    return Pressable(
      onTap: () => openChat(context, uid),
      scale: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(spacing: 12, children: [
          KeyedSubtree(key: Key('inAv-$uid'), child: ComAvatar(uid: uid, name: name, size: 52, fontSize: 20)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(name,
                  key: Key('inName-$uid'),
                  textDirection: autoDir(context, name),
                  style: text(context, 16, weight: unread ? FontWeight.w700 : FontWeight.w600, color: c.ink)),
              Text(line,
                  key: Key('inLine-$uid'),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  textDirection: autoDir(context, line),
                  style: text(context, 14,
                      weight: unread ? FontWeight.w700 : FontWeight.w400, color: unread ? c.ink : c.muted)),
            ]),
          ),
          if (unread)
            Container(
              key: Key('inDot-$uid'),
              width: 10,
              height: 10,
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.teal2),
            ),
        ]),
      ),
    );
  }
}

/// A chat (renderChat): the person's name and picture in the bar, the messages, and under them why nothing
/// can be written (read-only, not joined, no key on their side) or the box to write in.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _words = TextEditingController();
  final _typing = FocusNode();
  final _scroll = ScrollController();

  /// The person and how many messages were last shown (chatSeen): when it changes, the chat is read and goes
  /// to its newest message.
  var _seen = '';

  @override
  void dispose() {
    _words.dispose();
    _typing.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// chForm's submit: empty words keep the box; sent ones leave it, and come back if they could not go.
  Future<void> _send() async {
    final com = NafasScope.read(context).community, uid = com.viewChat;
    final words = cleanStr(_words.text, Lim.msg);
    if (uid == null || words.isEmpty) {
      _typing.requestFocus();
      return;
    }
    _words.clear();
    final ok = await com.sendDm(uid, words);
    if (!mounted) return;
    if (!ok) _words.text = words;
    _typing.requestFocus();
  }

  /// What is shown is read (nafas.dmRead) and the newest message comes into view, once the frame is drawn.
  void _shown(Community com, String uid, int n) {
    final key = '$uid:$n';
    if (key == _seen) return;
    _seen = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      com.markRead(uid);
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final com = context.com;
    final uid = com.viewChat;
    if (uid == null) return const NafasPage(id: 'chat');
    final c = NafasColors.of(context);
    final name = com.nameOf(uid), ready = com.st == ComState.ready;
    final msgs = ready ? com.convos().where((x) => x.uid == uid).firstOrNull?.msgs ?? const <ConvoMsg>[] : null;
    if (msgs != null) _shown(com, uid, msgs.length);
    final note = msgs == null
        ? null
        : com.ro
            ? 'com.readOnly'
            : !com.joined
                ? 'c.joinFirst'
                : !com.hasKey(uid)
                    ? 'c.noKey'
                    : null;
    final g = gutters(context, max: 620);
    // The chat ends 5 px above the bottom bar, where .chatWrap's height (100dvh − 140px − sab, under the 72 px
    // bar) ends; at the keyboard while it is open.
    final bar = MediaQuery.paddingOf(context).bottom;
    return NafasPage(
      id: 'chat',
      title: name,
      titleExtra: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
        ComAvatar(uid: uid, name: name, size: 34, fontSize: 14),
        // Blocked from here: the chat is gone, back to the inbox.
        PersonMore(uid: uid, onBlocked: NafasScope.read(context).nav.back),
      ]),
      body: Padding(
        padding: EdgeInsets.only(bottom: bar > 0 ? bar + 5 : 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: msgs == null
                ? Padding(
                    padding: g.copyWith(top: 14, bottom: 10),
                    child: Align(
                      alignment: AlignmentDirectional.bottomStart,
                      child: Text(context.t(com.waitKey),
                          key: const Key('chWait'), style: text(context, 16, color: c.muted)),
                    ),
                  )
                : msgs.isEmpty
                    ? Padding(
                        padding: g.copyWith(top: 14, bottom: 10),
                        child: Center(
                          child: SizedBox(
                            width: double.infinity,
                            child: Text(context.t('c.sayHi', {'name': name}),
                                key: const Key('chHi'),
                                textAlign: TextAlign.center,
                                style: text(context, 16, color: c.muted)),
                          ),
                        ),
                      )
                    : _Messages(msgs: msgs, scroll: _scroll),
          ),
          if (note != null)
            Padding(
              padding: g,
              child: Semantics(
                liveRegion: true,
                child: Text(context.t(note, {'name': name}),
                    key: const Key('chNote'), style: text(context, 14, color: c.muted)),
              ),
            ),
          Padding(
            padding: g.copyWith(top: 10, bottom: 10),
            child: Row(spacing: 8, children: [
              Expanded(child: _field(context, closed: note != null)),
              _SendButton(onTap: note != null ? null : _send),
            ]),
          ),
        ]),
      ),
    );
  }

  /// chIn: round, 18 px in from its ends, 500 characters at most; the keyboard's send key sends.
  Widget _field(BuildContext context, {required bool closed}) {
    final c = NafasColors.of(context);
    final edge = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      borderSide: BorderSide(color: c.line),
    );
    return Semantics(
      label: context.t('c.msgPh'),
      // dir="auto": the way the words read; empty, the page's way.
      child: ValueListenableBuilder(
        valueListenable: _words,
        builder: (context, value, _) => TextField(
          key: const Key('chIn'),
          controller: _words,
          focusNode: _typing,
          enabled: !closed,
          textDirection: value.text.isEmpty ? null : autoDir(context, value.text),
          inputFormatters: const [Utf16Limit(Lim.msg)],
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => _send(),
          onEditingComplete: () {},
          decoration: nInput(context, hint: context.t('c.msgPh')).copyWith(
            contentPadding: const EdgeInsets.symmetric(horizontal: 19, vertical: 11),
            border: edge,
            enabledBorder: edge,
            focusedBorder: edge,
            disabledBorder: edge,
          ),
          style: nInputText(context),
        ),
      ),
    );
  }
}

/// The send button (.chatF .btn): a teal circle with the paper plane, which points the other way in
/// right-to-left languages.
class _SendButton extends StatelessWidget {
  const _SendButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return Pressable(
      key: const Key('chSend'),
      onTap: onTap,
      radius: const BorderRadius.all(Radius.circular(24)),
      child: Semantics(
        label: context.t('c.send'),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.teal,
            boxShadow: [cssShadow(0, 10, 22, -12, c.teal.withValues(alpha: .8))],
          ),
          child: Svg(Glyph.send, size: 22, color: c.onTeal, mirror: true),
        ),
      ),
    );
  }
}

/// The messages (#chMsgs), oldest at the top, kept to the bottom: the newest right above the box. Each comes
/// after a line with the date and time when an hour or more went by since the one before.
class _Messages extends StatelessWidget {
  const _Messages({required this.msgs, required this.scroll});

  final List<ConvoMsg> msgs;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final g = gutters(context, max: 620);
    // .msg: at most 78% of the column.
    final widest = (MediaQuery.sizeOf(context).width - g.horizontal) * .78;
    final items = <Widget>[];
    num prev = 0;
    for (final (i, m) in msgs.indexed) {
      final id = '${m.from}:${m.id}', gap = items.isEmpty ? 0.0 : 4.0;
      if (m.at - prev > 3600000) {
        items.add(Padding(
          // .msgT: 10 px above, 4 under, and the column's 4 px gap.
          padding: EdgeInsets.only(top: gap + 10, bottom: 4),
          child: Center(child: _When(key: Key('msgT-$id'), at: m.at)),
        ));
      }
      prev = m.at;
      items.add(Padding(
        padding: EdgeInsets.only(top: items.isEmpty ? 0 : 4),
        child: Semantics(
          liveRegion: i == msgs.length - 1,
          child: _Bubble(id: id, msg: m, widest: widest),
        ),
      ));
    }
    return ListView(
      key: const Key('chMsgs'),
      controller: scroll,
      reverse: true,
      padding: g.copyWith(top: 14, bottom: 10),
      children: items.reversed.toList(),
    );
  }
}

/// A time line (.msgT): the date and time of the message after it (dateStyle medium, timeStyle short).
class _When extends StatelessWidget {
  const _When({super.key, required this.at});

  final num at;

  @override
  Widget build(BuildContext context) {
    // a time JavaScript's Date can't hold (from someone else's broken doc) is shown as it shows one
    final when = at.abs() > 8.64e15 ? 'Invalid Date' : context.fmtDateTime(at.truncate());
    return Text(when, style: text(context, 13, color: NafasColors.of(context).muted));
  }
}

/// A message (.msg): theirs at the start on the soft colour, mine at the end in teal; one that is not open
/// yet (com.loading) or does not open (c.cantRead) in italics in a dashed outline.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.id, required this.msg, required this.widest});

  /// `<from>:<id>`, which names the bubble (msg-`<from>:<id>`).
  final String id;
  final ConvoMsg msg;
  final double widest;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final mine = msg.from == com.me, words = com.textOf(msg);
    const shape = BorderRadius.all(Radius.circular(20));
    final Widget box;
    if (words == null) {
      box = CustomPaint(
        key: Key('msg-$id'),
        painter: DashedOutline(color: c.line, radius: 20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          child: Text(context.t(com.triedToOpen(msg) ? 'c.cantRead' : 'com.loading'),
              style: text(context, 16, color: c.muted, height: 1.4).copyWith(fontStyle: FontStyle.italic)),
        ),
      );
    } else {
      box = DecoratedBox(
        key: Key('msg-$id'),
        decoration: BoxDecoration(
          borderRadius: shape,
          color: mine ? null : c.soft,
          gradient: mine ? CssLinearGradient(135, colors: [c.teal2, c.teal]) : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(words,
              textDirection: autoDir(context, words),
              style: text(context, 16, color: mine ? const Color(0xFFFFFFFF) : c.ink, height: 1.4)),
        ),
      );
    }
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: widest), child: box),
    );
  }
}
