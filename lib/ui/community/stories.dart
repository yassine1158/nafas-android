/// The community's stories (js/community/stories.js, css/community.css .stories … .sty .plus, #story …
/// .stFt): the row of rings on the feed, and the full-screen viewer. A story is a photo or a short text on
/// a colour, up for a day. Each shows for a while, then the next, then the next person's; a tap on the
/// start third goes back, elsewhere forward; a hold pauses; a reply goes to the person as a message.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../community/blob_image.dart';
import '../../community/community.dart';
import '../../core/community.dart' show Lim, Person, PersonStory, cleanStr;
import '../icons.dart';
import '../layer.dart' show layerTheme;
import '../live.dart';
import '../router.dart';
import '../scope.dart';
import '../sub_page.dart' show gutters;
import '../theme.dart';
import '../widgets.dart';
import 'block.dart' show showPersonActions;
import 'people.dart';
import 'post_card.dart' show postFontSize, postGradients, postTextShadow;

const _stWhite = Color(0xFFFFFFFF);

/// A cheered story's heart (.stFt .lk[aria-pressed=true]).
const _stLiked = Color(0xFFFF3040);

/// The stories on the feed (#cmStories): mine first, with a + (a new story while I have none up), then up
/// to 40 others' in [Community.storyList]'s order. It runs past the column's margins to its edges and
/// scrolls sideways; nothing shows when there is nothing in it.
class StoriesRow extends StatelessWidget {
  const StoriesRow({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final me = com.me;
    final canW = com.st == ComState.ready && !com.ro && me != null;
    final list = com.storyList();
    final mine = list.where((p) => p.uid == me).firstOrNull;
    final others = [for (final p in list) if (p.uid != me) p].take(40);
    if (!canW && others.isEmpty) return const SizedBox.shrink();
    // margin: 0 calc(-1 * var(--g)); padding: 2px var(--g) 12px
    final g = gutters(context, max: 620), centre = math.max(0.0, (MediaQuery.sizeOf(context).width - 620) / 2);
    return Container(
      key: const Key('cmStories'),
      margin: EdgeInsets.symmetric(horizontal: centre),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(g.left - centre, 2, g.right - centre, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          if (canW)
            _StyButton(
              id: 'me',
              uid: me,
              name: com.joined ? com.mine!.nick : '',
              label: context.t('c.you'),
              ring: mine != null,
              unseen: mine != null && com.hasUnseen(mine),
              plus: true,
              onTap: () {
                if (mine != null) {
                  unawaited(openStory(context, me));
                } else if (!com.needJoin()) {
                  com.newPost.kind = 'story';
                  NafasScope.read(context).nav.go('create');
                }
              },
            ),
          for (final p in others)
            _StyButton(
              id: p.uid,
              uid: p.uid,
              name: p.name,
              label: p.name,
              ring: true,
              unseen: com.hasUnseen(p),
              doctor: p.doctor != null,
              onTap: () => unawaited(openStory(context, p.uid)),
            ),
        ]),
      ),
    );
  }
}

/// One place in the row (.sty): the ring (warm while one is new, a doctor's blue, grey once all are seen)
/// around the picture, or mine alone as big as a ring with a +; the name under it.
class _StyButton extends StatelessWidget {
  const _StyButton({
    required this.id,
    required this.uid,
    required this.name,
    required this.label,
    required this.ring,
    required this.unseen,
    required this.onTap,
    this.doctor = false,
    this.plus = false,
  });

