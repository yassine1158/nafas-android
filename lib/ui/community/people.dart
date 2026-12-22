/// The community's people as the web app draws them (js/community/data.js, css/community.css): a person's
/// picture, or the first letter of their name on their colour; the ring of someone with a story up; a
/// doctor's badge; how long ago something was; which way a person's words run; the Follow button and a row
/// with a person in a list.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../community/blob_image.dart';
import '../../core/community.dart' show FeedItem, hashN, jsTrim;
import '../icons.dart';
import '../pickers.dart' show upper;
import '../router.dart' show openUser;
import '../scope.dart';
import '../theme.dart';
import '../widgets.dart';

/// A person's colour, by their uid (data.js AV_COL).
const avatarColors = [
  Color(0xFF1846D1),
  Color(0xFFE8433A),
  Color(0xFF6A5ACD),
  Color(0xFFD9822B),
  Color(0xFF0F9B8E),
  Color(0xFFC2417F),
  Color(0xFF3B74F0),
];

/// A person's picture (.av): theirs, or the first letter of [name] in capitals on their colour. Mine
/// comes from my own doc before the feed knows me. Screen readers skip it: the name is said next to it.
class ComAvatar extends StatelessWidget {
  const ComAvatar({super.key, required this.uid, required this.name, this.size = 40, this.fontSize = 17});

  final String uid, name;
  final double size, fontSize;

  @override
  Widget build(BuildContext context) {
    final com = context.com;
    final av = com.people[uid]?.av ?? (uid == com.me ? com.mine?.av : null) ?? '';
    final n = jsTrim(name), first = n.isEmpty ? '?' : String.fromCharCode(n.runes.first);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(shape: BoxShape.circle, color: avatarColors[hashN(uid) % avatarColors.length]),
        child: av.isNotEmpty
            ? Image(
                image: BlobImage(av, com.blobUrl(av)),
                width: size,
                height: size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                // As a picture that does not load (alt=""): the colour alone.
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              )
            : Text(
                upper(first, NafasScope.of(context).store.lang),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: displayFamily,
                  fontFamilyFallback: displayFallback,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
      ),
    );
  }
}

/// The ring around someone with a story up (.rg): warm while one is unseen (blue in a doctor's place in the
/// stories row, .sty.dr), the line's colour once all are seen. [width] is the ring's, and the gap of the
/// page's colour inside it (the picture's border).
class StoryRing extends StatelessWidget {
  const StoryRing({super.key, required this.child, required this.unseen, this.doctor = false, this.width = 3});

  final Widget child;
  final bool unseen, doctor;
  final double width;

  // conic-gradient(from 200deg, …): CSS turns from 12 o'clock, a SweepGradient from 3 o'clock.
  static const _turn = GradientRotation((200 - 90) * math.pi / 180);
  static const _warm = SweepGradient(
    colors: [Color(0xFFFFD84D), Color(0xFFFF8A3D), Color(0xFFE8325F), Color(0xFFFF8A3D), Color(0xFFFFD84D)],
    transform: _turn,
  );
  static const _blue =
      SweepGradient(colors: [Color(0xFF9FE4FF), Color(0xFF1846D1), Color(0xFF9FE4FF)], transform: _turn);

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return Container(
      padding: EdgeInsets.all(width),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: unseen ? null : c.line,
        gradient: unseen ? (doctor ? _blue : _warm) : null,
      ),
      child: Container(
        padding: EdgeInsets.all(width),
        decoration: BoxDecoration(shape: BoxShape.circle, color: c.bg),
        child: child,
      ),
    );
  }
}

/// A verified doctor's badge (BADGE_I): blue after a name (.vf, 16), the app's blue on a doctor's post (.drT,
/// 18). Screen readers skip it: the name says "Dr".
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 16, this.color = const Color(0xFF3897F0)});

  final double size;
  final Color color;

  static const _svg = '<svg viewBox="0 0 20 20"><path fill="currentColor" d="M10 1.5l2.2 1.6 2.7-.2.9 2.6 2.3 '
      '1.5-.8 2.6.8 2.6-2.3 1.5-.9 2.6-2.7-.2L10 18.5l-2.2-1.6-2.7.2-.9-2.6-2.3-1.5.8-2.6-.8-2.6 2.3-1.5.9-2.6 '
      '2.7.2z"/>'
      '<path d="M6.5 10.2l2.3 2.3 4.7-4.9" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round" '
      'stroke-linejoin="round"/></svg>';

  @override
  Widget build(BuildContext context) => Svg(_svg, size: size, color: color);
}

/// How long ago [at] was, in the app's language (data.js ago).
String ago(BuildContext context, num at) {
  final s = NafasScope.of(context);
  return s.formats.ago(at, s.store.now(), s.store.lang);
}

final _letter = RegExp(r'\p{L}', unicode: true);

/// Which way [words] run (dir="auto"): as their first letter's script does, else as the page.
TextDirection autoDir(BuildContext context, String words) => _dirOf(context, _letter.firstMatch(words));

/// Which way the end of [words] runs: as their last letter's script does, else as the page. A gap after them
/// ([inlineGap]) in this direction stays with them.
TextDirection endDir(BuildContext context, String words) {
  final all = _letter.allMatches(words);
  return _dirOf(context, all.isEmpty ? null : all.last);
}

