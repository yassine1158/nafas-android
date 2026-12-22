/// The create page (js/community/create.js, index.html section create): a post or a story, its preview as it
/// will look, a photo or (a story) a colour, the words, a post's mood, and Share. Until you have joined, a
/// note that sends you to the community to join.
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../community/community.dart';
import '../../community/pictures.dart' show pickPicture;
import '../../core/community.dart' show Lim, cleanStr, moods;
import '../scope.dart';
import '../sub_page.dart';
import '../theme.dart';
import '../widgets.dart';
import 'people.dart' show autoDir;
import 'post_card.dart' show postFontSize, postGradients, postTextShadow;

const _white = Color(0xFFFFFFFF);

class CreatePage extends StatefulWidget {
  const CreatePage({super.key});

  @override
  State<CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<CreatePage> {
  late final Community _com;
  late final TextEditingController _text;
  final _focus = FocusNode(debugLabel: 'crText');

  @override
  void initState() {
    super.initState();
    _com = NafasScope.read(context).community..addListener(_follow);
    _text = TextEditingController(text: _com.newPost.text);
  }

  @override
  void dispose() {
    _com.removeListener(_follow);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// The box shows the draft's words: they go when a share started from an earlier visit of the page ends, or
  /// when you sign out (typing keeps the two the same).
  void _follow() {
    final words = _com.newPost.text;
    if (_text.text != words) _text.text = words;
  }

  /// A photo from the phone's photos (the file input's chooser), kept as it comes until it is shared.
  Future<void> _pick() async {
    final d = _com.newPost;
    final Uint8List? pic;
    try {
      pic = await pickPicture(1280);
    } on Object {
      _com.say?.call('c.photoErr');
      return;
    }
    if (pic == null) return;
    d.pic = pic;
    if (mounted) setState(() {});
  }

  /// Share (crSubmit): with nothing to share, back to the box; once shared, the page empties and the feed
  /// shows it (unless you have gone elsewhere meanwhile).
  Future<void> _share() async {
    final com = _com, d = com.newPost;
    if (com.posting || com.needJoin()) return;
    if (cleanStr(d.text, d.kind == 'story' ? Lim.story : Lim.post).isEmpty && d.pic == null) {
      _focus.requestFocus();
      return;
    }
    final nav = NafasScope.read(context).nav;
    if (await com.shareNew() && mounted) nav.go('community');
  }

  @override
  Widget build(BuildContext context) {
    final com = context.com;
    final st = com.st, ready = st == ComState.ready, ok = ready && !com.ro && com.joined;
    return NafasPage(id: 'create', maxWidth: 620, children: [
      // .ig: 14 px under the bar.
      const SizedBox(height: 14),
      if (!ok && (ready || st == ComState.signin) && !com.ro) const _Gate(key: Key('crGate')),
      if (ok) _form(context, com),
    ]);
  }

  Widget _form(BuildContext context, Community com) {
    final c = NafasColors.of(context);
    final d = com.newPost, story = d.kind == 'story', pic = d.pic, words = _text.text;
    return Column(key: const Key('crForm'), crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
      Seg(
        key: const Key('crKind'),
        keyPrefix: 'crKind',
        stretch: false,
        items: [('post', context.t('c.post')), ('story', context.t('c.story'))],
        value: d.kind,
        onChanged: (k) => setState(() => d.kind = k),
      ),
      _Preview(story: story, pic: pic, words: words, bg: d.bg),
      // .btns: the photo button and, once there is one, the one that takes it off. Empty without Storage, it
      // still keeps its gaps (an empty row of the web's grid).
      Wrap(spacing: 10, runSpacing: 10, children: [
        if (com.hasBlobs) FileButton(key: const Key('crPick'), label: context.t('c.addPhoto'), onTap: _pick),
        if (pic != null)
          NButton(
            key: const Key('crNoPic'),
            label: context.t('c.removePhoto'),
            kind: ButtonKind.ghost,
            onPressed: () => setState(() => d.pic = null),
          ),
      ]),
      if (!com.hasBlobs)
        Text(context.t('c.photoOff'), key: const Key('crPhotoOff'), style: text(context, 14, color: c.muted)),
      Semantics(
        // <label class="vh" for="crText">
        label: context.t('c.caption'),
        child: SizedBox(
          height: 96,
          // A textarea: as high whatever is in it, the words scrolling inside; dir="auto".
          child: TextField(
            key: const Key('crText'),
            controller: _text,
            focusNode: _focus,
            expands: true,
            maxLines: null,
            textAlignVertical: TextAlignVertical.top,
            keyboardType: TextInputType.multiline,
            textDirection: words.isEmpty ? null : autoDir(context, words),
            inputFormatters: [Utf16Limit(story ? Lim.story : Lim.post)],
            onChanged: (v) => setState(() => d.text = v),
            decoration: nInput(context, hint: context.t(story ? 'c.storyText' : 'c.caption')).copyWith(
              hintStyle: text(context, 16, color: c.muted),
            ),
            style: text(context, 16, color: c.ink),
          ),
        ),
      ),
      if (!story)
        Wrap(key: const Key('crMoods'), spacing: 8, runSpacing: 8, children: [
          for (final m in moods)
            NChip(
              key: Key('crMood-$m'),
              label: context.t('mood.$m'),
              selected: d.mood == m,
              onTap: () => setState(() => d.mood = d.mood == m ? null : m),
            ),
        ]),
      if (story && pic == null)
        Wrap(key: const Key('crBgs'), spacing: 10, runSpacing: 10, children: [
          for (var i = 0; i < postGradients.length; i++)
            _BgButton(i: i, on: d.bg == i, onTap: () => setState(() => d.bg = i)),
        ]),
      NButton(
        key: const Key('crGo'),
        label: context.t(com.posting ? 'c.uploading' : 'c.share'),
        onPressed: com.posting ? null : _share,
      ),
    ]);
  }
}

/// The preview (.crPrev): 4:5, or 9:16 and at most 340 px wide for a story, with round corners; the words in
/// white in the middle ("Aa" before there are any) on the post colour or the story's. A photo fills it; a
/// post's words are not shown on it, a story's sit at its bottom in a dark box.
class _Preview extends StatelessWidget {
  const _Preview({required this.story, required this.pic, required this.words, required this.bg});

