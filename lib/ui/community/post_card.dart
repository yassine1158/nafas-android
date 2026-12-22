/// A post as the web app draws it (js/community/feed.js postHtml, css/community.css .post … .bigHeart): who
/// wrote it, its picture or its words on a colour, the cheers, the comments and a reply box, its menu, and
/// the big heart of a double tap.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../community/blob_image.dart';
import '../../community/community.dart';
import '../../core/community.dart' show FeedItem, Lim, cleanStr, hashN;
import '../icons.dart';
import '../router.dart';
import '../scope.dart';
import '../sub_page.dart' show gutters;
import '../theme.dart';
import '../widgets.dart';
import 'people.dart';
import 'stories.dart';

/// The colours text posts and stories sit on (data.js PG).
const postGradients = [
  CssLinearGradient(140, colors: [Color(0xFF1846D1), Color(0xFF5FB8FF)]),
  CssLinearGradient(140, colors: [Color(0xFFFF6A5C), Color(0xFFFFB347)]),
  CssLinearGradient(140, colors: [Color(0xFF0F9B8E), Color(0xFF5FD3A6)]),
  CssLinearGradient(140, colors: [Color(0xFFE8325F), Color(0xFFFF9A6B)]),
  CssLinearGradient(140, colors: [Color(0xFF0B1D55), Color(0xFF3B74F0)]),
  CssLinearGradient(140, colors: [Color(0xFF2B2D42), Color(0xFF5C6B8A)]),
];

const _hardDay = CssLinearGradient(140, colors: [Color(0xFFC2185B), Color(0xFFFF7262)]);

/// A doctor's post: white going to a pale blue (.drM).
const _doctorCard = CssLinearGradient(160, colors: [Color(0xFFFFFFFF), Color(0xFFE3ECFF)]);
const _doctorInk = Color(0xFF0B1533);
const _doctorBlue = Color(0xFF1846D1);
const _cheered = Color(0xFFFF3040);
const _bad = Color(0xFFED4956);

/// A text post's colour (data.js bgOf): one of [postGradients] by its key, the warm one on a hard day.
Gradient postBackground(FeedItem p) => p.mood == 'hard' ? _hardDay : postGradients[hashN(p.key) % postGradients.length];

/// How big a text post's words are (data.js fsOf), by how many characters it has, on a screen [width] wide.
double postFontSize(String text, double width) {
  final n = text.runes.length, vw = width / 100;
  double clamp(double lo, double v, double hi) => math.max(lo, math.min(v, hi));
  return n < 50
      ? clamp(24, 7 * vw, 34)
      : n < 120
          ? clamp(20, 5.4 * vw, 26)
          : n < 260
              ? clamp(17, 4.4 * vw, 21)
              : 15;
}

/// The name a post or a comment is shown with (data.js who): a doctor's, else the nickname.
String _nameOf(FeedItem x) => x.doctor?.name ?? (x.nick.isNotEmpty ? x.nick : '…');

/// A post (article.post): in the feed its last two comments, and a reply box when asked for; on its own
/// page ([full]) every comment, and the reply box always.
class PostCard extends StatefulWidget {
  const PostCard({super.key, required this.post, this.full = false});

  final FeedItem post;
  final bool full;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late final TextEditingController _reply;
  final _focus = FocusNode();

  /// The menu and its button: a tap anywhere else closes the menu.
  final _menuGroup = Object();
  Offset _tapAt = Offset.zero;

  FeedItem get _p => widget.post;

  @override
  void initState() {
    super.initState();
    // What was typed in the feed's box before it was drawn anew (com.replyText).
    final com = NafasScope.read(context).community;
    _reply = TextEditingController(text: !widget.full && com.reply == _p.key ? com.replyText : '');
  }

  @override
  void dispose() {
    _reply.dispose();
    _focus.dispose();
    super.dispose();
  }

  Community get _com => NafasScope.read(context).community;

