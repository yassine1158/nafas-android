/// The community's people as the web app draws them (js/community/data.js, css/community.css): a person's
/// picture, or the first letter of their name on their colour; the ring of someone with a story up; a
/// doctor's badge; how long ago something was; which way a person's words run.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../community/blob_image.dart';
import '../../core/community.dart' show hashN, jsTrim;
import '../icons.dart';
import '../pickers.dart' show upper;
import '../scope.dart';
import '../theme.dart';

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
TextDirection autoDir(BuildContext context, String words) {
  final m = _letter.firstMatch(words);
  if (m == null) return Directionality.of(context);
  final c = m[0]!.runes.first;
  final rtl = (c >= 0x0590 && c <= 0x08FF) ||
      (c >= 0xFB1D && c <= 0xFDFF) ||
      (c >= 0xFE70 && c <= 0xFEFF) ||
      (c >= 0x10800 && c <= 0x10FFF) ||
      (c >= 0x1E800 && c <= 0x1EFFF);
  return rtl ? TextDirection.rtl : TextDirection.ltr;
}