  final bool story;
  final Uint8List? pic;
  final String words;
  final int bg;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final p = pic;
    final onPic = p != null && story;
    final size = onPic ? 18.0 : postFontSize(words, MediaQuery.sizeOf(context).width);
    final style = display(context, size, color: _white, tracking: 0, height: 1.38, rtlHeight: 1.38)
        .copyWith(shadows: const [postTextShadow]);
    Widget? said;
    if (p == null || story) {
      if (words.isNotEmpty) {
        said = Text(words,
            key: const Key('crPrevT'),
            textAlign: TextAlign.center,
            textDirection: autoDir(context, words),
            style: style);
        if (onPic) {
          said = Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: const BoxDecoration(
                color: Color(0x59000000), borderRadius: BorderRadius.all(Radius.circular(14))),
            child: said,
          );
        }
      } else if (!onPic) {
        // p:empty::before { content: 'Aa'; opacity: .6 }
        said = ExcludeSemantics(child: Opacity(opacity: .6, child: Text('Aa', key: const Key('crAa'), style: style)));
      }
    }
    return LayoutBuilder(builder: (context, box) {
      final w = story ? math.min(box.maxWidth, 340.0) : box.maxWidth;
      return Center(
        child: Container(
          key: const Key('crPrev'),
          width: w,
          height: w * (story ? 16 / 9 : 5 / 4),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            color: p == null ? null : c.soft,
            gradient: p == null ? postGradients[story ? bg.clamp(0, postGradients.length - 1) : 0] : null,
          ),
          child: Stack(fit: StackFit.expand, children: [
            if (p != null)
              Image.memory(
                p,
                key: const Key('crImg'),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            Padding(
              padding: const EdgeInsets.all(30),
              child: Align(alignment: onPic ? Alignment.bottomCenter : Alignment.center, child: said),
            ),
          ]),
        ),
      );
    });
  }
}

/// One of a story's six colours (.bgs button): a 42 px round of it in a ring of the page's colour, a line
/// round that, the chosen one's teal and thicker.
class _BgButton extends StatelessWidget {
  const _BgButton({required this.i, required this.on, required this.onTap});

  final int i;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return Pressable(
      key: Key('crBg-$i'),
      onTap: onTap,
      toggled: on,
      radius: const BorderRadius.all(Radius.circular(21)),
      child: Semantics(
        label: '${i + 1}',
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: postGradients[i],
            border: Border.all(color: c.bg, width: 3),
            // box-shadow: 0 0 0 1px var(--line); pressed 0 0 0 2.5px var(--teal)
            boxShadow: [BoxShadow(color: on ? c.teal : c.line, spreadRadius: on ? 2.5 : 1)],
          ),
        ),
      ),
    );
  }
}

/// Before you can post (#crGate): join first, with a link to the community, where the nickname is chosen.
class _Gate extends StatefulWidget {
  const _Gate({super.key});

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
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
    // .cmNote, its link (a) teal and bold.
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