  /// The reply button: opens or closes the box (on a post's page it is always open) and puts the cursor in it.
  void _openReply() {
    final com = _com;
    if (com.needJoin()) return;
    _reply.clear();
    com.replyText = '';
    com.reply = com.reply == _p.key ? null : _p.key;
    if (widget.full || com.reply == _p.key) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  Future<void> _send() async {
    if (cleanStr(_reply.text, Lim.reply).isEmpty) {
      _focus.requestFocus();
      return;
    }
    if (await _com.addReply(_p.key, _reply.text) && mounted) _reply.clear();
  }

  /// Copies the post's words and who wrote them (feed.js sharePost).
  Future<void> _share() async {
    final say = _com.say;
    try {
      await Clipboard.setData(ClipboardData(text: '${_p.text}\n— ${_nameOf(_p)} · Nafas'));
      say?.call('toast.copied');
    } on Object {
      say?.call('toast.copyFail');
    }
  }

  Future<void> _delete() async {
    final nav = NafasScope.read(context).nav;
    if (await _com.deletePost(_p.id) && widget.full) nav.go('community');
  }

  void _doubleTap() {
    popHeart(context, _tapAt);
    unawaited(_com.toggleHeart(_p.key, onlyOn: true));
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final p = _p, key = p.key, mine = p.uid == com.me, canW = !com.ro && com.st == ComState.ready;
    final g = gutters(context, max: 620);
    final side = EdgeInsets.only(left: g.left, right: g.right);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final menuOpen = com.menu == key;
    final many = !widget.full && p.replies.length > 2;
    final liked = com.mine?.hearts.contains(key) ?? false, saved = com.isSaved(key);
    final small = text(context, 15, color: c.muted);
    final capDir = autoDir(context, '${_nameOf(p)}${p.text}');

    Widget line(Widget child) => Padding(padding: side, child: child);

    // A word that is a button, as wide as itself (.vall, .addC).
    Widget wordButton(String k, String words, VoidCallback? onTap, TextStyle style) => line(Align(
          alignment: AlignmentDirectional.centerStart,
          child: Pressable(
            key: Key(k),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child: Align(
                widthFactor: 1,
                heightFactor: 1,
                alignment: AlignmentDirectional.centerStart,
                child: Text(words, style: style),
              ),
            ),
          ),
        ));

    Widget action(String k, String label, String icon, VoidCallback? onTap, {bool? toggled, Color? colour}) =>
        Pressable(
          key: Key(k),
          onTap: onTap,
          toggled: toggled,
          radius: const BorderRadius.all(Radius.circular(22)),
          child: Semantics(
            label: label,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(child: Svg(icon, size: 26, color: colour ?? c.ink)),
            ),
          ),
        );

    final items = <Widget>[
      line(_Header(post: p, canW: canW, menuOpen: menuOpen, menuGroup: _menuGroup)),
      _media(context, c, g),
      // .pA: margin 0 -10px.
      Padding(
        padding: EdgeInsets.only(left: g.left - 10, right: g.right - 10),
        child: Row(children: [
          action('heart-$key', context.t('com.support'), liked ? Glyph.heartFull : Glyph.heartLine,
              canW ? () => com.toggleHeart(key) : null,
              toggled: liked, colour: liked ? _cheered : null),
          if (canW) action('reply-$key', context.t('com.reply'), Glyph.comment, _openReply),
          if (!mine && canW)
            action('chat-$key', context.t('c.message'), Glyph.share, () => openChat(context, p.uid))
          else
            action('share-$key', context.t('c.share'), Glyph.share, _share),
          const Spacer(),
          action('save-$key', context.t('c.save'), saved ? Glyph.saveFull : Glyph.saveLine,
              () => com.toggleSaved(key),
              toggled: saved),
        ]),
      ),
      if (p.hearts > 0)
        line(Text(context.t('c.likes', {'n': context.fmtInt(p.hearts)}),
            key: Key('lkN-$key'), style: text(context, 15, weight: FontWeight.w700, color: c.ink))),
      if ((p.img ?? '').isNotEmpty && p.text.isNotEmpty)
        line(Text.rich(
          TextSpan(children: [
            TextSpan(text: _nameOf(p), style: const TextStyle(fontWeight: FontWeight.w700)),
            _gap(4, capDir),
            TextSpan(text: p.text),
          ]),
          key: Key('cap-$key'),
          textDirection: capDir,
          style: text(context, 15, color: c.ink, height: 1.45),
        )),
      if (many)
        wordButton('vall-$key', context.t('c.comments', {'n': context.fmtInt(p.replies.length)}),
            () => openPost(context, key), small),
      for (final r in many ? p.replies.sublist(p.replies.length - 2) : p.replies)
        line(_Comment(reply: r, canW: canW)),
      line(Text(ago(context, p.at), key: Key('pT-$key'), style: text(context, 13, color: c.muted))),
      if (canW)
        if (widget.full || com.reply == key)
          line(_form(context, c, com))
        else
          wordButton('addC-$key', context.t('com.replyPh'), _openReply, small),
    ];

