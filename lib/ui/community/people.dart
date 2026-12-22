/// The community's people as the web app draws them (js/community/data.js, css/community.css): a person's
/// picture, or the first letter of their name on their colour.
library;

import 'package:flutter/widgets.dart';

import '../../community/blob_image.dart';
import '../../core/community.dart' show hashN, jsTrim;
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