  final String id, uid, name, label;
  final bool ring, unseen, doctor, plus;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final style = text(context, 13, color: c.ink, height: 1.2);
    return Pressable(
      key: Key('sty-$id'),
      onTap: onTap,
      child: SizedBox(
        width: 76,
        child: Column(spacing: 6, children: [
          SizedBox(
            width: 70,
            height: 70,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                child: ring
                    ? StoryRing(
                        unseen: unseen, doctor: doctor, child: ComAvatar(uid: uid, name: name, size: 58, fontSize: 26))
                    : ComAvatar(uid: uid, name: name, size: 70, fontSize: 26),
              ),
              if (plus)
                PositionedDirectional(
                  end: -2,
                  bottom: -2,
                  child: ExcludeSemantics(
                    child: Container(
                      key: const Key('styPlus'),
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle, color: c.teal2, border: Border.all(color: c.bg, width: 3)),
                      child: const Text('+',
                          style: TextStyle(
                            fontFamily: displayFamily,
                            fontFamilyFallback: displayFallback,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            height: 1,
                            color: _stWhite,
                          )),
                    ),
                  ),
                ),
            ]),
          ),
          // .nm: one line, "…" past 76 px; "Your story" gets smaller first (.fit).
          if (plus)
            FitText(label, style: style, overflow: TextOverflow.ellipsis)
          else
            Text(label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                textDirection: autoDir(context, label),
                style: style),
        ]),
      ),
    );
  }
}

/// Opens [uid]'s stories over everything (openStory): from their first one not seen yet, then on to the
/// next people's in the row's order. Someone with none up: their profile.
Future<void> openStory(BuildContext context, String uid) async {
  final list = NafasScope.read(context).community.storyList(), i = list.indexWhere((p) => p.uid == uid);
  if (i < 0) return openUser(context, uid);
  await openLayer<void>(context, StoryViewer(people: list, start: i));
}

/// The stories, full screen (#story): a bar for each of the person's (the one on screen filling up), who
/// and when, the story, and under it a reply box and a heart; mine have a bin in their place. The person's
/// time counts only while the app is in front, nothing is held and nothing is being typed.
class StoryViewer extends StatefulWidget {
  const StoryViewer({super.key, required this.people, required this.start});

  /// The people with stories up, in the row's order, as they were when it opened.
  final List<Person> people;

  /// Whose come first.
  final int start;