    return Stack(key: Key('post-$key'), children: [
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: items),
        // padding-bottom: 16px; the line under the post.
        const SizedBox(height: 16),
        line(SizedBox(height: 1, child: ColoredBox(color: c.line))),
      ]),
      if (menuOpen)
        PositionedDirectional(
          top: 48,
          end: rtl ? g.left : g.right,
          child: TapRegion(
            groupId: _menuGroup,
            onTapOutside: (_) => com.menu = null,
            child: _Menu(
              post: p,
              mine: mine,
              canW: canW,
              maxWidth: MediaQuery.sizeOf(context).width - g.left - g.right,
              onDelete: _delete,
              onShare: _share,
            ),
          ),
        ),
    ]);
  }

  /// The picture, or the words on their colour (.pM): the phone's whole width under 600 px, else inside the
  /// column with round corners; 4 by 5. A double tap cheers.
  Widget _media(BuildContext context, NafasColors c, EdgeInsets g) {
    final com = context.com;
    final p = _p, key = p.key, img = p.img ?? '';
    final w = MediaQuery.sizeOf(context).width;
    final narrow = w <= 599;
    // margin-inline: calc(-1 * var(--g)), --g being max(5vw, 16px).
    final bleed = math.max(16.0, w * .05);
    final radius = narrow ? BorderRadius.zero : const BorderRadius.all(Radius.circular(8));
    final doctor = p.doctor != null;
    final mood = p.mood == null
        ? null
        : PositionedDirectional(
            bottom: 14,
            start: 14,
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(999)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                child: Container(
                  key: Key('mood-$key'),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  color: const Color(0x4D000000),
                  child: Text(context.t('mood.${p.mood}'),
                      key: Key('mt-$key'),
                      style: _label(context, const Color(0xFFFFFFFF))),
                ),
              ),
            ),
          );
    final Widget inside = img.isNotEmpty
        ? Stack(fit: StackFit.expand, children: [
            Image(
              image: BlobImage(img, com.blobUrl(img)),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              // A picture that does not load (alt=""): the soft colour behind it.
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
            ?mood,
          ])
        : Stack(fit: StackFit.expand, children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 30),
              child: Center(
                child: Directionality(
                  textDirection: autoDir(context, p.text),
                  child: BalancedText(
                    p.text,
                    key: Key('pText-$key'),
                    style: display(context, postFontSize(p.text, w),
                        color: doctor ? _doctorInk : const Color(0xFFFFFFFF),
                        tracking: 0,
                        height: 1.38,
                        rtlHeight: 1.38).copyWith(
                      // text-shadow: 0 2px 16px rgba(0,0,0,.18), as CSS blurs it.
                      shadows: doctor
                          ? null
                          : const [postTextShadow],
                    ),
                  ),
                ),
              ),
            ),
            if (doctor)
              PositionedDirectional(
                top: 14,
                start: 14,
                child: Row(key: Key('drT-$key'), mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                  const VerifiedBadge(size: 18, color: _doctorBlue),
                  Text(context.t('com.dr'), style: _label(context, _doctorBlue)),
                ]),
              ),
            ?mood,
          ]);
    return Padding(
      padding: narrow
          ? EdgeInsets.only(left: g.left - bleed, right: g.right - bleed)
          : EdgeInsets.only(left: g.left, right: g.right),
      child: GestureDetector(
        onDoubleTapDown: (d) => _tapAt = d.globalPosition,
        onDoubleTap: _doubleTap,
        child: AspectRatio(
          aspectRatio: 4 / 5,
          child: DecoratedBox(
            key: Key('pM-$key'),
            decoration: BoxDecoration(
              color: img.isNotEmpty ? c.soft : null,
              gradient: img.isNotEmpty ? null : (doctor ? _doctorCard : postBackground(p)),
              borderRadius: radius,
              // box-shadow: inset 0 0 0 1px var(--line)
              border: doctor && img.isEmpty ? Border.all(color: c.line) : null,
            ),
            child: ClipRRect(borderRadius: radius, child: inside),
          ),
        ),
      ),
    );
  }

  /// The reply box (.rpF): my picture, the words, Post.
  Widget _form(BuildContext context, NafasColors c, Community com) => Container(
        key: Key('rpF-${_p.key}'),
        padding: const EdgeInsets.only(top: 8),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
        child: Row(spacing: 8, children: [
          ComAvatar(uid: com.me ?? '', name: com.mine?.nick ?? '', size: 32, fontSize: 13),
          Expanded(
            child: Semantics(
              label: context.t('com.reply'),
              // dir="auto": the way the words read; empty, the page's way (the web's reads left to right).
              child: ValueListenableBuilder(
                valueListenable: _reply,
                builder: (context, value, _) => TextField(
                  controller: _reply,
                  textDirection: value.text.isEmpty ? null : autoDir(context, value.text),
                  focusNode: _focus,
                  inputFormatters: const [Utf16Limit(Lim.reply)],
                  textInputAction: TextInputAction.send,
                  // The feed keeps what is typed while it draws anew; a post's page keeps it in its box.
                  onChanged: widget.full ? null : (v) => com.replyText = v,
                  onSubmitted: (_) => _send(),
                  // Sending keeps the keyboard: in the feed the box closes, on a post's page it stays for more.
                  onEditingComplete: () {},
                  decoration: InputDecoration(
                    hintText: context.t('com.replyPh'),
                    hintStyle: text(context, 16, color: c.muted, height: 1.2),
                    border: InputBorder.none,
                    isDense: true,
                    // padding: 0 4px; min-height: 44px.
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                    constraints: const BoxConstraints(minHeight: 44),
                    counterText: '',
                  ),
                  style: nInputText(context),
                ),
              ),
            ),
          ),
          Pressable(
            key: Key('rpGo-${_p.key}'),
            onTap: _send,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              child: Text(context.t('com.post'),
                  style: text(context, 16, weight: FontWeight.w700, color: c.teal2)),
            ),
          ),
        ]),
      );
}

