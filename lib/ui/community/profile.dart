/// A person's profile (js/community/profile.js, css/community.css .uTop … .uTabs): their picture, ringed while
/// they have a story up; their posts, followers and following; their name, what they are, their bio and how
/// long they have been smoke-free; Follow and Message, or on mine Edit profile and Share; their posts in a
/// grid. The followers and following lists, and the window that edits mine.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../community/blob_image.dart';
import '../../community/community.dart';
import '../../community/pictures.dart' show jpegOf, pickPicture;
import '../../core/community.dart' show FeedItem, Follow, Lim, Person, cleanStr, hashN, jsTrim;
import '../icons.dart';
import '../pickers.dart';
import '../router.dart' show openChat;
import '../scope.dart';
import '../sub_page.dart';
import '../theme.dart';
import '../widgets.dart';
import 'block.dart';
import 'explore.dart' show PostGrid;
import 'feed.dart' show JoinFirstNote;
import 'people.dart';
import 'stories.dart' show openStory;

/// Mine ([mine], the community's own page 'user') or the one opened ('person', a sub-page with their name).
class UserPage extends StatelessWidget {
  const UserPage({super.key, required this.mine});

  final bool mine;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final uid = mine ? com.me : com.viewUser;
    final p = uid == null ? null : com.people[uid];
    final muted = text(context, 16, color: c.muted);
    final blocked = uid != null && com.isBlocked(uid);
    final other = !mine && uid != null && uid != com.me && com.st == ComState.ready && (p != null || blocked);
    return NafasPage(
      id: mine ? 'user' : 'person',
      title: mine || uid == null ? null : com.nameOf(uid),
      titleExtra: other ? PersonMore(uid: uid) : null,
      maxWidth: 620,
      children: [
        // .ig: 14 px under the bar.
        const SizedBox(height: 14),
        if (com.st != ComState.ready)
          Text(context.t(com.waitKey), key: const Key('uWait'), style: muted)
        else if (uid == com.me && !com.joined)
          const JoinFirstNote(key: Key('uJoin'))
        else if (blocked)
          BlockedNote(uid: uid)
        else if (p == null)
          Text(context.t('c.gone'), key: const Key('uGone'), style: muted)
        else ...[
          _Top(person: p),
          _Info(person: p),
          _Buttons(person: p),
          Bleed(key: const ValueKey('uTabs'), child: _Tabs(person: p)),
        ],
      ],
    );
  }
}

/// .uTop: the picture, 94 px, then the three numbers sharing the rest, in the middle of its height.
class _Top extends StatelessWidget {
  const _Top({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final com = context.com;
    final p = person, uid = p.uid, name = p.name.isNotEmpty ? p.name : '…';
    final posts = com.feed.where((x) => x.uid == uid).length;
    final Widget av;
    if (p.stories.isEmpty) {
      av = SizedBox(key: const Key('uAv'), width: 94, height: 94, child: ComAvatar(uid: uid, name: p.name, size: 94,
          fontSize: 34));
    } else {
      // The ring opens their stories: 3 px of it, then 3 px of the page's colour round the picture.
      av = Pressable(
        key: const Key('uAv'),
        onTap: () => openStory(context, uid),
        radius: const BorderRadius.all(Radius.circular(47)),
        child: Semantics(
          label: name,
          child: SizedBox(
            width: 94,
            height: 94,
            child: StoryRing(
              unseen: com.hasUnseen(p),
              child: ComAvatar(uid: uid, name: p.name, size: 82, fontSize: 34),
            ),
          ),
        ),
      );
    }
    return Row(children: [
      av,
      const SizedBox(width: 20),
      Expanded(
        child: Row(children: [
          Expanded(child: _Number(key: const Key('uPosts'), n: posts, label: context.t('c.posts'))),
          Expanded(
            child: _Number(
              key: const Key('ppl-followers'),
              n: p.followers.length,
              label: context.t('c.followers'),
              onTap: () => showPeople(context, uid, 'followers'),
            ),
          ),
          Expanded(
            child: _Number(
              key: const Key('ppl-following'),
              n: p.follow.length,
              label: context.t('c.following'),
              onTap: () => showPeople(context, uid, 'following'),
            ),
          ),
        ]),
      ),
    ]);
  }
}

/// A number and what it counts (.uNums button): 4 px above and under, each on one line, made smaller to fit.
/// Followers and following open their list; the posts are only counted.
class _Number extends StatelessWidget {
  const _Number({super.key, required this.n, required this.label, this.onTap});