TextDirection _dirOf(BuildContext context, RegExpMatch? m) {
  if (m == null) return Directionality.of(context);
  final c = m[0]!.runes.first;
  final rtl = (c >= 0x0590 && c <= 0x08FF) ||
      (c >= 0xFB1D && c <= 0xFDFF) ||
      (c >= 0xFE70 && c <= 0xFEFF) ||
      (c >= 0x10800 && c <= 0x10FFF) ||
      (c >= 0x1E800 && c <= 0x1EFFF);
  return rtl ? TextDirection.rtl : TextDirection.ltr;
}

/// The name a post or a comment is shown with (data.js who): a doctor's, else the nickname.
String whoOf(FeedItem x) => x.doctor?.name ?? (x.nick.isNotEmpty ? x.nick : '…');

/// [width] px of space that a line never breaks at, before or after it, like the web's margins on a word, in a
/// line that reads [dir]: a mark of that direction (U+200E or U+200F, which shows nothing) spaced out, so that the
/// space keeps to the words before it whichever way what follows reads, then a word joiner (U+2060). Read as
/// [read]. A WidgetSpan would do for the space, but a line may always break before one.
InlineSpan inlineGap(double width, TextDirection dir, {String read = ''}) => TextSpan(children: [
      TextSpan(
        text: dir == TextDirection.rtl ? '\u200F' : '\u200E',
        style: TextStyle(letterSpacing: width),
        semanticsLabel: read,
      ),
      const TextSpan(text: '\u2060', semanticsLabel: ''),
    ]);

/// A doctor's badge after a name (.vf): 4 px after it, its bottom 2 px under the line's baseline
/// (vertical-align: -2px), without making the line taller. Put it in a WidgetSpan aligned to the baseline.
class NameBadge extends StatelessWidget {
  const NameBadge({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsetsDirectional.only(start: 4),
        child: SizedBox(
          width: 16,
          height: 14,
          child: OverflowBox(maxHeight: 16, alignment: Alignment.topCenter, child: VerifiedBadge()),
        ),
      );
}

/// Where a [FollowButton] is: in a row of people (.pRow .btn: 36 high, 14 px words), under a profile's picture
/// (.uBtns .btn: 40 high, no shadow, as wide as its column), or on its own (.btn).
enum FollowSize { row, profile, full }

/// Follow, or Following once I follow them (data.js followBtn); a tap does the other. Keyed `follow-<uid>`.
class FollowButton extends StatelessWidget {
  FollowButton({required this.uid, this.size = FollowSize.full}) : super(key: ValueKey('follow-$uid'));

  final String uid;
  final FollowSize size;

  @override
  Widget build(BuildContext context) {
    final com = context.com;
    final on = com.following(uid);
    final row = size == FollowSize.row, profile = size == FollowSize.profile;
    return NButton(
      label: context.t(on ? 'c.followingBtn' : 'c.follow'),
      kind: on ? ButtonKind.ghost : ButtonKind.primary,
      onPressed: () => com.toggleFollow(uid),
      minHeight: row ? 36 : (profile ? 40 : null),
      radius: row || profile ? 10 : 14,
      padding: row ? 15 : 21,
      fontSize: row ? 14 : null,
      flat: profile,
    );
  }
}

/// A person in a list (data.js personRow): their picture, their name (and a doctor's badge) over [line] (else
/// their bio, else how many follow them), which opens their profile, then a Follow button unless it is me or
/// nothing can be written. [onOpen] runs once their profile is opened (a list's window closes). Keyed
/// `pRow-<uid>`; nothing for someone the community does not know.
class PersonRow extends StatelessWidget {
  PersonRow({required this.uid, this.line, this.onOpen}) : super(key: ValueKey('pRow-$uid'));

  final String uid;
  final String? line;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final p = com.people[uid];
    if (p == null) return const SizedBox.shrink();
    final name = p.name.isNotEmpty ? p.name : '…';
    final sub =
        line ?? (p.bio.isNotEmpty ? p.bio : context.t('c.nFollowers', {'n': context.fmtInt(p.followers.length)}));
    // .pRow: 6 px above and under; the picture, the name and the button in the middle of the row's height.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(spacing: 12, children: [
        ComAvatar(uid: uid, name: name),
        Expanded(
          child: Pressable(
            key: Key('pw-$uid'),
            onTap: () {
              openUser(context, uid);
              onOpen?.call();
            },
            // .pw b and small: one line each, cut with "…", each its own way (dir="auto").
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: name),
                  if (p.doctor != null)
                    const WidgetSpan(
                        alignment: PlaceholderAlignment.aboveBaseline,
                        baseline: TextBaseline.alphabetic,
                        child: NameBadge()),
                ]),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                textDirection: autoDir(context, name),
                style: text(context, 16, weight: FontWeight.w700, color: c.ink),
              ),
              if (sub.isNotEmpty)
                Text(
                  sub,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  textDirection: autoDir(context, sub),
                  style: text(context, 13, color: c.muted),
                ),
            ]),
          ),
        ),
        if (uid != com.me && !com.ro) FollowButton(uid: uid, size: FollowSize.row),
      ]),
    );
  }
}
