/// Explore (js/community/explore.js): a search for people by name, nickname or bio; until something is typed,
/// people to follow and every post in a grid. And a post's square in a grid (tileHtml), shared with profiles.
library;

import 'package:material_ui/material_ui.dart';

import '../../community/blob_image.dart';
import '../../community/community.dart';
import '../../core/community.dart' show FeedItem, Person, jsTrim;
import '../../core/core.dart' show cutUnits;
import '../icons.dart';
import '../router.dart' show openPost;
import '../scope.dart';
import '../sub_page.dart';
import '../theme.dart';
import '../widgets.dart';
import 'people.dart';
import 'post_card.dart' show doctorCard, doctorInk, postBackground;

/// [s] folded for a search (currency.js fold): in lower case, without accents, Arabic vowel marks or tatweel.
String foldSearch(BuildContext context, String s) => NafasScope.read(context).formats.names.fold(s);

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final _q = TextEditingController();
  final _focus = FocusNode(debugLabel: 'exQ');

  @override
  void dispose() {
    _q.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Who to show (renderExplore): for a search, everyone else whose name, nickname or bio holds it, the first
  /// 40; else six to follow: doctors first, then the most followed, then the last seen, not me, not anyone I
  /// follow, not anyone without a nickname yet.
  List<String> _people(Community com, String q) {
    String fold(String s) => foldSearch(context, s);
    final all = com.people.values.where((p) => p.uid != com.me);
    if (q.isNotEmpty) {
      bool hit(Person p) => fold(p.name).contains(q) || fold(p.nick).contains(q) || fold(p.bio).contains(q);
      return [for (final p in all) if (hit(p)) p.uid].take(40).toList();
    }
    int rank(Person a, Person b) {
      final d = (b.doctor != null ? 1 : 0) - (a.doctor != null ? 1 : 0);
      if (d != 0) return d;
      final f = b.followers.length - a.followers.length;
      return f != 0 ? f : b.last.compareTo(a.last);
    }

    // Array.prototype.sort is stable: the same rank keeps the people's order.
    final ranked = [for (final (i, p) in all.where((p) => !com.following(p.uid) && p.nick.isNotEmpty).indexed) (i, p)]
      ..sort((a, b) {
        final r = rank(a.$2, b.$2);
        return r != 0 ? r : a.$1.compareTo(b.$1);
      });
    return [for (final (_, p) in ranked.take(6)) p.uid];
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final ready = com.st == ComState.ready;
    final q = foldSearch(context, jsTrim(_q.text));
    final ids = ready ? _people(com, q) : const <String>[];
    return NafasPage(id: 'explore', maxWidth: 620, children: [
      const SizedBox(height: 14),
      // label.search: the magnifier, then the box, on the soft colour.
      Container(
        key: const Key('exSearch'),
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(14))),
        child: Row(spacing: 8, children: [
          Svg(Glyph.search, size: 20, color: c.muted),
          Expanded(
            child: TextField(
              key: const Key('exQ'),
              controller: _q,
              focusNode: _focus,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: context.t('c.search'),
                hintStyle: text(context, 16, color: c.muted, height: 1.2),
                border: InputBorder.none,
                isDense: true,
                // min-height: 44px, the words in its middle (16 px, line height 1.2).
                contentPadding: const EdgeInsets.symmetric(vertical: (44 - 16 * 1.2) / 2),
              ),
              style: nInputText(context),
            ),
          ),
        ]),
      ),
      if (!ready)
        Text(context.t(com.waitKey), key: const Key('exWait'), style: text(context, 16, color: c.muted))
      else
        // .people: 2 px between the rows.
        Column(key: const Key('exPeople'), crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 2, children: [
          for (final u in ids) PersonRow(uid: u),
        ]),
      if (ready && q.isNotEmpty && ids.isEmpty)
        Text(context.t('c.noResults'), key: const Key('exNone'), style: text(context, 16, color: c.muted)),
      if (ready && q.isEmpty) PostGrid(key: const Key('exGrid'), posts: com.feed.take(90).toList()),
    ]);
  }
}

/// Posts in a grid of three (.grid), 3 px apart, each square.
class PostGrid extends StatelessWidget {
  const PostGrid({super.key, required this.posts});

  final List<FeedItem> posts;

  @override
  Widget build(BuildContext context) => Column(spacing: 3, children: [
        for (var i = 0; i < posts.length; i += 3)
          Row(spacing: 3, children: [
            for (var j = i; j < i + 3; j++)
              Expanded(
                child: j < posts.length
                    ? AspectRatio(aspectRatio: 1, child: PostTile(post: posts[j]))
                    : const SizedBox.shrink(),
              ),
          ]),
      ]);
}

/// A post's square (.tileP): its photo, named for screen readers by who posted it; or its first 120
/// characters on its colour (a doctor's: white going to pale blue, dark words), five lines at most. It opens
/// the post. Keyed `tile-<key>`.
class PostTile extends StatelessWidget {
  const PostTile({super.key, required this.post});

  final FeedItem post;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final p = post, key = Key('tile-${p.key}'), img = p.img ?? '';
    final Widget body;
    if (img.isNotEmpty) {
      body = Semantics(
        label: whoOf(p),
        child: Container(
          key: key,
          color: c.soft,
          child: Image(
            image: BlobImage(img, com.blobUrl(img)),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      );
    } else {
      final doctor = p.doctor != null, words = cutUnits(p.text, 120);
      body = Container(
        key: key,
        padding: const EdgeInsets.all(10),
        alignment: Alignment.center,
        clipBehavior: Clip.hardEdge,
        // .drM: a 1 px line inside (box-shadow: inset 0 0 0 1px var(--line)).
        decoration: BoxDecoration(
          gradient: doctor ? doctorCard : postBackground(p),
          border: doctor ? Border.all(color: c.line) : null,
        ),
        child: Text(
          words,
          maxLines: 5,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          textDirection: autoDir(context, words),
          style: display(context, 13,
              color: doctor ? doctorInk : const Color(0xFFFFFFFF), tracking: 0, height: 1.3, rtlHeight: null),
        ),
      );
    }
    return Pressable(onTap: () => openPost(context, p.key), child: body);
  }
}