  @override
  State<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<StoryViewer> with SingleTickerProviderStateMixin {
  late final Community _com = NafasScope.read(context).community;
  late final FrontTicker _ticker;
  final _bar = ValueNotifier<double>(0);
  final _reply = TextEditingController();
  final _typing = FocusNode(), _keys = FocusNode();
  ModalRoute<Object?>? _route;

  /// Whose stories are on screen, and which of theirs.
  late int _ai = widget.start, _pi;

  /// How long the story has been on screen, and how long it stays, in ms.
  double _el = 0, _dur = 1;

  /// While a finger is down on the story: the time of the frame it went down in.
  Duration? _downAt;

  /// Closed or closing: nothing moves any more.
  var _gone = false;

  Person get _who => widget.people[_ai];
  PersonStory get _story => _who.stories[_pi];

  @override
  void initState() {
    super.initState();
    _pi = _firstNew(_who);
    _seg();
    _ticker = FrontTicker(this, _frame)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _bar.dispose();
    _reply.dispose();
    _typing.dispose();
    _keys.dispose();
    super.dispose();
  }

  /// [p]'s first story not seen yet, or their first.
  int _firstNew(Person p) => math.max(0, p.stories.indexWhere((s) => !_com.seen(s.key)));

  /// The story on screen starts (storySeg): from nothing, for 6 s if a picture, else 4.5 s and 35 ms a
  /// character, at most 12 s. It is seen from now on (once the frame is built: the feed under it redraws).
  void _seg() {
    final x = _story;
    _el = 0;
    _dur = (x.img ?? '').isNotEmpty ? 6000 : math.min(12000, 4500 + x.text.runes.length * 35);
    _bar.value = 0;
    SchedulerBinding.instance.addPostFrameCallback((_) => _com.markSeen(x.key));
  }

  /// One frame (storyFrame): the time goes by unless held or typing; at the end, the next story.
  void _frame(double dt) {
    if (_gone) return;
    // Back took it away.
    if (!(_route?.isActive ?? true)) return _stop();
    // A question over the stories (the ⋯) holds the time too.
    if (_downAt == null && !_typing.hasFocus && (_route?.isCurrent ?? true)) _el += dt * 1000;
    _bar.value = math.min(1, _el / _dur);
    if (_el >= _dur) _step(1);
  }

  /// The next story [d] = 1, or the one before (storyStep): after a person's last, the next person's first
  /// not seen yet; before their first, the person before's first; after the last of all, closed.
  void _step(int d) {
    if (_gone) return;
    if (d > 0) {
      if (_pi < _who.stories.length - 1) {
        _pi++;
      } else if (_ai < widget.people.length - 1) {
        _ai++;
        _pi = _firstNew(_who);
      } else {
        return _close();
      }
    } else if (_pi > 0) {
      _pi--;
    } else if (_ai > 0) {
      _ai--;
      _pi = 0;
    }
    setState(_seg);
  }

  void _stop() {
    _gone = true;
    _downAt = null;
    _ticker.stop();
  }

  /// Closes the stories (closeStory).
  void _close() {
    if (_gone) return;
    _stop();
    final r = _route;
    if (r == null || !r.isActive) return;
    r.isCurrent ? Navigator.of(context).pop() : Navigator.of(context).removeRoute(r);
  }

  void _press(PointerDownEvent _) => _downAt = SchedulerBinding.instance.currentSystemFrameTimeStamp;

  /// A finger lifted from the story: a quick tap (under 260 ms) on it moves, back on its start third and
  /// forward elsewhere; a longer one only held it.
  void _lift(PointerUpEvent e, Size size) {
    final at = _downAt;
    if (at == null) return;
    _downAt = null;
    final quick = SchedulerBinding.instance.currentSystemFrameTimeStamp - at < const Duration(milliseconds: 260);
    final p = e.localPosition, w = size.width;
    if (!quick || !(Offset.zero & size).contains(p)) return;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    _step((rtl ? p.dx > w - w / 3 : p.dx < w / 3) ? -1 : 1);
  }

  /// The arrows move (right forward, the other way round in right-to-left languages) unless typing;
  /// Escape closes.
  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      _close();
      return KeyEventResult.handled;
    }
    final right = e.logicalKey == LogicalKeyboardKey.arrowRight;
    if (_typing.hasFocus || (!right && e.logicalKey != LogicalKeyboardKey.arrowLeft)) return KeyEventResult.ignored;
    _step(right != (Directionality.of(context) == TextDirection.rtl) ? 1 : -1);
    return KeyEventResult.handled;
  }

  /// Their profile, in place of the stories.
  void _toUser() {
    final uid = _who.uid;
    _close();
    openUser(context, uid);
  }

  Future<void> _like() => _com.toggleHeart(_story.key);

  /// What can be done about them (the ⋯); blocked, their stories close.
  Future<void> _more() async {
    if (await showPersonActions(context, _who.uid, storyKey: _story.key) && mounted) _close();
  }

  /// Deletes my story and its picture, then closes.
  Future<void> _delete() async {
    if (await _com.deleteStory(_story.key) && mounted) _close();
  }

  /// Sends the reply as a message (`↩ <c.storyReply>: text`); with nothing in it, back to the box.
  Future<void> _send() async {
    if (cleanStr(_reply.text, Lim.msg - 40).isEmpty) {
      _typing.requestFocus();
      return;
    }
    final label = context.t('c.storyReply');
    if (!await _com.replyToStory(_who.uid, label, _reply.text) || !mounted) return;
    _reply.clear();
    _keys.requestFocus();
    _com.say?.call('c.sent');
  }

  @override
  Widget build(BuildContext context) {
    final com = context.com;
    final media = MediaQuery.of(context);
    final p = _who, x = _story, mine = p.uid == com.me;
    final canW = !com.ro && com.joined && !mine;
    // .stIn: at most 460 px wide; on a wide screen a card at most 820 px high. The page ends at the keyboard.
    final wide = media.size.width >= 600, room = media.size.height - media.viewInsets.bottom;
    return Theme(
      data: layerTheme,
      child: Focus(
        focusNode: _keys,
        autofocus: true,
        onKeyEvent: _key,
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: p.name,
          child: Material(
            color: const Color(0xFF05060C),
            child: Padding(
              padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
              child: Center(
                child: SizedBox(
                  key: const Key('stIn'),
                  width: math.min(media.size.width, 460),
                  height: wide ? math.min(room * .92, 820) : room,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(wide ? 16 : 0),
                    child: Stack(fit: StackFit.expand, children: [
                      _Backdrop(key: ValueKey('st-${x.key}'), story: x),
                      Column(children: [
                        _bars(context),
                        _head(context, mine),
                        Expanded(child: _body(context)),
                        if (canW) _foot(context),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// .stBars: a bar for each story of the person's, the ones before full, the one on screen filling up.
  Widget _bars(BuildContext context) {
    Widget fill(double f) =>
        FractionallySizedBox(widthFactor: f, heightFactor: 1, child: const ColoredBox(color: _stWhite));
    return ExcludeSemantics(
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 10 + MediaQuery.paddingOf(context).top, 10, 0),
        child: Row(key: const Key('stBars'), spacing: 4, children: [
          for (var k = 0; k < _who.stories.length; k++)
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(3)),
                child: Container(
                  height: 3,
                  color: const Color(0x61FFFFFF),
                  alignment: AlignmentDirectional.centerStart,
                  child: k == _pi
                      ? ValueListenableBuilder(valueListenable: _bar, builder: (_, f, _) => fill(f))
                      : fill(k < _pi ? 1 : 0),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  /// .stHd: their picture (to their profile), name and badge, how long ago; then the bin on mine, and ×.
  Widget _head(BuildContext context, bool mine) {
    final p = _who;
    return Padding(
      // padding: 10px 8px 10px 12px, whichever way the page reads.
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Row(children: [
        Expanded(
          child: Row(spacing: 8, children: [
            Pressable(
              key: const Key('stUser'),
              onTap: _toUser,
              radius: const BorderRadius.all(Radius.circular(18)),
              child: Semantics(
                label: p.name,
                child: DecoratedBox(
                  // box-shadow: 0 0 0 2px rgba(255,255,255,.7)
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0xB3FFFFFF), spreadRadius: 2)]),
                  child: ComAvatar(uid: p.uid, name: p.name, size: 36, fontSize: 15),
                ),
              ),
            ),
            Flexible(
              child: Text(p.name,
                  key: const Key('stName'),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  textDirection: autoDir(context, p.name),
                  style: text(context, 16, weight: FontWeight.w700, color: _stWhite)),
            ),
            if (p.doctor != null)
              const Padding(padding: EdgeInsetsDirectional.only(start: 4), child: VerifiedBadge()),
            Text(ago(context, _story.at),
                key: const Key('stTime'),
                maxLines: 1,
                softWrap: false,
                style: text(context, 14, color: const Color(0xD9FFFFFF))),
          ]),
        ),
        const SizedBox(width: 8),
        if (mine)
          _StButton(id: 'stDel', glyph: Glyph.bin, size: 20, label: context.t('prog.delete'), onTap: _delete)
        else
          _StButton(id: 'stMore', glyph: Glyph.more, size: 22, label: context.t('c.more'), onTap: _more),
        const SizedBox(width: 8),
        _StButton(id: 'stClose', glyph: Glyph.close, size: 22, label: context.t('sos.close'), onTap: _close),
      ]),
    );
  }

  /// .stBody: the story's words, in the middle on its colour (as big as a text post's), or at the bottom on
  /// its picture. The whole of it is where taps and holds go.
  Widget _body(BuildContext context) {
    final x = _story, pic = (x.img ?? '').isNotEmpty, words = x.text;
    Widget? said;
    if (words.isNotEmpty) {
      final size = pic ? 18.0 : postFontSize(words, MediaQuery.sizeOf(context).width);
      said = Directionality(
        textDirection: autoDir(context, words),
        child: BalancedText(words,
            key: const Key('stText'),
            shrinkWrap: true,
            style: display(context, size, color: _stWhite, tracking: 0, height: 1.38, rtlHeight: 1.38)
                .copyWith(shadows: const [postTextShadow])),
      );
      if (pic) {
        said = Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: const BoxDecoration(
              color: Color(0x59000000), borderRadius: BorderRadius.all(Radius.circular(14))),
          child: said,
        );
      }
    }
    return LayoutBuilder(
      builder: (context, box) => Listener(
        key: const Key('stTap'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: _press,
        onPointerUp: (e) => _lift(e, box.biggest),
        onPointerCancel: (_) => _downAt = null,
        child: Padding(
          padding: EdgeInsets.fromLTRB(30, 24, 30, pic ? 28 : 24),
          child: Align(alignment: pic ? Alignment.bottomCenter : Alignment.center, child: said),
        ),
      ),
    );
  }

  /// .stFt: the reply box, the heart and send, clear of the phone's bar.
  Widget _foot(BuildContext context) {
    final liked = context.com.mine?.hearts.contains(_story.key) ?? false;
    const edge = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(999)),
      borderSide: BorderSide(color: Color(0xA6FFFFFF), width: 1.5),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 10, 10, 12 + MediaQuery.paddingOf(context).bottom),
      child: Row(spacing: 6, children: [
        Expanded(
          child: Semantics(
            label: context.t('com.reply'),
            // dir="auto": the way the words read; empty, the page's way.
            child: ValueListenableBuilder(
              valueListenable: _reply,
              builder: (context, value, _) => TextField(
                key: const Key('stReply'),
                controller: _reply,
                focusNode: _typing,
                textDirection: value.text.isEmpty ? null : autoDir(context, value.text),
                inputFormatters: const [Utf16Limit(300)],
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                onEditingComplete: () {},
                cursorColor: _stWhite,
                decoration: InputDecoration(
                  hintText: context.t('c.replyStory', {'name': _who.name}),
                  hintStyle: text(context, 16, color: const Color(0xD9FFFFFF), height: 1.2),
                  isDense: true,
                  // padding: 0 18px; min-height: 46px.
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: (46 - 16 * 1.2) / 2),
                  constraints: const BoxConstraints(minHeight: 46),
                  border: edge,
                  enabledBorder: edge,
                  focusedBorder: edge,
                  counterText: '',
                ),
                style: text(context, 16, color: _stWhite, height: 1.2),
              ),
            ),
          ),
        ),
        _StButton(
          id: 'stLike',
          glyph: liked ? Glyph.heartFull : Glyph.heartLine,
          size: 28,
          label: context.t('com.support'),
          onTap: _like,
          on: liked,
          color: liked ? _stLiked : _stWhite,
        ),
        _StButton(id: 'stSend', glyph: Glyph.share, size: 28, label: context.t('c.send'), onTap: _send, mirror: true),
      ]),
    );
  }
}

/// What a story sits on (.stBg): its picture, over its colour until it shows; darker at the top and the
/// bottom, for the white on it.
class _Backdrop extends StatelessWidget {
  const _Backdrop({super.key, required this.story});

  final PersonStory story;

  @override
  Widget build(BuildContext context) {
    final img = story.img ?? '';
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: postGradients[story.bg.clamp(0, postGradients.length - 1)]),
        child: Stack(fit: StackFit.expand, children: [
          if (img.isNotEmpty)
            Image(
              image: BlobImage(img, context.com.blobUrl(img)),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          // ::after: linear-gradient(rgba(0,0,0,.4), transparent 18%, transparent 70%, rgba(0,0,0,.5))
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0x80000000)],
                stops: [0, .18, .7, 1],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A 44 px round button in the viewer (.stHd .close, .stFt button): white, its icon [size] px.
class _StButton extends StatelessWidget {
  const _StButton({
    required this.id,
    required this.glyph,
    required this.size,
    required this.label,
    required this.onTap,
    this.on,
    this.color = _stWhite,
    this.mirror = false,
  });

  final String id, glyph, label;
  final double size;
  final VoidCallback onTap;

  /// For the heart (aria-pressed): whether it is on.
  final bool? on;
  final Color color;
  final bool mirror;

  @override
  Widget build(BuildContext context) => Pressable(
        key: Key(id),
        onTap: onTap,
        toggled: on,
        radius: const BorderRadius.all(Radius.circular(22)),
        child: Semantics(
          label: label,
          child: SizedBox(
              width: 44, height: 44, child: Center(child: Svg(glyph, size: size, color: color, mirror: mirror))),
        ),
      );
}
