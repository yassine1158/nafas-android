/// Activity (js/community/activity.js): who cheered my posts and stories, who commented on my posts, who started
/// following me, the newest first; under "New" what happened since the page was last opened, the rest under
/// "Earlier". Opening the page marks all of it seen.
library;

import 'package:material_ui/material_ui.dart';

import '../../community/blob_image.dart';
import '../../community/community.dart';
import '../../core/core.dart' show cutUnits;
import '../router.dart' show openPost, openUser;
import '../scope.dart';
import '../sub_page.dart';
import '../theme.dart';
import '../widgets.dart';
import 'people.dart';
import 'post_card.dart' show postBackground;

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  @override
  void initState() {
    super.initState();
    // activity.js enter: what was seen before is the line between new and earlier; now all of it is seen.
    NafasScope.read(context).community.enterActivity();
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final muted = text(context, 16, color: c.muted);
    if (com.st != ComState.ready) {
      return NafasPage(id: 'activity', maxWidth: 620, children: [
        const SizedBox(height: 14),
        Text(context.t(com.waitKey), key: const Key('actWait'), style: muted),
      ]);
    }
    final items = com.activity(), seen = com.actPrev;
    final fresh = [for (final x in items) if (x.at > seen) x], old = [for (final x in items) if (x.at <= seen) x];
    return NafasPage(id: 'activity', maxWidth: 620, children: [
      const SizedBox(height: 14),
      if (fresh.isNotEmpty) ...[
        _Heading(id: 'actNew', words: context.t('c.new')),
        for (final x in fresh) _Row(key: Key('act-${_suffix(x)}'), item: x),
      ],
      if (old.isNotEmpty) ...[
        _Heading(id: 'actOld', words: context.t('c.earlier')),
        for (final x in old) _Row(key: Key('act-${_suffix(x)}'), item: x),
      ],
      if (items.isEmpty) Text(context.t('c.noActivity'), key: const Key('actEmpty'), style: muted),
    ]);
  }
}

/// What an item is keyed by: its kind, who, and the post or story (none for a follow).
String _suffix(ActItem x) => x.key == null ? '${x.kind}-${x.uid}' : '${x.kind}-${x.uid}-${x.key}';

/// .actH: bold, in the display font, 14 px above and 2 under.
class _Heading extends StatelessWidget {
  const _Heading({required this.id, required this.words});

  /// The words' key.
  final String id;
  final String words;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 2),
        child: Semantics(
          header: true,
          child: Text(
            words,
            key: Key(id),
            style: display(context, 16,
                weight: FontWeight.w700,
                color: NafasColors.of(context).ink,
                height: displayNormal(16),
                rtlHeight: displayNormalArabic(16)),
          ),
        ),
      );
}

/// A line of activity (.act, actRow): their picture, then "name what" and how long ago, which opens the post
/// (or their profile, for a follow or a story); then the post's thumbnail, or on a follow a Follow button
/// while I don't follow them back.
class _Row extends StatelessWidget {
  const _Row({required super.key, required this.item});

  final ActItem item;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final x = item, name = com.nameOf(x.uid), p = x.key == null ? null : com.items[x.key];
    final what = switch (x.kind) {
      'follow' => context.t('c.followedYou'),
      'reply' => '${context.t('c.commented')} ${x.text ?? ''}',
      _ => context.t(p != null ? 'c.likedPost' : 'c.likedStory'),
    };
    final when = ago(context, x.at), dir = autoDir(context, '$name $what'), suffix = _suffix(x);
    final follow = x.kind == 'follow', img = p?.img ?? '';
    void open() => follow || p == null ? openUser(context, x.uid) : openPost(context, p.key);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(spacing: 12, children: [
        ComAvatar(uid: x.uid, name: name),
        Expanded(
          child: Pressable(
            onTap: open,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: ' $what'),
                // time: 4 px after the words, muted and smaller; read as words of its own. The gap goes the way the
                // words end, so that it keeps to them: Arabic words and the time stay one run, as on the web.
                inlineGap(4, endDir(context, what), read: ' '),
                TextSpan(text: when, style: text(context, 13, color: c.muted, height: 1.4)),
              ]),
              key: Key('actP-$suffix'),
              textDirection: dir,
              style: text(context, 15, color: c.ink, height: 1.4),
            ),
          ),
        ),
        if (follow && !com.following(x.uid) && !com.ro)
          FollowButton(uid: x.uid)
        else if (!follow && p != null)
          Pressable(
            onTap: () => openPost(context, p.key),
            radius: const BorderRadius.all(Radius.circular(8)),
            // .th: 46 px, round corners, the post's photo or its first 30 characters on its colour.
            child: Container(
              key: Key('actTh-$suffix'),
              width: 46,
              height: 46,
              padding: const EdgeInsets.all(3),
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Radius.circular(8)),
                gradient: img.isNotEmpty ? null : postBackground(p),
              ),
              child: img.isNotEmpty
                  ? Image(
                      image: BlobImage(img, com.blobUrl(img)),
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      gaplessPlayback: true,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    )
                  : Text(
                      cutUnits(p.text, 30),
                      textAlign: TextAlign.center,
                      textDirection: autoDir(context, p.text),
                      style: display(context, 9,
                          color: const Color(0xFFFFFFFF), tracking: 0, height: 1.1, rtlHeight: null),
                    ),
            ),
          ),
      ]),
    );
  }
}
