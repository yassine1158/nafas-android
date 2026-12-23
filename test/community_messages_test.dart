// The private messages (js/community/messages.js): the inbox and a chat, measured against the web app's shots
// (webshots/shots25.py: 360x800, Android's bars, tools/mock.js's people and messages sealed with WebCrypto).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/community/crypto.dart';
import 'package:nafas/ui/community/people.dart' show ComAvatar;
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/widgets.dart';

import '../test_screens/today_states.dart';
import 'support/com_app.dart';
import 'support/community_seed.dart';

const _msMin = 60000, _msHr = 3600000;

/// How far off a message far above the box may be: Flutter makes each line a whole pixel high.
const _msUp = 2.5;

void _msNear(Rect r, List<double> web, {double tol = 1}) {
  final [l, t, w, h] = web;
  expect([r.left, r.top, r.width, r.height], [closeTo(l, tol), closeTo(t, tol), closeTo(w, tol), closeTo(h, tol)]);
}

Rect _msRect(WidgetTester t, String k) => t.getRect(comKey(k));

RichText _msRich(WidgetTester t, String k) =>
    t.widget<RichText>(find.descendant(of: comKey(k), matching: find.byType(RichText)).first);

/// The words under [k], without the marks that only space them.
String _msText(WidgetTester t, String k) => t
    .widgetList<RichText>(find.descendant(of: comKey(k), matching: find.byType(RichText)))
    .map((r) => r.text.toPlainText())
    .join('|')
    .replaceAll(RegExp('[\u200E\u200F\u2060\uFFFC]'), '');

FontWeight? _msWeight(WidgetTester t, String k) => _msRich(t, k).text.style?.fontWeight;

/// Sami's and Dr Leila's keys, as [_msOpen] made them.
late Map<String, P256Keys> _msKeys;

/// The app with the shots' messages (or [msgs]); Sami's last two unread.
Future<ComApp> _msOpen(WidgetTester t,
    {String lang = 'en', bool leilaKey = true, List<(String, String, String, int, String?)>? msgs}) async {
  final a = await openCommunity(t, lang: lang, stored: {'nafas.dmRead': chatReadAt(now)});
  _msKeys = seedChats(a.db, now, msgs: msgs ?? chatMessages, leilaKey: leilaKey);
  await comFlush(t);
  return a;
}

/// Sami writes [words] to me as message [id] at [at].
Future<void> _msFromSami(WidgetTester t, ComApp a, String id, int at, String words) async {
  final mine = (a.db.raw('dm/me1')!['pub']! as Map).cast<String, Object?>();
  final doc = a.db.raw('dm/u2')!;
  final k = p256Shared(_msKeys['u2']!.priv, mine)!;
  a.db.put('dm/u2', {...doc, 'out': [...doc['out']! as List, sealedMsg(k, id, 'u2', 'me1', at, words)]});
  await comFlush(t);
}

/// Opens [uid]'s chat, as a profile's Message button does.
Future<void> _msChat(WidgetTester t, String uid) async {
  openChat(t.element(find.byType(Shell)), uid);
  await comFlush(t);
}

Iterable<(double, String)> _msKeyed(WidgetTester t, String under, String prefix) sync* {
  for (final e in find.descendant(of: comKey(under), matching: find.byWidgetPredicate((w) {
    final k = w.key;
    return k is ValueKey<String> && k.value.startsWith(prefix);
  })).evaluate()) {
    yield (t.getTopLeft(find.byWidget(e.widget)).dy, (e.widget.key! as ValueKey<String>).value);
  }
}

/// The inbox's rows, top to bottom.
List<String> _msRows(WidgetTester t) {
  final rows = _msKeyed(t, 'inList', 'in-').toList()..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, k) in rows) k.substring('in-'.length)];
}