  final int n;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        FitText(
          context.fmtInt(n),
          style: display(context, 19, weight: FontWeight.w700, color: c.ink, tracking: 0, height: 1.2, rtlHeight: null)
              .copyWith(fontFeatures: tabular),
        ),
        FitText(label, style: text(context, 13, color: c.muted)),
      ]),
    );
    return onTap == null ? MergeSemantics(child: body) : Pressable(onTap: onTap, child: body);
  }
}

/// .uInfo, 12 px under the top: the name (a doctor's badge after it), "Verified doctor · their field", the bio,
/// and the smoke-free days when they show them; 4 px apart.
class _Info extends StatelessWidget {
  const _Info({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final s = NafasScope.of(context);
    final p = person, name = p.name.isNotEmpty ? p.name : '…';
    final spec = p.doctor?.spec ?? '';
    final sub = p.doctor != null && spec.isNotEmpty ? '${context.t('com.dr')} · $spec' : '';
    // data.js daysSince: whole days since, never less than 0.
    final days = p.since != 0 ? math.max(0, ((s.store.now() - p.since) / 86400000).floor()) : -1;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: name),
            if (p.doctor != null)
              const WidgetSpan(
                  alignment: PlaceholderAlignment.aboveBaseline, baseline: TextBaseline.alphabetic, child: NameBadge()),
          ]),
          key: const Key('uName'),
          textDirection: autoDir(context, name),
          style: text(context, 16, weight: FontWeight.w700, color: c.ink),
        ),
        if (sub.isNotEmpty)
          Text(sub, key: const Key('uSub'), textDirection: autoDir(context, sub),
              style: text(context, 14, color: c.muted)),
        if (p.bio.isNotEmpty)
          Text(p.bio, key: const Key('uBio'), textDirection: autoDir(context, p.bio),
              style: text(context, 15, color: c.ink, height: 1.45)),
        if (days >= 0)
          // .uDays: a pill as wide as its words, 4 px further down, the leaf before them.
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(
                key: const Key('uDays'),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(999))),
                child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                  Svg(Glyph.leaf, size: 16, color: c.teal),
                  Flexible(
                    child: Text(
                      context.t('c.daysFree', {'n': '${context.fmtInt(days)} ${context.dayWord(days)}'}),
                      style: text(context, 14, weight: FontWeight.w600, color: c.teal),
                    ),
                  ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// .uBtns: two buttons side by side, 40 high, 14 px above and under; 14 px of nothing when nothing can be written.
class _Buttons extends StatelessWidget {
  const _Buttons({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final com = context.com;
    final uid = person.uid;
    Widget button(String key, String label, VoidCallback onTap) => NButton(
          key: Key(key),
          label: context.t(label),
          kind: ButtonKind.ghost,
          onPressed: onTap,
          minHeight: 40,
          radius: 10,
          flat: true,
        );
    final List<Widget> two;
    if (uid == com.me) {
      two = [
        button('uEdit', 'c.editProfile', () => showEditProfile(context)),
        button('uShare', 'c.share', () => _share(com)),
      ];
    } else if (!com.ro) {
      two = [
        FollowButton(uid: uid, size: FollowSize.profile),
        button('uMsg', 'c.message', () => openChat(context, uid)),
      ];
    } else {
      return const SizedBox(height: 14);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(spacing: 8, children: [for (final b in two) Expanded(child: b)]),
    );
  }

  /// Copies my name and the app's (profile.js data-share-me).
  static Future<void> _share(Community com) async {
    final say = com.say;
    try {
      await Clipboard.setData(ClipboardData(text: '${com.people[com.me]?.name ?? ''} · Nafas'));
      say?.call('toast.copied');
    } on Object {
      say?.call('toast.copyFail');
    }
  }
}

/// .uTabs: a line, 2 px, then the posts in a grid of three, to the screen's edges on a phone (margin-inline:
/// -var(--g) under 620 px); or a word when there are none.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final uid = person.uid;
    final w = MediaQuery.sizeOf(context).width, g = gutters(context, max: 620), side = math.max(16.0, w * .05);
    final posts = <FeedItem>[for (final x in com.feed) if (x.uid == uid) x];
    return Padding(
      padding: w < 620 ? EdgeInsets.only(left: g.left - side, right: g.right - side) : g,
      child: Container(
        padding: const EdgeInsets.only(top: 2),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
        child: posts.isNotEmpty
            ? PostGrid(posts: posts)
            : Padding(
                padding: EdgeInsets.symmetric(horizontal: side, vertical: 24),
                child: Text(
                  context.t(uid == com.me ? 'c.noPostsMe' : 'c.noPosts'),
                  key: const Key('uNone'),
                  textAlign: TextAlign.center,
                  style: text(context, 16, color: c.muted),
                ),
              ),
      ),
    );
  }
}

