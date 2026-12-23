// Doctors (js/community/doctors.js): a doctor's request for the verified badge and the verified list; the
// owner's moderation (requests, reported posts, doctors); and the account in Me and in Settings (js/features/me.js,
// account.js). Measured against the web app's shots (webshots/shots26.py: 360x800, Android's bars, tools/mock.js's
// people with a doctor's request and two reports).
import 'dart:ui' show SemanticsValidationResult;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/community/community.dart';
import 'package:nafas/ui/community/people.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/widgets.dart' show NButton;

import '../test_screens/today_states.dart';
import 'support/com_app.dart';
import 'support/community_seed.dart';
import 'support/fake_firebase.dart';

void _drNear(Rect r, List<double> web, {double tol = 1}) {
  final [l, t, w, h] = web;
  expect([r.left, r.top, r.width, r.height], [closeTo(l, tol), closeTo(t, tol), closeTo(w, tol), closeTo(h, tol)]);
}

Rect _drRect(WidgetTester t, String k) => t.getRect(comKey(k));

/// [k]'s box from the top left of [outer]'s, against the same in the web's boxes.
void _drNearIn(WidgetTester t, String k, String outer, List<double> web, List<double> webOuter, {double tol = 1}) {
  final o = _drRect(t, outer);
  _drNear(_drRect(t, k).shift(-o.topLeft), [web[0] - webOuter[0], web[1] - webOuter[1], web[2], web[3]], tol: tol);
}

/// Flutter gives each line a whole number of pixels (22 for 21.7): far down a panel the boxes are up to
/// 2.5 px off the web's.
const _drFar = 2.5;

/// The words under [k], without the marks that only space them.
String _drText(WidgetTester t, String k) => t
    .widgetList<RichText>(find.descendant(of: comKey(k), matching: find.byType(RichText)))
    .map((r) => r.text.toPlainText())
    .join('|')
    .replaceAll(RegExp('[\u200E\u200F\u2060\u2066-\u2069\uFFFC]'), '');

String _drToast(WidgetTester t) =>
    t.widget<Text>(find.descendant(of: comKey('toast'), matching: find.byType(Text)).first).data ?? '';

Future<void> _drTap(WidgetTester t, String k) async {
  await t.ensureVisible(comKey(k));
  await t.pump();
  await t.tap(comKey(k));
  await comFlush(t);
}

/// tools/mock.js's people, a doctor's request and two reports; me the owner unless [owner] is false.
MemoryDb _drDb({bool owner = true}) => seedModeration(seedMock(now), now, owner: owner);

Community _drCom(WidgetTester t) => NafasScope.read(t.element(find.byType(Shell))).community;

const _drFields = ['drName', 'drSpec', 'drCountry', 'drReg'];

/// The request's fields marked as wrong (aria-invalid), for screen readers.
List<String> _drInvalid(WidgetTester t) => [
      for (final k in _drFields)
        if (t.getSemantics(comKey(k)).getSemanticsData().validationResult == SemanticsValidationResult.invalid) k,
    ];

/// The request's field that has the focus.
String? _drFocused(WidgetTester t) => [
      for (final k in _drFields)
        if (t.widget<TextField>(comKey(k)).focusNode?.hasFocus ?? false) k,
    ].firstOrNull;

/// The rows of a moderation list, top to bottom: their keys without [prefix].
List<String> _drRows(WidgetTester t, String under, String prefix) {
  final rows = [
    for (final e in find.descendant(of: comKey(under), matching: find.byWidgetPredicate((w) {
      final k = w.key;
      return k is ValueKey<String> && k.value.startsWith(prefix);
    })).evaluate())
      (t.getTopLeft(find.byWidget(e.widget)).dy, (e.widget.key! as ValueKey<String>).value.substring(prefix.length)),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, k) in rows) k];
}

Map<String, Object?> _drMod(ComApp a) => (a.db.raw('mod/state')!).cast<String, Object?>();