/// What the chat shows, top to bottom: time lines as `T|words`, messages as `<from>:<id>|words`.
List<String> _msBubbles(WidgetTester t) {
  final all = [..._msKeyed(t, 'chMsgs', 'msg-'), ..._msKeyed(t, 'chMsgs', 'msgT-')]
    ..sort((a, b) => a.$1.compareTo(b.$1));
  return [
    for (final (_, k) in all)
      k.startsWith('msgT-') ? 'T|${_msText(t, k)}' : '${k.substring('msg-'.length)}|${_msText(t, k)}',
  ];
}

String _msField(WidgetTester t) => t.widget<TextField>(comKey('chIn')).controller!.text;

/// The box can't be typed in or sent.
bool _msClosed(WidgetTester t) =>
    t.widget<TextField>(comKey('chIn')).enabled == false && t.widget<Pressable>(comKey('chSend')).onTap == null;

Future<void> _msBack(WidgetTester t) async {
  comNav(t).back();
  await comFlush(t);
}

Map<String, Object?> _msNour() => {
      'nick': 'Nour',
      'last': now - _msHr,
      'bio': '',
      'posts': <Object?>[],
      'replies': <Object?>[],
      'hearts': <Object?>[],
      'stories': <Object?>[],
      'follow': <Object?>[],
    };

