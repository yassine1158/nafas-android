/// The community's bar (index.html #cmBar, css/pages.css .cmBar): on top of the community's own pages in
/// place of the header, its six pages as icons: the feed, explore, a new post, activity (a red dot when
/// something is new), messages (how many are unread) and your profile (your picture once you joined).
library;

import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

import '../icons.dart';
import '../router.dart';
import '../scope.dart';
import '../sub_page.dart';
import '../theme.dart';
import '../widgets.dart';
import 'people.dart';

/// The bar's height under the status bar: the buttons' 54 px and the line under them.
const comBarHeight = 55.0;

const _red = Color(0xFFFF3040);

String _icon(String body, double width, {bool join = true}) =>
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="$width" stroke-linecap="round"'
    '${join ? ' stroke-linejoin="round"' : ''}>$body</svg>';

const _icons = {
  'community': '<path d="M3.5 10.5 12 3.5l8.5 7V20a1 1 0 0 1-1 1H15v-6H9v6H4.5a1 1 0 0 1-1-1z"/>',
  'explore': '<circle cx="10.5" cy="10.5" r="6.5"/><path d="M20.5 20.5 15.5 15.5"/>',
  'create': '<rect x="3.5" y="3.5" width="17" height="17" rx="5"/><path d="M12 8v8M8 12h8"/>',
  'activity': '<path d="M12 20.5C6 16.4 3 13 3 9.3 3 6.6 5 4.5 7.6 4.5c1.8 0 3.3 1 4.4 2.6 1.1-1.6 2.6-2.6 4.4-2.6C19 '
      '4.5 21 6.6 21 9.3c0 3.7-3 7.1-9 11.2z"/>',
  'inbox': '<path d="M21 3 10.5 13.5M21 3l-6.5 18-4-7.5L3 9.5z"/>',
  'user': '<circle cx="12" cy="8" r="3.6"/><path d="M5 20c.8-3.6 3.6-5.5 7-5.5s6.2 1.9 7 5.5"/>',
};

const _labels = {
  'community': 'nav.community',
  'explore': 'c.explore',
  'create': 'c.newPost',
  'activity': 'c.activity',
  'inbox': 'c.messages',
  'user': 'c.myProfile',
};

/// The bar, with [page]'s button lit. It sits on the status bar's band colour and lets the page show
/// through a little, blurred, as it scrolls under it.
class ComBar extends StatelessWidget {
  const ComBar({super.key, required this.page});

  final String page;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final news = com.actUnseen() > 0, unread = com.dmUnread(), me = com.me, nick = com.mine?.nick ?? '';
    return ClipRect(
      key: const Key('cmBar'),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        // A Container: the content starts under the borders (the status bar's band, and the line).
        child: Container(
          decoration: BoxDecoration(
            color: c.card.withValues(alpha: .92),
            border: Border(
              top: BorderSide(color: c.band, width: MediaQuery.paddingOf(context).top),
              bottom: BorderSide(color: c.line),
            ),
          ),
          padding: gutters(context, max: 620),
          child: Row(children: [
              for (final id in _icons.keys)
                Expanded(
                  child: _Button(
                    id: id,
                    lit: id == page,
                    dot: id == 'activity' && news,
                    count: id == 'inbox' ? unread : 0,
                    // Mine: my picture once I have a nickname.
                    me: id == 'user' && me != null && nick.isNotEmpty ? (me, nick) : null,
                  ),
                ),
          ]),
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.id, required this.lit, required this.dot, required this.count, required this.me});

  final String id;
  final bool lit, dot;
  final int count;
  final (String uid, String nick)? me;

  void _open(BuildContext context) {
    final s = NafasScope.read(context);
    final me = s.community.me;
    if (lit) {
      s.nav.toTop(animate: !MediaQuery.disableAnimationsOf(context));
    } else if (id == 'user' && me != null) {
      openUser(context, me);
    } else {
      s.nav.go(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final icon = Svg(_icon(_icons[id]!, lit ? 2.7 : 2, join: id != 'user'), size: 26, color: lit ? c.teal : c.ink);
    final Widget mark = switch (id) {
      // Mine: my picture, else the person icon, in a circle ringed when lit.
      'user' => Container(
          key: const Key('cmMe'),
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: lit ? [BoxShadow(color: c.teal, spreadRadius: 2)] : null,
          ),
          child: switch (me) {
            (final uid, final nick) => ComAvatar(uid: uid, name: nick, size: 28, fontSize: 12),
            null => icon,
          },
        ),
      _ => icon,
    };
    return Pressable(
      onTap: () => _open(context),
      child: Semantics(
        key: Key('cm-$id'),
        label: context.t(_labels[id]!),
        selected: lit,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Center(
            // The marks sit from the middle: the dot 7 to 17 px after it, the count ending 24 px after it.
            child: SizedBox(
              width: 48,
              height: 54,
              child: Stack(clipBehavior: Clip.none, children: [
                Center(child: mark),
                if (dot) PositionedDirectional(top: 9, end: 7, child: RedDot(key: const Key('actDot'), edge: c.card)),
                if (count > 0) PositionedDirectional(top: 6, end: 0, child: _Count(count)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The red dot of something new (.dot): 10 px with a 2 px edge in the colour behind it.
class RedDot extends StatelessWidget {
  const RedDot({super.key, required this.edge});

  final Color edge;

  @override
  Widget build(BuildContext context) => Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _red,
          border: Border.all(color: edge, width: 2),
        ),
      );
}

/// How many messages are unread (.cnt): up to 9, then 9+.
class _Count extends StatelessWidget {
  const _Count(this.n);

  final int n;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 19),
        height: 19,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: _red, borderRadius: BorderRadius.circular(10)),
        child: Text(
          n > 9 ? '9+' : '$n',
          key: const Key('dmCnt'),
          maxLines: 1,
          softWrap: false,
          style: display(context, 12, weight: FontWeight.w700, color: const Color(0xFFFFFFFF), tracking: 0,
              height: 19 / 12, rtlHeight: null),
        ),
      );
}