/// CSS blurs a text shadow of 16 px as a sigma of 8; Flutter's blurRadius gives 0.57735 r + 0.5.
const _textBlur = (16 / 2 - .5) / .57735;

/// The shadow under a text post's or a story's words (text-shadow: 0 2px 16px rgba(0,0,0,.18)).
const postTextShadow = Shadow(color: Color(0x2E000000), offset: Offset(0, 2), blurRadius: _textBlur);

/// The small words on a post's picture (.mt, .drT): 600 13px in the display font, line-height normal.
TextStyle _label(BuildContext context, Color colour) => display(context, 13,
    color: colour, tracking: 0, height: displayNormal(13), rtlHeight: displayNormalArabic(13));

/// Who wrote a post (.pH): their picture (ringed while they have a story up), their name and what they
/// are, a Follow button, the menu's button.
class _Header extends StatelessWidget {
  const _Header({required this.post, required this.canW, required this.menuOpen, required this.menuGroup});

  final FeedItem post;
  final bool canW, menuOpen;
  final Object menuGroup;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final p = post, key = p.key, name = _nameOf(p), stories = com.people[p.uid]?.stories ?? const [];
    final day = p.day ?? 0;
    final sub = [
      if (p.doctor?.spec case final spec? when spec.isNotEmpty) spec,
      if (day > 0) context.t('photo.day', {'n': context.fmtInt(day)}),
    ].join(' · ');
    // .pH .rg: 44 px with a 2 px ring, and 2 px of the page's colour inside it; 40 px without a story.
    final picture = ComAvatar(uid: p.uid, name: name, size: stories.isEmpty ? 40 : 36, fontSize: 16);
    return Row(spacing: 10, children: [
      if (stories.isEmpty)
        SizedBox(key: Key('ring-$key'), width: 44, height: 44, child: Center(child: picture))
      else
        // .stOpen: the ring opens their stories.
        Pressable(
          key: Key('ring-$key'),
          onTap: () => openStory(context, p.uid),
          radius: const BorderRadius.all(Radius.circular(22)),
          child: Semantics(
            label: name,
            child: SizedBox(
              width: 44,
              height: 44,
              child: StoryRing(width: 2, unseen: stories.any((s) => !com.seen(s.key)), child: picture),
            ),
          ),
        ),
      Expanded(
        child: Pressable(
          onTap: () => openUser(context, p.uid),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text.rich(
              TextSpan(children: [
                TextSpan(text: name),
                if (p.doctor != null) const WidgetSpan(alignment: PlaceholderAlignment.aboveBaseline,
                    baseline: TextBaseline.alphabetic, child: _Badge()),
              ]),
              key: Key('who-$key'),
              textDirection: autoDir(context, name),
              style: text(context, 15, weight: FontWeight.w700, color: c.ink, height: 1.3),
            ),
            if (sub.isNotEmpty)
              Text(sub, textDirection: autoDir(context, sub), style: text(context, 13, color: c.muted, height: 1.3)),
          ]),
        ),
      ),
      if (!(p.uid == com.me) && canW && !com.following(p.uid))
        Pressable(
          key: Key('fol-$key'),
          onTap: () => com.toggleFollow(p.uid),
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            alignment: Alignment.center,
            child: Text(context.t('c.follow'), style: text(context, 15, weight: FontWeight.w700, color: c.teal2)),
          ),
        ),
      TapRegion(
        groupId: menuGroup,
        child: Pressable(
          key: Key('menu-$key'),
          onTap: () => com.menu = menuOpen ? null : key,
          radius: const BorderRadius.all(Radius.circular(12)),
          child: Semantics(
            label: context.t('c.more'),
            expanded: menuOpen,
            child: SizedBox(width: 44, height: 44, child: Center(child: Svg(Glyph.more, size: 22, color: c.muted))),
          ),
        ),
      ),
    ]);
  }
}