void main() {
  setUpAll(loadCommunityTests);

  testWidgets('the inbox: the lock note, one row per person, newest first, "You:" before mine, '
      '🔒 for what is not open yet, unread in bold with a dot', (t) async {
    final a = await _msOpen(t);
    await comGo(t, 'inbox');
    // web inbox-en: the note's lock, then its words from 44 px
    expect(_msText(t, 'inLock'), comEn('c.private'));
    _msNear(_msRect(t, 'inLock'), [18, 97, 324, 43.4]);
    _msNear(_msRect(t, 'inLockWords'), [44, 97, 298, 43.4]);
    expect(_msRows(t), ['u2', 'u3']);

    // Sami's, the newest: two unread, so bold, with a dot at the end
    _msNear(_msRect(t, 'in-u2'), [18, 140.4, 324, 68]);
    _msNear(_msRect(t, 'inAv-u2'), [18, 148.4, 52, 52]);
    _msNear(_msRect(t, 'inName-u2'), [82, 151.1, 238, 24.8]);
    _msNear(_msRect(t, 'inLine-u2'), [82, 175.9, 238, 21.7]);
    _msNear(_msRect(t, 'inDot-u2'), [332, 169.4, 10, 10]);
    expect([_msText(t, 'inName-u2'), _msText(t, 'inLine-u2')], ['Sami', 'A walk tomorrow after work? · 45 min ago']);
    expect([_msWeight(t, 'inName-u2'), _msWeight(t, 'inLine-u2')], [FontWeight.w700, FontWeight.w700]);

    // Dr Leila's: mine was the last, all read
    _msNear(_msRect(t, 'in-u3'), [18, 208.4, 324, 68]);
    _msNear(_msRect(t, 'inName-u3'), [82, 219.1, 260, 24.8]);
    _msNear(_msRect(t, 'inLine-u3'), [82, 243.9, 260, 21.7]);
    expect(_msText(t, 'inLine-u3'), '${comEn('c.youSaid')} Thank you, doctor! · 20 hr ago');
    expect([_msWeight(t, 'inName-u3'), _msWeight(t, 'inLine-u3')], [FontWeight.w600, FontWeight.w400]);
    expect(comKey('inDot-u3'), findsNothing);
    expect(_msText(t, 'dmCnt'), '2');

    // Nour writes from a phone that has not published its key: her message is not open, so 🔒
    a.db
      ..put('feed/u4', _msNour())
      ..put('dm/u4', {
        'out': [sealedMsg(randomBytes(32), 'n1', 'u4', 'me1', now - 10 * _msMin, 'Salam!')],
      });
    await comFlush(t);
    expect(_msRows(t), ['u4', 'u2', 'u3']);
    expect(_msText(t, 'inLine-u4'), '🔒 · 10 min ago');
    expect(_msText(t, 'dmCnt'), '3');

    // a row opens its chat
    await t.tap(comKey('in-u2'));
    await comFlush(t);
    expect([comNav(t).current, a.c!.viewChat], ['chat', 'u2']);
  });

  testWidgets('the inbox in Arabic, empty, and while the community loads', (t) async {
    final a = await _msOpen(t, lang: 'ar');
    await comGo(t, 'inbox');
    // web inbox-ar: the picture at the right, the dot at the left; each line reads its own way
    _msNear(_msRect(t, 'inAv-u2'), [290, 148.4, 52, 52]);
    _msNear(_msRect(t, 'inName-u2'), [40, 151.1, 238, 24.8]);
    _msNear(_msRect(t, 'inDot-u2'), [18, 169.4, 10, 10]);
    _msNear(_msRect(t, 'inName-u3'), [18, 219.1, 260, 24.8]);
    expect([_msRich(t, 'inLine-u2').textDirection, _msRich(t, 'inLine-u3').textDirection],
        [TextDirection.ltr, TextDirection.rtl]);

    for (final k in ['dm/me1', 'dm/u2', 'dm/u3']) {
      a.db.put(k, {...a.db.raw(k)!, 'out': <Object?>[]});
    }
    await comFlush(t);
    expect(comKey('inList'), findsNothing);
    expect(_msText(t, 'inEmpty'), comWords.t('ar', 'c.noChats'));
    _msNear(_msRect(t, 'inEmpty'), [18, 140.4, 324, 24.8]);

    // signed out: what the community waits for, and no list
    await t.pumpWidget(const SizedBox());
    await openCommunity(t, uid: null, lang: 'ar');
    await comGo(t, 'inbox');
    expectAll([(comKey('inEmpty'), findsNothing), (comKey('inList'), findsNothing)]);
    expect(_msText(t, 'inWait'), comWords.t('ar', 'acc.first'));
  });

  testWidgets("a chat: bubbles mine at the end, a time line after an hour's gap, "
      'c.cantRead for one that does not open', (t) async {
    await _msOpen(t);
    await _msChat(t, 'u2');
    expect(_msText(t, 'subT'), 'Sami');
    // Their picture, then the ⋯ (block them) at the end of the bar: 4 px apart, the web's 18 px margin after.
    _msNear(t.getRect(find.descendant(of: comKey('subX'), matching: find.byType(ComAvatar))), [260, 33, 34, 34]);
    _msNear(_msRect(t, 'pMore'), [298, 28, 44, 44]);
    expect(_msBubbles(t), [
      'T|18 Dec 2026, 13:30',
      'u2:s1|Hey Yassine! How are the first days going?',
      "me1:y1|Hard, but I'm holding on. Coffee is the worst.",
      'u2:s2|نفس الشي ليا في الأول. جرب التاي جمعة.',
      'T|19 Dec 2026, 13:30',
      'me1:y2|Day 3 now, and not one cigarette!',
      'T|19 Dec 2026, 14:40',
      'u2:s3|Bravo! Keep going.',
      'u2:s4|A walk tomorrow after work?',
    ]);
    // web chat-top-en: the box right above the bottom bar, the messages right above the box (each line a whole
    // pixel, 22 for 22.4, so the higher a message the lower it sits than the web's: 2.5 px at most here)
    _msNear(_msRect(t, 'msgT-u2:s1'), [124.8, 173.7, 110.4, 20.1], tol: _msUp);
    _msNear(_msRect(t, 'msg-u2:s1'), [18, 201.8, 252.7, 62.8], tol: _msUp);
    _msNear(_msRect(t, 'msg-me1:y1'), [89.3, 268.6, 252.7, 62.8], tol: _msUp);
    _msNear(_msRect(t, 'msg-u2:s2'), [18, 335.4, 252.7, 62.8], tol: _msUp);
    _msNear(_msRect(t, 'msgT-me1:y2'), [125.1, 412.2, 109.7, 20.1], tol: _msUp);
    _msNear(_msRect(t, 'msg-me1:y2'), [89.3, 440.3, 252.7, 62.8], tol: _msUp);
    _msNear(_msRect(t, 'msgT-u2:s3'), [124.1, 517.1, 111.8, 20.1]);
    _msNear(_msRect(t, 'msg-u2:s3'), [18, 545.2, 161.9, 40.4]);
    _msNear(_msRect(t, 'msg-u2:s4'), [18, 589.6, 234.1, 40.4]);
    _msNear(_msRect(t, 'chIn'), [18, 650, 268, 48]);
    _msNear(_msRect(t, 'chSend'), [294, 650, 48, 48]);
    expect(comKey('chNote'), findsNothing);
    expect([_msRich(t, 'msg-u2:s1').textDirection, _msRich(t, 'msg-u2:s2').textDirection],
        [TextDirection.ltr, TextDirection.rtl]);

    // Dr Leila's, from the inbox: one of hers does not open
    await comGo(t, 'inbox');
    await t.tap(comKey('in-u3'));
    await comFlush(t);
    expect(_msBubbles(t), [
      'T|18 Dec 2026, 09:30',
      'u3:l1|Welcome to Nafas. Write to me if you have a question.',
      'u3:lb|${comEn('c.cantRead')}',
      'T|18 Dec 2026, 19:30',
      'me1:y3|Thank you, doctor!',
    ]);
    _msNear(_msRect(t, 'msgT-u3:l1'), [123.2, 387.8, 113.6, 20.1], tol: _msUp);
    _msNear(_msRect(t, 'msg-u3:l1'), [18, 415.9, 252.7, 62.8], tol: _msUp);
    _msNear(_msRect(t, 'msg-u3:lb'), [18, 482.7, 252.7, 64.8], tol: _msUp);
    _msNear(_msRect(t, 'msg-me1:y3'), [180.7, 589.6, 161.3, 40.4]);
    expect(_msRich(t, 'msg-u3:lb').text.style?.fontStyle, FontStyle.italic);
  });

  testWidgets('a chat in Arabic: theirs at the right, mine at the left, the box mirrored', (t) async {
    await _msOpen(t, lang: 'ar');
    await _msChat(t, 'u2');
    // web chat-ar
    expect(_msText(t, 'msgT-u2:s1'), '18\u200f/12\u200f/2026، 1:30 م'.replaceAll('\u200f', ''));
    _msNear(_msRect(t, 'msg-u2:s1'), [89.3, 201.8, 252.7, 62.8], tol: _msUp);
    _msNear(_msRect(t, 'msg-me1:y1'), [18, 268.6, 252.7, 62.8], tol: _msUp);
    _msNear(_msRect(t, 'msg-u2:s3'), [180.1, 545.2, 161.9, 40.4]);
    _msNear(_msRect(t, 'chIn'), [74, 650, 268, 48]);
    _msNear(_msRect(t, 'chSend'), [18, 650, 48, 48]);
  });

  testWidgets('the note and a closed field when read-only, not joined, or the person has no key (c.noKey)',
      (t) async {
    final a = await _msOpen(t, leilaKey: false);
    await _msChat(t, 'u3');
    // web chat-nokey-en: hers can't be opened yet
    expect(_msText(t, 'chNote'), comEn('c.noKey', {'name': 'Dr Leila'}));
    _msNear(_msRect(t, 'chNote'), [18, 596.6, 324, 43.4]);
    expect(_msText(t, 'msg-u3:l1'), comEn('com.loading'));
    _msNear(_msRect(t, 'msg-u3:l1'), [18, 413.3, 97, 42.4], tol: 1.5);
    _msNear(_msRect(t, 'msg-me1:y3'), [245, 544.2, 97, 42.4], tol: 1.5);
    expect(_msClosed(t), isTrue);

    await comGo(t, 'inbox');
    await t.tap(comKey('in-u2'));
    await comFlush(t);
    expect(comKey('chNote'), findsNothing);
    expect(_msClosed(t), isFalse);

    a.db.put('feed/me1', {...mockYassine(now), 'nick': ''});
    await comFlush(t);
    expect(_msText(t, 'chNote'), comEn('c.joinFirst'));
    expect(_msClosed(t), isTrue);

    a.db
      ..put('feed/me1', mockYassine(now))
      ..refuseOnce('feed/');
    await comFlush(t);
    expect(_msClosed(t), isFalse);
    await a.c!.toggleHeart('u2:p2');
    await comFlush(t);
    expect(_msText(t, 'chNote'), comEn('com.readOnly'));
    expect(_msClosed(t), isTrue);
  });

  testWidgets('say hello: no messages yet', (t) async {
    await _msOpen(t, msgs: const []);
    await _msChat(t, 'u2');
    expect(_msText(t, 'chHi'), comEn('c.sayHi', {'name': 'Sami'}));
    _msNear(_msRect(t, 'chHi'), [18, 345.6, 324, 24.8]);
  });

  testWidgets('sending clears the field, a failed send keeps the text', (t) async {
    final a = await _msOpen(t);
    await _msChat(t, 'u2');
    comNow = now + _msMin;
    await t.enterText(comKey('chIn'), '  See you at 6!  ');
    await t.tap(comKey('chSend'));
    await comFlush(t);
    expect(_msField(t), '');
    final sent = (a.db.raw('dm/me1')!['out']! as List).last as Map;
    expect([sent['to'], sent['at']], ['u2', now + _msMin]);
    expect(jsonEncode(a.db.raw('dm/me1')), isNot(contains('See you')));
    expect(_msBubbles(t).last, 'me1:${sent['id']}|See you at 6!');

    // the keyboard's send key sends too
    await t.enterText(comKey('chIn'), 'On the corniche?');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await comFlush(t);
    expect(_msField(t), '');
    expect(_msBubbles(t).last, endsWith('|On the corniche?'));
    expect((a.db.raw('dm/me1')!['out']! as List).length, 5);

    // only spaces: nothing goes
    await t.enterText(comKey('chIn'), '   ');
    await t.tap(comKey('chSend'));
    await comFlush(t);
    expect([_msField(t), (a.db.raw('dm/me1')!['out']! as List).length], ['   ', 5]);

    // refused: the words stay, and the community is read-only
    a.db.refuseOnce('dm/me1');
    await t.enterText(comKey('chIn'), 'Will it go?');
    await t.tap(comKey('chSend'));
    await comFlush(t);
    expect([_msField(t), a.c!.ro, (a.db.raw('dm/me1')!['out']! as List).length], ['Will it go?', true, 5]);
  });

  testWidgets('a send before my messages key is there says com.loading and keeps the text', (t) async {
    final db = seedMock(now)
      ..put('dm/u2', {'pub': pubOf(p256Generate()), 'out': <Object?>[]})
      ..cacheGets('data/users/');
    final a = await openCommunity(t, db: db);
    await _msChat(t, 'u2');
    expect(_msClosed(t), isFalse);
    await t.enterText(comKey('chIn'), 'Hello?');
    await t.tap(comKey('chSend'));
    await comFlush(t);
    expect([_msField(t), a.db.raw('dm/me1')], ['Hello?', null]);
    expect(find.text(comEn('com.loading')), findsWidgets);
  });

  testWidgets('opening a chat marks it read (nafas.dmRead) and the count goes down', (t) async {
    final a = await _msOpen(t);
    await comGo(t, 'inbox');
    expect(_msText(t, 'dmCnt'), '2');
    comNow = now + 5 * _msMin;
    await t.tap(comKey('in-u2'));
    await comFlush(t);
    expect(jsonDecode(a.store.getItem('nafas.dmRead')!), {'u2': now + 5 * _msMin, 'u3': now - 19 * _msHr});
    expect(comKey('dmCnt'), findsNothing);

    // one that comes while the chat is open is read at once
    comNow = now + 6 * _msMin;
    await _msFromSami(t, a, 's5', now + 6 * _msMin, 'See you!');
    expect(_msBubbles(t).last, 'u2:s5|See you!');
    expect((jsonDecode(a.store.getItem('nafas.dmRead')!) as Map)['u2'], now + 6 * _msMin);
    expect(comKey('dmCnt'), findsNothing);

    await _msBack(t);
    expect(comKey('inDot-u2'), findsNothing);
    expect(_msWeight(t, 'inName-u2'), FontWeight.w600);
    // and one that comes once it is closed is not
    await _msFromSami(t, a, 's6', now + 7 * _msMin, 'Are you there?');
    expect(_msText(t, 'dmCnt'), '1');
    expect(comKey('inDot-u2'), findsOneWidget);
  });

  testWidgets('a message dated past any calendar: its time line reads Invalid Date, and the chat still shows',
      (t) async {
    final a = await _msOpen(t);
    await _msFromSami(t, a, 'far', 9000000000000000000, 'From the far future');
    await _msChat(t, 'u2');
    final all = _msBubbles(t);
    expect(all.sublist(all.length - 2), ['T|Invalid Date', 'u2:far|From the far future']);
    expect(all.first, 'T|18 Dec 2026, 13:30');
  });

  testWidgets('with the keyboard open, the box sits on it and the newest message right above it', (t) async {
    await _msOpen(t);
    await _msChat(t, 'u2');
    // as a phone reports it: 300 px of keyboard, which covers the gesture bar (padding is viewPadding less it)
    t.view.viewInsets = const FakeViewPadding(bottom: 600);
    t.view.padding = const FakeViewPadding(top: 56);
    await comFlush(t);
    // html.kb: no bottom bar, and .chatF at the bottom (bottom: 0)
    expect(find.byKey(const Key('tab-community')), findsNothing);
    expect(_msRect(t, 'chIn').bottom, 800 - 300 - 10);
    expect(_msRect(t, 'msg-u2:s4').bottom, closeTo(800 - 300 - 68 - 10, 1));
  });

  testWidgets('the newest message shows at the bottom', (t) async {
    final msgs = [for (var i = 0; i < 30; i++) ('m$i', 'u2', 'me1', -(30 - i) * 2 * _msMin, 'Message number $i')];
    final a = await _msOpen(t, msgs: msgs);
    await _msChat(t, 'u2');
    // the last one right above the box (10 px), the first one far above the screen
    expect(_msRect(t, 'msg-u2:m29').bottom, closeTo(630, 1));
    expect(find.byKey(const ValueKey('msg-u2:m0')).hitTestable(), findsNothing);

    // scrolled up to read, then a new one comes: back to the bottom
    await t.drag(comKey('chMsgs'), const Offset(0, 400));
    await t.pump();
    expect(comKey('msg-u2:m29').hitTestable(), findsNothing);
    await _msFromSami(t, a, 'm30', now - _msMin, 'Still there?');
    expect(_msRect(t, 'msg-u2:m30').bottom, closeTo(630, 1));

    // and what I send
    await t.drag(comKey('chMsgs'), const Offset(0, 400));
    await t.pump();
    await t.enterText(comKey('chIn'), 'Yes!');
    await t.tap(comKey('chSend'));
    await comFlush(t);
    final id = ((a.db.raw('dm/me1')!['out']! as List).last as Map)['id'];
    expect(_msRect(t, 'msg-me1:$id').bottom, closeTo(630, 1));
  });
}
