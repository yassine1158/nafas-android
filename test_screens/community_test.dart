// Screenshots of the community in the web screenshots' states, to compare with them side by side: its frame
// (shots20.py: the account card, the rules and nickname box, a feed with no posts), its posts (shots21.py:
// tools/mock.js's feed down the page, the doctors' filter, a menu, a reply box, a post's page), its stories
// (shots22.py: the row, mine and Dr Leila's too, a story on screen held at its start) and a new post or story
// (shots23.py: empty, with no Storage, with words).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/community/community.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/community/account.dart' show showDeleteAccount;
import 'package:nafas/ui/community/block.dart';
import 'package:nafas/ui/community/profile.dart';
import 'package:nafas/ui/community/stories.dart';
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';

import '../test/support/com_app.dart';
import '../test/support/community_seed.dart';
import '../test/support/fake_firebase.dart';
import 'fonts.dart';
import 'snap.dart';
import 'temp_dir.dart';
import 'today_states.dart';

void main() {
  late I18n i18n;
  late Formats formats;
  setUpAll(() async {
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });

  // Never signed in on this phone; signed in, no nickname yet; joined, and no one has posted.
  final states = <String, (String?, MemoryDb Function())>{
    'signin': (null, MemoryDb.new),
    'join': ('me1', () => seedMock(now)..put('feed/me1', null)),
    'empty': (
      'me1',
      () => MemoryDb()
        ..put('feed/me1', {...mockYassine(now), 'posts': <Object?>[], 'hearts': <Object?>[], 'follow': <Object?>[]})
        ..put('mod/state', mockMod()),
    ),
  };

  for (final (lang, locale, dark) in [
    ('en', const Locale('en', 'GB'), false),
    ('ar', const Locale('ar', 'TN'), false),
    ('de', const Locale('de', 'DE'), false),
    ('fr', const Locale('fr', 'FR'), false),
    ('en', const Locale('en', 'GB'), true),
  ]) {
    for (final MapEntry(key: name, value: (uid, db)) in states.entries) {
      final tag = 'community-$name-$lang${dark ? '-dark' : ''}';
      testWidgets(tag, (t) async {
        if (dark) t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        t.platformDispatcher.localesTestValue = [locale];
        t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
        t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
        t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
        t.view.devicePixelRatio = 2;
        t.view.physicalSize = const Size(720, 1600);
        addTearDown(() {
          t.platformDispatcher.clearPlatformBrightnessTestValue();
          t.platformDispatcher.clearLocalesTestValue();
          t.platformDispatcher.clearAccessibilityFeaturesTestValue();
          t.view.reset();
        });
        final dir = Directory.systemTemp.createTempSync('nafas_shot');
        addTearDown(() => deleteTestDir(dir));
        final (store, photos) = (await t.runAsync(() async {
          final s = await LocalStore.open(dir);
          await s.setItem('nafas.v1', state('started', lang: lang));
          return (s, await PhotoStore.open(dir, s));
        }))!;
        final b = fakeBackend(store, db: db(), uid: uid, clock: () => now);
        final com = Community(connect: () async => b, store: store, clock: () => now);
        addTearDown(com.dispose);
        await t.pumpWidget(
            NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now, community: com));
        for (var i = 0; i < 6; i++) {
          await t.pump();
        }
        NafasScope.read(t.element(find.byType(Shell))).nav.go('community');
        for (var i = 0; i < 6; i++) {
          await t.pump();
        }
        await snap(t, tag);
      });
    }
  }

  group('posts', () {
    setUpAll(loadCommunityTests);

    /// The feed of tools/mock.js in [lang] (or another [page]), scrolled to [y] (shots21.py), after [then].
    Future<void> shot(WidgetTester t, String name, String lang,
        {bool dark = false,
        List<double> ys = const [0],
        MemoryDb? db,
        String page = 'community',
        String bucket = 'nafas-test.firebasestorage.app',
        Map<String, String> stored = const {},
        void Function(MemoryDb db)? seed,
        FutureOr<void> Function(BuildContext shell)? then}) async {
      if (dark) t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      t.platformDispatcher.localesTestValue = [_locales[lang]!];
      addTearDown(() {
        t.platformDispatcher.clearPlatformBrightnessTestValue();
        t.platformDispatcher.clearLocalesTestValue();
      });
      final app = await openCommunity(t, lang: lang, db: db, bucket: bucket, stored: stored);
      if (seed != null) {
        seed(app.db);
        await comFlush(t);
      }
      await comGo(t, page);
      await then?.call(t.element(find.byType(Shell)));
      await comFlush(t);
      for (final y in ys) {
        // From the top at the web's size: snap leaves the phone at another size, and a list keeps the places it
        // laid its posts out at for the posts it still holds.
        t.view.physicalSize = const Size(720, 1600);
        await t.pump();
        // The page's own list: the first, round any box that scrolls inside it (a chat has none: its
        // messages are kept to the bottom).
        final lists = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
        if (lists.evaluate().isNotEmpty) {
          t.state<ScrollableState>(lists.first).position.jumpTo(0);
          await t.pump();
          t.state<ScrollableState>(lists.first).position.jumpTo(y);
          await t.pump();
        }
        await snap(t, '$name-${y.toInt()}-$lang${dark ? '-dark' : ''}');
      }
    }

    const down = <double>[0, 560, 1120, 1680, 2240];
    for (final lang in ['aeb', 'ar', 'en', 'fr', 'de', 'tr']) {
      testWidgets('feed $lang', (t) => shot(t, 'feed', lang, ys: down));
    }
    testWidgets('feed en dark', (t) => shot(t, 'feed', 'en', dark: true, ys: down));
    testWidgets('feed, doctors', (t) => shot(t, 'feed-dr', 'en', then: (_) => _com(t).filter = 'dr'));
    for (final lang in ['en', 'ar']) {
      testWidgets('feed, a menu $lang', (t) => shot(t, 'feed-menu', lang, then: (_) => _com(t).menu = 'u2:p1'));
      testWidgets('a post page $lang',
          (t) => shot(t, 'post-page', lang, ys: const [0.0, 560], then: (shell) => openPost(shell, 'u2:p2')));
    }
    testWidgets('feed, a reply box',
        (t) => shot(t, 'feed-reply', 'en', ys: const [560.0], then: (_) => _com(t).reply = 'u2:p1'));

    // My story, and Dr Leila's (shots22.py MOCK_MINE).
    MemoryDb mine() => seedMock(now)
      ..put('feed/me1', {
        ...mockYassine(now),
        'stories': [
          {'id': 'y1', 'at': now - 2 * hour, 'text': 'One week!', 'bg': 4},
        ],
      })
      ..put('feed/u3', {
        ...mockLeila(now),
        'stories': [
          {'id': 'l1', 'at': now - 5 * hour, 'text': 'Drink water', 'bg': 0},
        ],
      });
    for (final lang in ['en', 'ar']) {
      testWidgets('the stories row $lang', (t) => shot(t, 'story-row', lang));
    }
    testWidgets('the stories row en dark', (t) => shot(t, 'story-row', 'en', dark: true));
    testWidgets('the stories row, mine and a doctor\'s', (t) => shot(t, 'story-row-mine', 'en', db: mine()));

    /// [uid]'s story on screen, held at its start (the web shot pauses it at once).
    Future<void> story(WidgetTester t, String name, String lang, String uid, {MemoryDb? db}) async {
      t.platformDispatcher.localesTestValue = [_locales[lang]!];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      await openCommunity(t, lang: lang, db: db);
      await comGo(t, 'community');
      unawaited(openStory(t.element(find.byType(Shell)), uid));
      await comFlush(t);
      final hold = await t.startGesture(t.getCenter(find.byKey(const Key('stTap'))));
      await snap(t, '$name-0-$lang');
      await hold.up();
    }

    for (final lang in ['en', 'ar']) {
      testWidgets('a story $lang', (t) => story(t, 'story-text', lang, 'u2'));
    }
    testWidgets('my story', (t) => story(t, 'story-mine', 'en', 'me1', db: mine()));

    // A new post or story (shots23.py): empty, with no Storage, and with words (and a post's mood).
    for (final lang in ['en', 'ar', 'de']) {
      testWidgets('a new post $lang', (t) => shot(t, 'create-post', lang, page: 'create', ys: const [0.0, 240]));
      testWidgets('a new story $lang',
          (t) => shot(t, 'create-story', lang,
              page: 'create', ys: const [0.0, 360], then: (_) => t.tap(find.byKey(const Key('crKind-story')))));
    }
    testWidgets('a new post en dark',
        (t) => shot(t, 'create-post', 'en', dark: true, page: 'create', ys: const [0.0, 240]));
    testWidgets('a new post, no Storage',
        (t) => shot(t, 'create-off', 'en', page: 'create', bucket: '', ys: const [240.0]));
    for (final lang in ['en', 'ar']) {
      testWidgets('a new post with words $lang', (t) => shot(t, 'create-text', lang, page: 'create', then: (_) async {
            _com(t).newPost.mood = 'proud';
            await typeInCreate(t, 'First week done!');
          }));
    }
    testWidgets('a new story with words', (t) => shot(t, 'create-story-text', 'en', page: 'create', then: (_) async {
          _com(t).newPost
            ..kind = 'story'
            ..bg = 3;
          await typeInCreate(t, 'Day 3 and still going');
        }));

    // Profiles, explore and activity (shots24.py).
    const runs = [('aeb', false), ('en', false), ('fr', false), ('de', false), ('ar', false), ('en', true)];
    for (final (lang, dark) in runs) {
      final tag = '$lang${dark ? ' dark' : ''}';
      testWidgets('my profile $tag', (t) => shot(t, 'user-me', lang, dark: dark, page: 'user'));
      testWidgets("Sami's profile $tag",
          (t) => shot(t, 'user-other', lang, dark: dark, then: (shell) => openUser(shell, 'u2')));
      testWidgets('explore $tag', (t) => shot(t, 'explore', lang, dark: dark, page: 'explore', ys: const [0.0, 300]));
      testWidgets('activity $tag', (t) => shot(t, 'activity', lang, dark: dark, page: 'activity',
          stored: {'nafas.actSeen': '${now - 3 * 3600000}'}));
    }
    for (final lang in ['en', 'ar']) {
      testWidgets("a doctor's profile $lang", (t) => shot(t, 'user-dr', lang, then: (shell) => openUser(shell, 'u3')));
      testWidgets('editing my profile $lang',
          (t) => shot(t, 'user-edit', lang, page: 'user', then: (shell) => unawaited(showEditProfile(shell))));
      testWidgets('followers $lang', (t) => shot(t, 'user-ppl', lang, then: (shell) {
            openUser(shell, 'u2');
            unawaited(showPeople(shell, 'u2', 'followers'));
          }));
      testWidgets('explore, a search $lang', (t) => shot(t, 'explore-q', lang, page: 'explore', then: (_) async {
            await t.enterText(find.byKey(const Key('exQ')), 'PULMO');
            FocusManager.instance.primaryFocus?.unfocus();
          }));
    }
    testWidgets('explore, no one found', (t) => shot(t, 'explore-none', 'en', page: 'explore', then: (_) async {
          await t.enterText(find.byKey(const Key('exQ')), 'zzz');
          FocusManager.instance.primaryFocus?.unfocus();
        }));

    // Private messages (shots25.py): the inbox and Sami's chat; Dr Leila's, with one that does not open, and
    // with no key on her side; a chat with no messages yet, and no messages at all.
    final read = {'nafas.dmRead': chatReadAt(now)};
    void chats(MemoryDb db) => seedChats(db, now);
    void noKey(MemoryDb db) => seedChats(db, now, leilaKey: false);
    void none(MemoryDb db) => seedChats(db, now, msgs: const []);
    Future<void> chat(WidgetTester t, String name, String lang, String uid,
            {bool dark = false, void Function(MemoryDb db)? seed}) =>
        shot(t, name, lang,
            dark: dark, page: 'inbox', stored: read, seed: seed ?? chats, then: (shell) => openChat(shell, uid));
    for (final (lang, dark) in runs) {
      final tag = '$lang${dark ? ' dark' : ''}';
      testWidgets('the inbox $tag',
          (t) => shot(t, 'inbox', lang, dark: dark, page: 'inbox', stored: read, seed: chats));
      testWidgets('a chat $tag', (t) => chat(t, 'chat', lang, 'u2', dark: dark));
    }
    for (final lang in ['en', 'ar']) {
      testWidgets("a doctor's chat $lang", (t) => chat(t, 'chat-dr', lang, 'u3'));
      testWidgets('say hello $lang', (t) => chat(t, 'chat-hi', lang, 'u2', seed: none));
      testWidgets('no messages $lang', (t) => shot(t, 'inbox-none', lang, page: 'inbox', stored: read, seed: none));
    }
    testWidgets('a chat, no key on her side', (t) => chat(t, 'chat-nokey', 'en', 'u3', seed: noKey));

    // Doctors, moderation and the account (shots26.py): the mock's community with a doctor's request and two
    // reports, me its owner; then my own request, waiting.
    MemoryDb moderated() => seedModeration(seedMock(now), now);
    for (final lang in ['en', 'ar']) {
      // Scrolled as far as the web shots were (their pages scroll 48 px further: a hidden input under them).
      final ar = lang == 'ar';
      testWidgets('doctors $lang',
          (t) => shot(t, 'doctors', lang, db: moderated(), page: 'doctors', ys: [0.0, ar ? 76 : 77]));
      testWidgets('moderation $lang',
          (t) => shot(t, 'mod', lang, db: moderated(), page: 'mod', ys: [0.0, ar ? 366 : 371]));
      testWidgets('moderation, a story and people reported $lang',
          (t) => shot(t, 'mod-more', lang, page: 'mod', ys: const [420.0, 840], db: moderated()
            ..put('reports/u4', {
              'keys': ['u2:s1', 'u2:_person', 'u3:_person'],
              'at': now,
            })));
      testWidgets('the account in Settings $lang',
          (t) => shot(t, 'prefs-account', lang, db: moderated(), page: 'prefs', ys: [ar ? 577.0 : 609]));
      testWidgets('deleting the account $lang',
          (t) => shot(t, 'del-ask', lang, db: moderated(), page: 'prefs', then: (shell) {
                unawaited(showDeleteAccount(shell));
              }));
      testWidgets('Me, joined $lang',
          (t) => shot(t, 'me-joined', lang, db: moderated(), page: 'me', ys: const [0.0, 560]));
    }
    // Blocking: the ⋯'s question, the one before blocking, a blocked profile, the list in Settings.
    final blocked = {
      'nafas.blocked': jsonEncode({
        'u2': {'n': 'Sami', 'at': now - 3600000},
        'u3': {'n': 'Dr Leila', 'at': now},
      }),
    };
    for (final lang in ['en', 'ar']) {
      testWidgets("a profile's ⋯ $lang", (t) => shot(t, 'block-acts', lang, then: (shell) {
            openUser(shell, 'u2');
            unawaited(showPersonActions(shell, 'u2'));
          }));
      testWidgets('blocking, asked first $lang', (t) => shot(t, 'block-ask', lang, then: (shell) {
            openUser(shell, 'u2');
            unawaited(confirmBlock(shell, 'u2'));
          }));
      testWidgets("a blocked person's profile $lang",
          (t) => shot(t, 'user-blocked', lang, stored: blocked, then: (shell) => openUser(shell, 'u2')));
      testWidgets('blocked people in Settings $lang',
          (t) => shot(t, 'prefs-blocked', lang, stored: blocked, page: 'prefs', ys: const [560.0, 1120]));
    }
    testWidgets("a doctor's request, waiting", (t) => shot(t, 'doctors-pending', 'en', page: 'doctors',
        db: moderated()
          ..put('apply/me1', {
            'name': 'Yassine Chaabane',
            'spec': 'General practice',
            'country': 'Tunisia',
            'reg': 'CNOM 1234',
            'at': now - 3600000,
          })));
  });
}

/// Types [words] in the create page's box, then leaves it, as the web shots set its value.
Future<void> typeInCreate(WidgetTester t, String words) async {
  await t.enterText(find.byKey(const Key('crText')), words);
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pump();
}

const _locales = {
  'aeb': Locale('ar', 'TN'),
  'ar': Locale('ar', 'TN'),
  'en': Locale('en', 'GB'),
  'fr': Locale('fr', 'FR'),
  'de': Locale('de', 'DE'),
  'tr': Locale('tr', 'TR'),
};

Community _com(WidgetTester t) => NafasScope.read(t.element(find.byType(Shell))).community;