/// [width] px of space that a line never breaks at, before or after it, like the web's margins on a word, in a
/// line that reads [dir]: a mark of that direction (U+200E or U+200F, which shows nothing) spaced out, so that the
/// space keeps to the words before it whichever way what follows reads, then a word joiner (U+2060). Read as
/// [read]. A WidgetSpan would do for the space, but a line may always break before one.
InlineSpan _gap(double width, TextDirection dir, {String read = ''}) => TextSpan(children: [
      TextSpan(
        text: dir == TextDirection.rtl ? '\u200F' : '\u200E',
        style: TextStyle(letterSpacing: width),
        semanticsLabel: read,
      ),
      const TextSpan(text: '\u2060', semanticsLabel: ''),
    ]);

/// A doctor's badge after a name (.vf): 4 px after it, its bottom 2 px under the line's baseline
/// (vertical-align: -2px), without making the line taller.
class _Badge extends StatelessWidget {
  const _Badge();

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

/// A comment (.cmt): the name, the words and how long ago, then a bin on mine or a flag on another's.
class _Comment extends StatelessWidget {
  const _Comment({required this.reply, required this.canW});

  final FeedItem reply;
  final bool canW;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final r = reply, name = _nameOf(r), when = ago(context, r.at), dir = autoDir(context, '$name${r.text}');
    final (String, String, VoidCallback)? act = r.uid == com.me
        ? (context.t('prog.delete'), Glyph.bin, () => com.deleteReply(r.id))
        : canW
            ? (context.t('com.report'), Glyph.flag, () => com.report(r.key))
            : null;
    return Row(key: Key('cmt-${r.key}'), crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
      Expanded(
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.w700)),
            _gap(4, dir),
            if (r.doctor != null)
              const WidgetSpan(
                  alignment: PlaceholderAlignment.aboveBaseline, baseline: TextBaseline.alphabetic, child: _Badge()),
            TextSpan(text: ' ${r.text}'),
            // The time: 8 px after the last word and on its line, never broken (white-space: nowrap), as on the
            // web; read as words of its own.
            _gap(8, dir, read: ' '),
            TextSpan(
              text: when.replaceAll(' ', '\u00A0'),
              semanticsLabel: when,
              style: text(context, 13, color: c.muted, height: 1.45),
            ),
          ]),
          key: Key('cmtT-${r.key}'),
          textDirection: dir,
          style: text(context, 15, color: c.ink, height: 1.45),
        ),
      ),
      if (act case (final label, final icon, final onTap))
        // .cmt .ib: 36 px, 6 px up into the line above.
        SizedBox(
          width: 36,
          height: 30,
          child: OverflowBox(
            maxHeight: 36,
            alignment: Alignment.bottomCenter,
            child: Pressable(
              key: Key('cmtX-${r.key}'),
              onTap: onTap,
              radius: const BorderRadius.all(Radius.circular(12)),
              child: Semantics(
                label: label,
                child: SizedBox(width: 36, height: 36, child: Center(child: Svg(icon, size: 16, color: c.muted))),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// A post's menu (.pMenu): delete mine or report another's, share, their profile.
class _Menu extends StatelessWidget {
  const _Menu({
    required this.post,
    required this.mine,
    required this.canW,
    required this.maxWidth,
    required this.onDelete,
    required this.onShare,
  });

  final FeedItem post;
  final bool mine, canW;
  final double maxWidth;
  final VoidCallback onDelete, onShare;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final rows = [
      if (mine)
        ('pmDel', Glyph.bin, context.t('prog.delete'), onDelete, true)
      else if (canW)
        ('pmReport', Glyph.flag, context.t('com.report'), () => com.report(post.key), true),
      ('pmShare', Glyph.share, context.t('c.share'), onShare, false),
      if (!mine) ('pmUser', Glyph.person, context.t('c.viewProfile'), () => openUser(context, post.uid), false),
    ];
    return Container(
      key: Key('pMenu-${post.key}'),
      constraints: BoxConstraints(minWidth: 210, maxWidth: math.max(210, maxWidth)),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.line),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        boxShadow: [cssShadow(0, 18, 40, -16, const Color.fromRGBO(10, 20, 60, .4))],
      ),
      child: IntrinsicWidth(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, (k, icon, words, onTap, bad)) in rows.indexed)
            Pressable(
              key: Key(k),
              onTap: () {
                com.menu = null;
                onTap();
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 50),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: i == 0 ? null : BoxDecoration(border: Border(top: BorderSide(color: c.line))),
                child: Row(spacing: 10, children: [
                  Svg(icon, size: 20, color: bad ? _bad : c.ink),
                  Flexible(
                    child: Text(words,
                        style: text(context, 16, weight: FontWeight.w600, color: bad ? _bad : c.ink)),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// The big white heart of a double tap (.bigHeart), centred on [at]: it pops, then rises and fades, over
/// everything; not when the phone asks for less motion.
void popHeart(BuildContext context, Offset at) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _BigHeart(at: at, done: () => entry.remove()));
  Overlay.of(context, rootOverlay: true).insert(entry);
}

class _BigHeart extends StatefulWidget {
  const _BigHeart({required this.at, required this.done});

  final Offset at;
  final VoidCallback done;

  @override
  State<_BigHeart> createState() => _BigHeartState();
}

class _BigHeartState extends State<_BigHeart> with SingleTickerProviderStateMixin {
  // animation: hpop .9s ease-out forwards; the heart is taken away at 950 ms.
  late final _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  late final Timer _end;

  static final _heart = Stack(clipBehavior: Clip.none, children: [
    // filter: drop-shadow(0 8px 24px rgba(0,0,0,.35))
    Transform.translate(
      offset: const Offset(0, 8),
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: const Svg(Glyph.heartFull, size: 110, color: Color(0x59000000)),
      ),
    ),
    const Svg(Glyph.heartFull, size: 110, color: Color(0xFFFFFFFF)),
  ]);

  @override
  void initState() {
    super.initState();
    _end = Timer(const Duration(milliseconds: 950), widget.done);
  }

  @override
  void dispose() {
    _end.cancel();
    _run.dispose();
    super.dispose();
  }

  /// @keyframes hpop at [t]: the scale, how far up (before the scale), the opacity. Each step eases out.
  static (double, double, double) frame(double t) {
    double step(double a, double b) => Curves.easeOut.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
    double lerp(double a, double b, double f) => a + (b - a) * f;
    final scale = t < .15
        ? lerp(0, 1.25, step(0, .15))
        : t < .3
            ? lerp(1.25, .95, step(.15, .3))
            : t < .45
                ? lerp(.95, 1, step(.3, .45))
                : t < .7
                    ? 1.0
                    : lerp(1, .7, step(.7, 1));
    final up = t < .7 ? 0.0 : lerp(0, -40, step(.7, 1));
    final opacity = t < .15
        ? step(0, .15)
        : t < .7
            ? 1.0
            : 1 - step(.7, 1);
    return (scale, up, opacity);
  }

  @override
  Widget build(BuildContext context) => Positioned(
        left: widget.at.dx - 55,
        top: widget.at.dy - 55,
        child: IgnorePointer(
          child: SizedBox(
            key: const Key('bigHeart'),
            width: 110,
            height: 110,
            child: AnimatedBuilder(
              animation: _run,
              builder: (context, child) {
                final (scale, up, opacity) = frame(_run.value);
                // transform: scale(s) translateY(y): the rise is scaled too.
                return Opacity(
                  opacity: opacity,
                  child: Transform.translate(
                    offset: Offset(0, up * scale),
                    child: Transform.scale(scale: scale, child: child),
                  ),
                );
              },
              child: _heart,
            ),
          ),
        ),
      );
}