void main() {
  setUpAll(loadCommunityTests);

  testWidgets("a doctor's request: every field needed (the empty one marked), then dr.pending", (t) async {
    final a = await openCommunity(t, db: _drDb());
    await comGo(t, 'doctors');
    // web doctors-en
    expect(_drText(t, 'drAskT'), comEn('dr.ask'));
    expect(_drText(t, 'drSub'), comEn('dr.askSub'));
    _drNear(_drRect(t, 'drPanel'), [18, 92, 324, 459.7], tol: _drFar);
    _drNear(_drRect(t, 'drSub'), [37, 144.9, 286, 49.6]);
    _drNear(_drRect(t, 'drName'), [37, 236.2, 137, 48]);
    _drNear(_drRect(t, 'drSpec'), [186, 236.2, 137, 48]);
    _drNear(_drRect(t, 'drCountry'), [37, 345.6, 137, 48], tol: 1.5);
    _drNear(_drRect(t, 'drReg'), [186, 345.6, 137, 48], tol: 1.5);
    _drNear(_drRect(t, 'drSend'), [37, 405.6, 138.5, 48], tol: _drFar);
    _drNear(_drRect(t, 'drNote'), [37, 467.6, 286, 65.1], tol: _drFar);
    expect(comKey('drState'), findsNothing);

    // nothing filled: nothing goes, the first field marked and focused
    await _drTap(t, 'drSend');
    expect(a.db.raw('apply/me1'), isNull);
    expect(_drInvalid(t), ['drName']);
    expect(_drFocused(t), 'drName');

    await t.enterText(comKey('drName'), '  Yassine Chaabane ');
    await t.enterText(comKey('drSpec'), 'General practice');
    await t.enterText(comKey('drCountry'), ' \u2067 '); // a direction mark only: nothing
    await t.enterText(comKey('drReg'), 'CNOM 1234');
    await _drTap(t, 'drSend');
    expect(a.db.raw('apply/me1'), isNull);
    expect(_drInvalid(t), ['drCountry']);
    expect(_drFocused(t), 'drCountry');

    await t.enterText(comKey('drCountry'), 'Tunisia');
    await _drTap(t, 'drSend');
    expect(a.db.raw('apply/me1'), {
      'name': 'Yassine Chaabane',
      'spec': 'General practice',
      'country': 'Tunisia',
      'reg': 'CNOM 1234',
      'at': now,
    });
    expect(_drToast(t), comEn('dr.pending'));
    expectAll([(comKey('drForm'), findsNothing), (comKey('drSub'), findsNothing)]);
    expect(_drText(t, 'drState'), comEn('dr.pending'));
    // web doctors-pending-en
    _drNear(_drRect(t, 'drPanel'), [18, 92, 324, 203.8], tol: 2);
    _drNear(_drRect(t, 'drState'), [37, 144.9, 286, 52.8]);
    _drNear(_drRect(t, 'drNote'), [37, 211.7, 286, 65.1], tol: 2);
  });

  testWidgets('a refused request: read-only, the panel goes', (t) async {
    final a = await openCommunity(t, db: _drDb());
    await comGo(t, 'doctors');
    a.db.refuseOnce('apply/');
    for (final (k, v) in [('drName', 'Yassine'), ('drSpec', 'GP'), ('drCountry', 'Tunisia'), ('drReg', 'CNOM 1')]) {
      await t.enterText(comKey(k), v);
    }
    await _drTap(t, 'drSend');
    expect(_drToast(t), comEn('com.readOnly'));
    expect(_drCom(t).ro, isTrue);
    expect(comKey('drPanel'), findsNothing);
  });

  testWidgets('a verified doctor sees dr.ok', (t) async {
    final db = _drDb()
      ..put('mod/state', {
        ...mockMod(),
        'doctors': {
          'u3': {'name': 'Dr Leila', 'spec': 'Pulmonology'},
          'me1': {'name': 'Dr Yassine', 'spec': 'General practice'},
        },
      });
    final a = await openCommunity(t, db: db);
    await comGo(t, 'doctors');
    expectAll([(comKey('drForm'), findsNothing), (comKey('drSub'), findsNothing)]);
    expect(_drText(t, 'drState'), comEn('dr.ok'));

    // read-only, a doctor still sees it; someone else does not see the panel at all
    _drCom(t).ro = true;
    a.db.put('feed/me1', {...mockYassine(now), 'last': now - 1000});
    await comFlush(t);
    expect(_drText(t, 'drState'), comEn('dr.ok'));
    a.db.put('mod/state', mockMod());
    await comFlush(t);
    expect(comKey('drPanel'), findsNothing);
  });

  testWidgets('the verified list', (t) async {
    final a = await openCommunity(t, db: _drDb());
    await comGo(t, 'doctors');
    // web doctors-en: Dr Leila with her speciality, a Follow button
    expect(find.descendant(of: comKey('drList'), matching: find.byType(PersonRow)), findsOneWidget);
    expect(_drText(t, 'pRow-u3'), contains('Pulmonology'));
    _drNear(_drRect(t, 'pRow-u3'), [37, 618.6, 286, 56.9], tol: _drFar);
    _drNear(_drRect(t, 'follow-u3'), [251.4, 629.1, 71.6, 36], tol: _drFar);

    // a doctor the community does not know (no doc) is left out; none at all says so
    a.db.put('mod/state', {
      ...mockMod(),
      'doctors': {
        'u3': {'name': 'Dr Leila', 'spec': 'Pulmonology'},
        'u9': {'name': 'Dr Nobody', 'spec': 'Ghosts'},
      },
    });
    await comFlush(t);
    expect(find.descendant(of: comKey('drList'), matching: find.byType(PersonRow)), findsOneWidget);
    a.db.put('mod/state', mockMod()..['doctors'] = <String, Object?>{});
    await comFlush(t);
    expect(_drText(t, 'drList'), comEn('mod.none'));

    // signed out: what the community waits for
    await t.pumpWidget(const SizedBox());
    await openCommunity(t, uid: null);
    await comGo(t, 'doctors');
    expect(comKey('drPanel'), findsNothing);
    expect(_drText(t, 'drList'), comEn('acc.first'));
  });

  testWidgets('moderation: approve (doctor added, request deleted), reject, reported posts by count with hide '
      'and ban (not yourself), revoke', (t) async {
    final a = await openCommunity(t, db: _drDb());
    await comGo(t, 'mod');
    // web mod-en
    expect([_drText(t, 'modT'), _drText(t, 'modReqT'), _drText(t, 'modRepT'), _drText(t, 'modDrT')],
        [comEn('mod.title'), comEn('mod.requests'), comEn('mod.reports'), comEn('com.dr')]);
    _drNear(_drRect(t, 'modReqT'), [37, 144.9, 286, 19.6]);
    _drNear(_drRect(t, 'modVerify'), [37, 178.6, 286, 43.4], tol: 1.5);
    const req = <double>[37, 236, 286, 181.2];
    _drNear(_drRect(t, 'req-u5'), req, tol: _drFar);
    expect(_drText(t, 'reqName-u5'), 'Dr Karim Mansour');
    expect(_drText(t, 'reqSub-u5'), 'Cardiology · Tunisia');
    expect(_drText(t, 'reqReg-u5'), '${comEn('dr.reg')}: CNOM 4521');
    _drNearIn(t, 'approve-u5', 'req-u5', [37, 365.1, 104.4, 40], req, tol: 1.5);
    _drNearIn(t, 'reject-u5', 'req-u5', [151.4, 365.1, 89.3, 40], req, tol: 1.5);

    // reported: my post twice, then Sami's once; mine can be hidden, not blocked
    expect(_drRows(t, 'modRep', 'rep-'), ['me1:m1', 'u2:p2']);
    expect(_drText(t, 'repWho-me1:m1'), 'Yassine 2');
    expect(_drText(t, 'repText-u2:p2'), 'Any tips for the evening cravings?');
    expectAll([(comKey('ban-me1:m1'), findsNothing), (comKey('ban-u2:p2'), findsOneWidget)]);
    const rep1 = <double>[37, 464.8, 286, 165.6], rep2 = <double>[37, 630.4, 286, 166.6];
    _drNear(_drRect(t, 'rep-me1:m1'), rep1, tol: _drFar);
    _drNearIn(t, 'repAv-me1:m1', 'rep-me1:m1', [37, 476.8, 40, 40], rep1);
    _drNearIn(t, 'hide-me1:m1', 'rep-me1:m1', [37, 578.4, 76.3, 40], rep1);
    // the second under the first, with a line over it
    _drNearIn(t, 'rep-u2:p2', 'rep-me1:m1', rep2, rep1);
    // "Ban" since blocking someone is for everyone (the web's "Block" was 81.8 wide).
    _drNearIn(t, 'ban-u2:p2', 'rep-u2:p2', [123.3, 745, 69.2, 40], rep2, tol: 1.5);
    expect(_drRows(t, 'modDr', 'dr-'), ['u3']);
    expect(_drText(t, 'dr-u3'), contains('Pulmonology'));

    // approve: a doctor now, the request gone
    await _drTap(t, 'approve-u5');
    expect((_drMod(a)['doctors']! as Map)['u5'], {'name': 'Dr Karim Mansour', 'spec': 'Cardiology'});
    expect(a.db.raw('apply/u5'), isNull);
    expect(_drText(t, 'modReq'), comEn('mod.none'));
    expect(_drRows(t, 'modDr', 'dr-'), ['u3', 'u5']);

    // reject: the request gone, no doctor
    a.db.put('apply/u2', {'name': 'Sami', 'spec': 'Runner', 'country': '', 'reg': 'X1', 'at': now});
    await comFlush(t);
    expect(_drText(t, 'reqSub-u2'), 'Runner');
    await _drTap(t, 'reject-u2');
    expect(a.db.raw('apply/u2'), isNull);
    expect((_drMod(a)['doctors']! as Map).containsKey('u2'), isFalse);

    // a reported reply shows too, after the posts reported as often (in the order they came); hiding a post
    // takes it off the list, with the replies to it; blocking Sami takes his
    a.db.put('reports/u3', {
      'keys': ['u2:r2x', 'u3:r2', 'me1:m1', 'u2:p2'],
      'at': now,
    });
    await comFlush(t);
    expect(_drRows(t, 'modRep', 'rep-'), ['me1:m1', 'u3:r2', 'u2:p2']);
    expect(_drText(t, 'repWho-u3:r2'), 'drleila 1');
    expect(_drText(t, 'repText-u3:r2'), 'Try a short walk after dinner.');
    await _drTap(t, 'hide-me1:m1');
    expect(_drMod(a)['hidden'], ['me1:m1']);
    expect(_drRows(t, 'modRep', 'rep-'), ['u3:r2', 'u2:p2']);
    a.db.put('reports/u2', {
      'keys': ['u2:r1'],
      'at': now,
    });
    await comFlush(t);
    expect(_drRows(t, 'modRep', 'rep-'), ['u3:r2', 'u2:p2'], reason: 'a reply to a hidden post is gone with it');
    await _drTap(t, 'ban-u2:p2');
    expect(_drMod(a)['banned'], ['u2']);
    expect(_drText(t, 'modRep'), comEn('mod.none'));

    // revoke
    await _drTap(t, 'revoke-u3');
    expect((_drMod(a)['doctors']! as Map).keys, ['u5']);
  });

  testWidgets("the moderators' row only for the owner", (t) async {
    await openCommunity(t, db: _drDb());
    await comGo(t, 'me');
    expect(comKey('row-mod'), findsOneWidget);
    expect(_drText(t, 'row-mod'), comEn('mod.title'));
    await _drTap(t, 'row-mod');
    expect(comNav(t).current, 'mod');

    await t.pumpWidget(const SizedBox());
    await openCommunity(t, db: _drDb(owner: false));
    await comGo(t, 'me');
    expect(comKey('row-mod'), findsNothing);
    // the page itself shows nothing to someone else
    await comGo(t, 'mod');
    expect(comKey('modPanel'), findsNothing);

    await t.pumpWidget(const SizedBox());
    await openCommunity(t, uid: null);
    await comGo(t, 'me');
    expect(comKey('row-mod'), findsNothing);
  });

  testWidgets('Me shows your community picture and nickname once you joined', (t) async {
    final a = await openCommunity(t, db: _drDb());
    await comGo(t, 'me');
    // web me-joined-en
    expect(_drText(t, 'meName'), 'Yassine');
    expect(find.descendant(of: comKey('meAv'), matching: find.byType(ComAvatar)), findsOneWidget);
    expect(_drText(t, 'meAv'), 'Y');
    _drNear(_drRect(t, 'meAv'), [18, 88, 76, 76]);

    // not joined yet: the face and "Me"
    a.db.put('feed/me1', {...mockYassine(now), 'nick': ''});
    await comFlush(t);
    expect(_drText(t, 'meName'), comEn('nav.me'));
    expect(find.descendant(of: comKey('meAv'), matching: find.byType(ComAvatar)), findsNothing);

    // signed out: the same
    await t.pumpWidget(const SizedBox());
    await openCommunity(t, uid: null);
    await comGo(t, 'me');
    expect(_drText(t, 'meName'), comEn('nav.me'));
    expect(find.descendant(of: comKey('meAv'), matching: find.byType(ComAvatar)), findsNothing);
  });

  testWidgets("Settings: signed in as <email>; sign out returns to the community's sign-in card and forgets the "
      'vault key', (t) async {
    final a = await openCommunity(t, db: _drDb());
    expect(a.store.getItem('nafas.vault.me1'), isNotNull);
    await comGo(t, 'prefs');
    await t.ensureVisible(comKey('acPanel'));
    await t.pump();
    expect(_drText(t, 'acTitle'), comEn('acc.title'));
    expect(_drText(t, 'acWho'), comEn('acc.as', {'email': 'me@nafas.test'}));
    // web prefs-account-en: under the habits, over the data
    final panel = _drRect(t, 'acPanel');
    // and Delete my account, on its own row (Sign out and it don't fit side by side at 360)
    expect(panel.height, closeTo(217, 1.5));
    _drNear(_drRect(t, 'acWho').shift(-panel.topLeft), [19, 53, 286, 24.8], tol: 1.5);
    _drNear(_drRect(t, 'acOut').shift(-panel.topLeft), [19, 91.8, 102.8, 48], tol: 1.5);
    expect(_drRect(t, 'acDel').top - _drRect(t, 'acOut').bottom, closeTo(10, .5));
    expect(_drRect(t, 'pfForm').bottom + 14, closeTo(panel.top, .5));
    expect(panel.bottom + 14, closeTo(_drRect(t, 'dataPanel').top, .5));

    await _drTap(t, 'acOut');
    // the vault key leaves the phone's storage, then the community's sign-in card opens
    await comIo(t, until: () => comKey('acForm').evaluate().isNotEmpty);
    expect(_drCom(t).st, ComState.signin);
    expect(comNav(t).current, 'community');
    expect(comKey('acForm'), findsOneWidget);
    expect(a.store.getItem('nafas.vault.me1'), isNull);
    expect(a.auth.email, isNull);

    // signed out, Settings has no account panel
    await comGo(t, 'prefs');
    expect(comKey('acPanel'), findsNothing);
  });
  testWidgets('Settings: Delete my account asks for the password, then deletes it; the sign-in card shows',
      (t) async {
    final a = await openCommunity(t, db: _drDb());
    a.auth.setPassword('me@nafas.test', 'my password');
    final progress = a.store.getItem('nafas.v1');
    await comGo(t, 'prefs');
    await _drTap(t, 'acDel');
    expect(_drText(t, 'delAskT').replaceAll('\n', ' '), comEn('del.askT'));
    expect(find.text(comEn('del.ask')), findsOneWidget);
    await _drTap(t, 'delNo');
    expect(comKey('delAskT'), findsNothing, reason: 'Cancel closes it, nothing deleted');

    await _drTap(t, 'acDel');
    expect(t.widget<NButton>(comKey('delYes')).onPressed, isNull, reason: 'waits for the password');
    await t.enterText(comKey('delPass'), 'wrong');
    await t.pump();
    await _drTap(t, 'delYes');
    await comIo(t, until: () => comKey('delMsg').evaluate().isNotEmpty);
    expect(_drText(t, 'delMsg'), comEn('del.badPass'));
    expect(a.db.raw('feed/me1'), isNotNull);

    // Forgot your password? The link goes to the account's address.
    await _drTap(t, 'delForgot');
    await comIo(t, until: () => _drText(t, 'delMsg') == comEn('acc.resetSent'));
    expect(a.auth.resets, [('me@nafas.test', 'en')]);

    await t.enterText(comKey('delPass'), 'my password');
    await t.pump();
    await _drTap(t, 'delYes');
    await comIo(t, until: () => comKey('acForm').evaluate().isNotEmpty);
    expect((_drCom(t).st, comNav(t).current), (ComState.signin, 'community'));
    expect(comKey('delAskT'), findsNothing);
    expect(_drToast(t), comEn('del.done'));
    expect((a.db.raw('feed/me1'), a.store.getItem('nafas.vault.me1'), a.auth.uid), (null, null, null));
    expect(a.store.getItem('nafas.v1'), progress, reason: "the phone's progress stays");
  });
  testWidgets('moderation: reported stories and people, with hide, ban and their profile', (t) async {
    final db = _drDb()
      ..put('reports/u4', {
        'keys': ['u2:s1', 'u2:_person', 'u3:_person', 'me1:_person'],
        'at': now,
      });
    final a = await openCommunity(t, db: db);
    await comGo(t, 'mod');
    expect(_drRows(t, 'modRep', 'rep-'), contains('u2:s1'));
    expect(_drText(t, 'repText-u2:s1'), 'First run in 5 years 🏃');
    expect(_drText(t, 'repWho-u2:s1'), 'Sami 1');
    expect(find.descendant(of: comKey('rep-u2:s1'), matching: find.text(comEn('c.story'))), findsOneWidget);
    expect(find.text(comEn('mod.people')), findsOneWidget);
    expect(_drRows(t, 'modPpl', 'ppl-'), ['u2', 'u3', 'me1']);
    expect(_drText(t, 'pplWho-u3'), 'Dr Leila 1');
    expectAll([(comKey('banp-me1'), findsNothing), (comKey('pplView-me1'), findsOneWidget)], reason: 'not myself');

    // Hiding the story: gone from everyone's row, and from the list.
    await _drTap(t, 'hide-u2:s1');
    expect(_drMod(a)['hidden'], contains('u2:s1'));
    expect(comKey('rep-u2:s1'), findsNothing);
    expect(a.c!.storyList().map((p) => p.uid), isNot(contains('u2')));

    // Banning a person: gone from the community, and from the list.
    await _drTap(t, 'banp-u2');
    expect(_drMod(a)['banned'], contains('u2'));
    expect(_drRows(t, 'modPpl', 'ppl-'), ['u3', 'me1']);

    // Their profile.
    await _drTap(t, 'pplView-u3');
    expect((comNav(t).current, a.c!.viewUser), ('person', 'u3'));
  });
}