/// [uid]'s followers or the people they follow ([kind]), the newest first, in a window (#pplDlg): only the
/// people the community knows, each opening their profile (and closing the window).
Future<void> showPeople(BuildContext context, String uid, String kind) =>
    showNDialog<void>(context, (_) => _People(uid: uid, kind: kind));

class _People extends StatelessWidget {
  const _People({required this.uid, required this.kind});

  final String uid, kind;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final p = com.people[uid];
    final all = p == null ? const <Follow>[] : (kind == 'followers' ? p.followers : p.follow);
    // Newest first; the same time keeps its order (Array.prototype.sort is stable).
    final sorted = [for (final (i, f) in all.indexed) (i, f)]
      ..sort((a, b) => b.$2.at != a.$2.at ? b.$2.at.compareTo(a.$2.at) : a.$1.compareTo(b.$1));
    final ids = [for (final (_, f) in sorted) if (com.people.containsKey(f.u)) f.u];
    return NDialog(
      title: context.t(kind == 'followers' ? 'c.followers' : 'c.following'),
      titleKey: const Key('pplT'),
      children: [
        if (ids.isEmpty)
          Text(context.t('c.nobody'), key: const Key('pplNone'), style: text(context, 16, color: c.muted))
        else
          // .people: 2 px between the rows.
          Column(key: const Key('pplList'), crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 2, children: [
            for (final u in ids) PersonRow(uid: u, onOpen: () => Navigator.pop(context)),
          ]),
        LinkButton(key: const Key('pplClose'), label: context.t('sos.close'), onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

/// Edits my picture, nickname and bio, and whether my smoke-free days show (#editDlg, profile.js openEdit).
Future<void> showEditProfile(BuildContext context) => showNDialog<void>(context, (_) => const _EditProfile());

class _EditProfile extends StatefulWidget {
  const _EditProfile();

  @override
  State<_EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<_EditProfile> {
  late final Community _com = NafasScope.read(context).community;
  late final _nick = TextEditingController(text: _com.mine?.nick ?? '');
  late final _bio = TextEditingController(text: _com.mine?.bio ?? '');
  final _nickFocus = FocusNode(debugLabel: 'edNick'), _bioFocus = FocusNode(debugLabel: 'edBio');
  late bool _days = (_com.mine?.since ?? 0) != 0;

  /// The photo picked, still to be made a JPEG; or the one I have taken off ([_drop]).
  Uint8List? _pic;
  bool _drop = false, _busy = false;

  @override
  void dispose() {
    _nick.dispose();
    _bio.dispose();
    _nickFocus.dispose();
    _bioFocus.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final b = await pickPicture(400);
    if (b == null || !mounted) return;
    setState(() {
      _pic = b;
      _drop = false;
    });
  }

  /// profile.js saveEdit: a nickname is needed; a new photo is made 400 px at most, then all is written.
  Future<void> _save() async {
    if (_busy) return;
    if (cleanStr(_nick.text, Lim.nick).isEmpty) {
      _nickFocus.requestFocus();
      return;
    }
    _busy = true;
    try {
      Uint8List? av;
      if (_pic case final pic?) {
        try {
          av = await jpegOf(pic, 400);
        } on Object {
          _com.say?.call('c.photoErr');
          return;
        }
      }
      final ok = await _com.saveProfile(nick: _nick.text, bio: _bio.text, avatar: av, dropAvatar: _drop,
          showDays: _days);
      if (ok && mounted) Navigator.pop(context);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    final has = _pic != null || (!_drop && (com.mine?.av ?? '').isNotEmpty);
    final bio = _bio.text;
    final pick = com.hasBlobs ? FileButton(key: const Key('edPick'), label: context.t('c.choosePhoto'), onTap: _pick)
        : null;
    final noPic = has
        ? NButton(
            key: const Key('edNoPic'),
            label: context.t('c.removePhoto'),
            kind: ButtonKind.ghost,
            onPressed: () => setState(() {
              _pic = null;
              _drop = true;
            }),
          )
        : null;
    return NDialog(
      title: context.t('c.editProfile'),
      titleKey: const Key('editT'),
      children: [
        _PictureRow(picture: _Picture(pic: _pic, drop: _drop, nick: _nick.text), pick: pick, noPic: noPic),
        if (!com.hasBlobs)
          Text(context.t('c.photoOff'), key: const Key('edPhotoOff'), style: text(context, 14, color: c.muted)),
        NField(
          label: context.t('com.nick'),
          focus: _nickFocus,
          child: TextField(
            key: const Key('edNick'),
            controller: _nick,
            focusNode: _nickFocus,
            autofillHints: const [AutofillHints.nickname],
            inputFormatters: const [Utf16Limit(Lim.nick)],
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
            decoration: nInput(context),
            style: nInputText(context),
          ),
        ),
        NField(
          label: context.t('c.bio'),
          focus: _bioFocus,
          // A textarea 96 high (.cmTa), the words scrolling inside; dir="auto".
          child: SizedBox(
            height: 96,
            child: TextField(
              key: const Key('edBio'),
              controller: _bio,
              focusNode: _bioFocus,
              expands: true,
              maxLines: null,
              textAlignVertical: TextAlignVertical.top,
              keyboardType: TextInputType.multiline,
              textDirection: bio.isEmpty ? null : autoDir(context, bio),
              inputFormatters: const [Utf16Limit(Lim.bio)],
              onChanged: (_) => setState(() {}),
              decoration: nInput(context),
              style: text(context, 16, color: c.ink),
            ),
          ),
        ),
        _Check(
          key: const Key('edDays'),
          label: context.t('c.showDays'),
          value: _days,
          onChanged: () => setState(() => _days = !_days),
        ),
        NButton(key: const Key('edSave'), label: context.t('pf.save'), onPressed: _save),
        LinkButton(key: const Key('edCancel'), label: context.t('pf.cancel'), onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

/// .edAv: the picture, then the photo's buttons 14 px after it; on a line of their own when they don't fit
/// beside it (a wrapping flex row, its items as wide as their content).
class _PictureRow extends StatelessWidget {
  const _PictureRow({required this.picture, this.pick, this.noPic});

  final Widget picture;
  final Widget? pick, noPic;

  @override
  Widget build(BuildContext context) {
    final buttons = [?pick, ?noPic];
    if (buttons.isEmpty) return Align(alignment: AlignmentDirectional.centerStart, child: picture);
    final words = text(context, 16, weight: FontWeight.w600);
    // Each as wide as its words: the file button 17 px each side, the ghost one 21.
    final wide = [
      if (pick != null) textWidth(context, context.t('c.choosePhoto'), words) + 34,
      if (noPic != null) textWidth(context, context.t('c.removePhoto'), words) + 42,
    ].fold(0.0, (a, b) => a + b) + (buttons.length - 1) * 10;
    final row = Wrap(spacing: 10, runSpacing: 10, children: buttons);
    return LayoutBuilder(
      builder: (context, box) => 76 + 14 + wide <= box.maxWidth
          ? Row(spacing: 14, children: [picture, Flexible(child: row)])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 14, children: [picture, row]),
    );
  }
}

/// My picture as it will be (#edAv, .av.big): the photo picked, else mine unless taken off, else the first
/// letter of the nickname being typed on my colour.
class _Picture extends StatelessWidget {
  const _Picture({required this.pic, required this.drop, required this.nick});

  final Uint8List? pic;
  final bool drop;
  final String nick;

  @override
  Widget build(BuildContext context) {
    final com = context.com;
    final av = drop ? '' : com.mine?.av ?? '';
    final n = jsTrim(nick.isNotEmpty ? nick : com.mine?.nick ?? '');
    final first = n.isEmpty ? '?' : String.fromCharCode(n.runes.first);
    final Widget inside;
    if (pic case final pic?) {
      inside = Image.memory(pic, width: 76, height: 76, fit: BoxFit.cover, gaplessPlayback: true,
          excludeFromSemantics: true, errorBuilder: (_, _, _) => const SizedBox.shrink());
    } else if (av.isNotEmpty) {
      inside = Image(image: BlobImage(av, com.blobUrl(av)), width: 76, height: 76, fit: BoxFit.cover,
          gaplessPlayback: true, excludeFromSemantics: true, errorBuilder: (_, _, _) => const SizedBox.shrink());
    } else {
      inside = Text(
        upper(first, NafasScope.of(context).store.lang),
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontFamily: displayFamily,
          fontFamilyFallback: displayFallback,
          fontSize: 30,
          fontWeight: FontWeight.w700,
          color: const Color(0xFFFFFFFF),
        ),
      );
    }
    return ExcludeSemantics(
      child: Container(
        key: const Key('edAv'),
        width: 76,
        height: 76,
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            shape: BoxShape.circle, color: avatarColors[hashN(com.me ?? '') % avatarColors.length]),
        child: inside,
      ),
    );
  }
}

/// A checkbox and its words (label.tog): the box 22 px, as the browser draws one (margins 3 px, 4 at the
/// start), 10 px before the words; at least 44 high. A tap anywhere on it ticks it or not.
class _Check extends StatelessWidget {
  const _Check({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final VoidCallback onChanged;

  static const _tick = '<svg viewBox="0 0 22 22"><path d="M5.5 11.4l3.6 3.6 7.4-8" fill="none" stroke="currentColor" '
      'stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></svg>';

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Pressable(
        onTap: onChanged,
        toggled: value,
        radius: const BorderRadius.all(Radius.circular(4)),
        child: Row(children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 3, 3, 3),
            child: Container(
              key: const Key('edDaysBox'),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: value ? c.teal : (dark ? const Color(0xFF3B3B3B) : const Color(0xFFFFFFFF)),
                border: Border.all(color: value ? c.teal : (dark ? const Color(0xFF858585) : const Color(0xFF767676))),
                borderRadius: const BorderRadius.all(Radius.circular(2)),
              ),
              child: value ? Svg(_tick, size: 20, color: c.onTeal) : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: text(context, 16, weight: FontWeight.w500, color: c.ink))),
        ]),
      ),
    );
  }
}
