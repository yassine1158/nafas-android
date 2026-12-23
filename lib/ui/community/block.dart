/// Blocking someone (Community.block): the question first, the ⋯ of a profile, a chat and a story, the note on
/// a blocked person's profile and the list in Settings.
library;

import 'package:flutter/widgets.dart';

import '../../community/community.dart' show ComState;
import '../icons.dart';
import '../pickers.dart';
import '../scope.dart';
import '../theme.dart';
import '../widgets.dart';
import 'people.dart' show ComAvatar, autoDir;

const _bad = Color(0xFFED4956);

/// Asks whether to block [uid], and blocks them on yes. True when they are blocked now.
Future<bool> confirmBlock(BuildContext context, String uid) async {
  final com = NafasScope.read(context).community;
  final name = com.nameOf(uid);
  final yes = await showNDialog<bool>(
    context,
    (context) => NDialog(title: context.t('blk.askT', {'name': name}), titleKey: const Key('blkAskT'), children: [
      Text(context.t('blk.ask'), style: text(context, 16, color: NafasColors.of(context).muted)),
      Row(spacing: 10, children: [
        Expanded(
          child: NButton(
            key: const Key('blkNo'),
            label: context.t('pf.cancel'),
            kind: ButtonKind.ghost,
            onPressed: () => Navigator.pop(context, false),
          ),
        ),
        Expanded(
          child: NButton(
            key: const Key('blkYes'),
            label: context.t('blk.yes'),
            kind: ButtonKind.coral,
            onPressed: () => Navigator.pop(context, true),
          ),
        ),
      ]),
    ]),
  );
  if (yes != true) return false;
  await com.block(uid);
  return com.isBlocked(uid);
}

/// What can be done about [uid] (a profile's, a chat's or a story's ⋯): report their story [storyKey] or them,
/// block them or unblock them. True when they were blocked from here.
Future<bool> showPersonActions(BuildContext context, String uid, {String? storyKey}) async {
  final com = NafasScope.read(context).community;
  final name = com.nameOf(uid), blocked = com.isBlocked(uid), canW = !com.ro && com.st == ComState.ready;
  final rows = [
    if (canW && storyKey != null) ('paReportStory', Glyph.flag, context.t('com.reportStory'), 'story', true),
    if (canW) ('paReport', Glyph.flag, context.t('com.reportPerson', {'name': name}), 'person', true),
    if (blocked)
      ('paUnblock', Glyph.block, context.t('blk.unblock'), 'unblock', false)
    else
      ('paBlock', Glyph.block, context.t('blk.block', {'name': name}), 'block', true),
  ];
  final pick = await showNDialog<String>(
    context,
    (context) {
      final c = NafasColors.of(context);
      return NDialog(title: name, titleKey: const Key('paTitle'), children: [
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: c.line),
            borderRadius: const BorderRadius.all(Radius.circular(16)),
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(15)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, (k, icon, words, what, bad)) in rows.indexed)
                Pressable(
                  key: Key(k),
                  onTap: () => Navigator.pop(context, what),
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
        ),
        LinkButton(key: const Key('paClose'), label: context.t('pf.cancel'), onPressed: () => Navigator.pop(context)),
      ]);
    },
  );
  if (!context.mounted) return false;
  switch (pick) {
    case 'story' when storyKey != null:
      await com.report(storyKey);
    case 'person':
      await com.reportPerson(uid);
    case 'block':
      return confirmBlock(context, uid);
    case 'unblock':
      com.unblock(uid);
  }
  return false;
}

/// The ⋯ at the end of a sub-page's bar, for [uid]; [onBlocked] once they are blocked from it.
class PersonMore extends StatelessWidget {
  const PersonMore({super.key, required this.uid, this.onBlocked});

  final String uid;
  final VoidCallback? onBlocked;

  @override
  Widget build(BuildContext context) => Pressable(
        key: const Key('pMore'),
        onTap: () async {
          if (await showPersonActions(context, uid)) onBlocked?.call();
        },
        radius: BorderRadius.circular(22),
        child: Semantics(
          label: context.t('c.more'),
          button: true,
          child: const SizedBox.square(
            dimension: 44,
            child: Center(child: Svg(Glyph.more, size: 22, color: Color(0xFFFFFFFF))),
          ),
        ),
      );
}

/// A blocked person's profile: that they are, and Unblock.
class BlockedNote extends StatelessWidget {
  const BlockedNote({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) {
    final com = context.com;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 14, children: [
      Text(context.t('blk.note'),
          key: const Key('uBlocked'), style: text(context, 16, color: NafasColors.of(context).muted)),
      NButton(
        key: const Key('uUnblock'),
        label: context.t('blk.unblock'),
        kind: ButtonKind.ghost,
        onPressed: () => com.unblock(uid),
      ),
    ]);
  }
}

/// Settings: the people blocked on this phone, the latest first, each with Unblock.
class BlockedPanel extends StatelessWidget {
  const BlockedPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final com = context.com;
    return Panel(key: const Key('blkPanel'), children: [
      PanelHeading(context.t('blk.title'), key: const Key('blkTitle')),
      for (final b in com.blockedList())
        Row(key: ValueKey('blk-${b.uid}'), spacing: 12, children: [
          ComAvatar(uid: b.uid, name: b.name, size: 40, fontSize: 16),
          Expanded(
            child: Text(b.name.isNotEmpty ? b.name : '…',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                textDirection: autoDir(context, b.name),
                style: text(context, 16, weight: FontWeight.w600, color: c.ink)),
          ),
          NButton(
            key: ValueKey('unblock-${b.uid}'),
            label: context.t('blk.unblock'),
            kind: ButtonKind.ghost,
            onPressed: () => com.unblock(b.uid),
          ),
        ]),
    ]);
  }
}
