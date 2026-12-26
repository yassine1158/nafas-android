// Face photos (js/features/photos.js, index.html #photos #photoRem .selfie, css/progress.css, css/today.css,
// css/onboarding.css): the photos page, Today's reminder and onboarding's selfie. Places and sizes come from
// the web app at 360 x 800 with the same state, photos and clock (shots14.py).
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/photos.dart';
import 'package:nafas/ui/pickers.dart' show NDialog;
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/widgets.dart' show Pressable;

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';

late I18n i18n;
late Formats formats;

String en(String key, [Map<String, Object?>? vars]) => i18n.t('en', key, vars);

/// A face photo (`test/fixtures/face<n>.jpg`, 360 x 480).
Uint8List face(int n) => File('test/fixtures/face$n.jpg').readAsBytesSync();

typedef Shot = ({String id, int at, int n});

/// The shots' photo sets (shots14.py): one 10 days old; three on days 1, 15 and 39.
final List<Shot> oneSet = [(id: 'ph1', at: now - 10 * day, n: 1)];
final List<Shot> threeSet = [
  (id: 'ph1', at: richQuit + 2 * hour, n: 1),
  (id: 'ph2', at: richQuit + 14 * day + 3 * hour, n: 2),
  (id: 'ph3', at: now - 2 * day, n: 3),
];

void main() {
  late Directory dir;
  late LocalStore store;
  late PhotoStore photos;
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_photos'));
  tearDown(() => deleteTestDir(dir));

  Finder key(String k) => find.byKey(Key(k));
  String textOf(WidgetTester t, String k) => t
      .renderObject<RenderParagraph>(find.descendant(of: key(k), matching: find.byType(RichText)).first)
      .text
      .toPlainText();
  Rect rect(WidgetTester t, String k) => t.getRect(key(k));
  double scrolled(WidgetTester t) => t.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;

  /// Where [k] is on the whole page (as the web app's measures, scroll added).
  Rect onPage(WidgetTester t, String k) => rect(t, k).translate(0, scrolled(t));

  /// [r] is the web app's box (x, y, w, h) to within [tol] px.
  void near(Rect r, List<double> web, {double tol = 1, String? reason}) {
    expect([r.left, r.top, r.width, r.height], [for (final v in web) closeTo(v, tol)], reason: reason);
  }

  /// A photo inside [k] (not the drawn face).
  Finder photoIn(String k) => find.descendant(of: key(k), matching: find.byType(Image));

  /// Text shown as [s], also when balancing broke it into lines (BalancedText).
  Finder shown(String s) =>
      find.byWidgetPredicate((w) => w is Text && (w.data == s || w.semanticsLabel == s), description: 'text "$s"');

  /// The app on a 360 dp phone with the web screenshots' system bars, in [kind]'s state (none: the intro,
  /// in [lang]) with [set]'s photos saved, on Today or on [page].
  Future<void> open(WidgetTester t,
      {String? page,
      String? kind = 'rich',
      String lang = 'en',
      List<Shot> set = const [],
      int Function()? clock}) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.platformDispatcher.localesTestValue = [Locale(lang)];
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearLocalesTestValue();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      if (kind != null) await s.setItem('nafas.v1', state(kind, lang: lang));
      final p = await PhotoStore.open(dir, s);
      for (final x in set) {
        await p.put(PhotoRec(id: x.id, at: x.at, type: 'image/jpeg'), face(x.n));
      }
      return (s, p);
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: clock ?? () => now));
    await t.pump();
    if (page != null) {
      NafasScope.read(t.element(key('page-home'))).nav.go(page);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
    }
  }

  /// Taps [k] once it is in view (after a scroll under way ends: a scrolling list lets no tap through).
  Future<void> tap(WidgetTester t, String k) async {
    await t.pump(const Duration(milliseconds: 400));
    await t.ensureVisible(key(k));
    await t.pump();
    await t.tap(key(k));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  /// Scrolls [k] into view; the page builds what is far below only when it comes near. Jumps, so the
  /// page's end never stretches (which would scale what is measured).
  Future<void> scrollTo(WidgetTester t, String k) async {
    final at = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    while (key(k).evaluate().isEmpty && at.pixels < at.maxScrollExtent) {
      at.jumpTo(math.min(at.pixels + 300, at.maxScrollExtent));
      await t.pump();
    }
    await t.ensureVisible(key(k));
    await t.pump();
  }

  /// Lets the files' reads and writes run (they run outside the test's clock) until [done].
  Future<void> io(WidgetTester t, bool Function() done) async {
    for (var i = 0; i < 50 && !done(); i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
    expect(done(), isTrue, reason: 'the files were not read or written in time');
    await t.pump();
  }

  /// [pickFacePhoto] answers with [answer] for this test; the sources it was asked for are returned.
  List<ImageSource> picker(Future<Uint8List?> Function() answer) {
    final saved = pickFacePhoto;
    addTearDown(() => pickFacePhoto = saved);
    final asked = <ImageSource>[];
    pickFacePhoto = (source) {
      asked.add(source);
      return answer();
    };
    return asked;
  }

  /// From the intro to onboarding's last step, with good habits.
  Future<void> toPromise(WidgetTester t) async {
    await tap(t, 'inSkip');
    await tap(t, 'obNext');
    await t.enterText(key('perDay'), '20');
    await t.enterText(key('packPrice'), '10');
    await t.pump();
    await tap(t, 'obNext');
    await tap(t, 'obNext');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump();
  }

  group('photos page', () {
    testWidgets('three photos: Take, the note, then and now (day 1 against day 39), the strip newest first '
        '(renderPhotos)', (t) async {
      await open(t, page: 'photos', set: threeSet);
      expect(textOf(t, 'photoTake'), en('photo.take'));
      expect(textOf(t, 'photoNote'), en('photo.hint'));
      expect(key('photoEmpty'), findsNothing);
      expect([textOf(t, 'cmpAL'), textOf(t, 'cmpBL')], [en('photo.day', {'n': 1}), en('photo.day', {'n': 39})]);
      expect([for (final id in ['ph3', 'ph2', 'ph1']) textOf(t, 'shotL-$id')],
          [for (final n in [39, 15, 1]) en('photo.day', {'n': n})]);
      expect(find.descendant(of: key('cmp'), matching: find.byType(Image)), findsNWidgets(2));

      near(rect(t, 'photoPanel'), [18, 92, 324, 708.8], tol: 1.5);
      near(rect(t, 'photoTake'), [37, 111, 134.8, 48]);
      near(rect(t, 'photoNote'), [37, 173, 286, 43.4]);
      near(rect(t, 'cmp'), [37, 230.4, 286, 381.3]);
      near(rect(t, 'cmpDv'), [178.5, 230.4, 3, 381.3]);
      near(rect(t, 'cmpAL'), [47, 576.7, 53.4, 25]);
      near(rect(t, 'cmpBL'), [248.2, 576.7, 64.8, 25]);
      near(rect(t, 'strip'), [37, 625.7, 286, 156.1], tol: 1.5);
      for (final (i, id) in [(0, 'ph3'), (1, 'ph2'), (2, 'ph1')]) {
        near(rect(t, 'shotI-$id'), [37 + 106.0 * i, 625.7, 96, 128], tol: 1.5, reason: id);
        near(rect(t, 'shotL-$id'), [37 + 106.0 * i, 757.7, 96, 20.1], tol: 1.5, reason: id);
      }
      near(rect(t, 'delPhoto-ph3'), [89, 629.7, 40, 40], tol: 1.5);
      expect(find.bySemanticsLabel(en('prog.delete')), findsNWidgets(3));
    });

    testWidgets('one photo: no then and now; the strip follows the note', (t) async {
      await open(t, page: 'photos', set: oneSet);
      expect(key('cmp'), findsNothing);
      expect(textOf(t, 'shotL-ph1'), en('photo.day', {'n': 31}));
      near(rect(t, 'strip'), [37, 230.4, 286, 156.1], tol: 1.5);
      expect(rect(t, 'photoPanel').height, closeTo(313.5, 1.5));
    });

    testWidgets('no photo: "No photo yet" over an empty strip', (t) async {
      await open(t, page: 'photos');
      expect(textOf(t, 'photoEmpty'), en('photo.empty'));
      near(rect(t, 'photoEmpty'), [37, 230.4, 286, 24.8]);
      expect(rect(t, 'photoPanel').height, closeTo(200.2, 1.5));
    });

    testWidgets('Arabic: Take on the right, the note on one line, day 1 still on the left of then and now, the '
        'strip from the right', (t) async {
      await open(t, page: 'photos', lang: 'ar', set: threeSet);
      String ar(String k, [Map<String, Object?>? v]) => i18n.t('ar', k, v);
      expect([textOf(t, 'cmpAL'), textOf(t, 'cmpBL')], [ar('photo.day', {'n': 1}), ar('photo.day', {'n': 39})]);
      near(rect(t, 'photoTake'), [209.7, 111, 113.3, 48], tol: 1.5);
      near(rect(t, 'photoNote'), [37, 173, 286, 21.7]);
      near(rect(t, 'cmp'), [37, 208.7, 286, 381.3], tol: 1.5);
      near(rect(t, 'cmpAL'), [47, 547, 59.9, 33], tol: 1.5);
      near(rect(t, 'cmpBL'), [241.7, 547, 71.3, 33], tol: 1.5);
      near(rect(t, 'strip'), [37, 604, 286, 156.1], tol: 1.5);
      near(rect(t, 'shotI-ph3'), [227, 604, 96, 128], tol: 1.5);
      near(rect(t, 'shotI-ph2'), [121, 604, 96, 128], tol: 1.5);
      near(rect(t, 'delPhoto-ph3'), [231, 608, 40, 40], tol: 1.5);
    });

    testWidgets('Take a photo: the camera or the phone\'s photos; the photo is kept with its time and comes first',
        (t) async {
      await open(t, page: 'photos', set: oneSet);
      final asked = picker(() async => face(2));
      await tap(t, 'photoTake');
      expect(t.widget<NDialog>(find.byType(NDialog)).title, en('photo.section'));
      expect(textOf(t, 'srcCamera'), en('photo.take'));
      expect(textOf(t, 'srcGallery'), en('photo.gallery'));
      await tap(t, 'srcCamera');
      await io(t, () => find.text(en('toast.saved')).evaluate().isNotEmpty);
      expect(asked, [ImageSource.camera]);
      expect(photos.all().length, 2);
      final rec = photos.all().last;
      expect((rec.at, rec.type), (now, 'image/jpeg'));
      expect(photos.file(rec.id).readAsBytesSync(), face(2));
      expect(key('srcCamera'), findsNothing, reason: 'the choice has closed');
      expect(rect(t, 'shot-${rec.id}').left, closeTo(37, .5), reason: 'newest first');
      expect(textOf(t, 'shotL-${rec.id}'), en('photo.day', {'n': 41}));
      expect(key('cmp'), findsOneWidget, reason: 'two photos: then and now');

      await tap(t, 'photoTake');
      await tap(t, 'srcGallery');
      await io(t, () => photos.all().length == 3);
      expect(asked, [ImageSource.camera, ImageSource.gallery]);
    });

    testWidgets('nothing taken: nothing kept, no word', (t) async {
      await open(t, page: 'photos', set: oneSet);
      picker(() async => null);
      await tap(t, 'photoTake');
      await tap(t, 'srcCamera');
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump();
      expect(photos.all().length, 1);
      expect(find.text(en('toast.saved')), findsNothing);
    });

    testWidgets('a photo that cannot be taken: "couldn\'t be saved", nothing kept', (t) async {
      await open(t, page: 'photos', set: oneSet);
      picker(() async => throw PlatformException(code: 'no_available_camera'));
      await tap(t, 'photoTake');
      await tap(t, 'srcCamera');
      expect(find.text(en('photo.fail')), findsOneWidget);
      expect(photos.all().length, 1);
    });

    testWidgets('delete: the photo leaves at once, its file too; Undo brings it back as it was', (t) async {
      await open(t, page: 'photos', set: threeSet);
      final bytes = photos.file('ph2').readAsBytesSync();
      await tap(t, 'delPhoto-ph2');
      expect(key('shot-ph2'), findsNothing);
      expect([for (final p in photos.all()) p.id], ['ph1', 'ph3']);
      expect(find.text(en('toast.deleted')), findsOneWidget);
      await io(t, () => !photos.file('ph2').existsSync());
      await t.tap(find.text(en('toast.undo')));
      await io(t, () => photos.has('ph2'));
      expect([for (final p in photos.all()) (p.id, p.at)], [for (final s in threeSet) (s.id, s.at)]);
      expect(photos.file('ph2').readAsBytesSync(), bytes);
      expect(key('shot-ph2'), findsOneWidget);
    });

    testWidgets('then and now: a drag or a tap moves the line; a screen reader moves it 5 % a step', (t) async {
      await open(t, page: 'photos', set: threeSet);
      final cmp = rect(t, 'cmp');
      await t.dragFrom(cmp.center, Offset(-cmp.width / 4, 0));
      await t.pump();
      expect(rect(t, 'cmpDv').center.dx, closeTo(cmp.left + cmp.width / 4, 1));
      await t.tapAt(Offset(cmp.left + cmp.width * .8, cmp.center.dy));
      await t.pump();
      expect(rect(t, 'cmpDv').center.dx, closeTo(cmp.left + cmp.width * .8, 1));
      final slider = t.getSemantics(key('cmp')).getSemanticsData();
      expect((slider.label, slider.value, slider.flagsCollection.isSlider), (en('photo.compare'), '80%', true));
      final named = find.semantics.byLabel(en('photo.compare'));
      t.semantics.increase(named);
      await t.pump();
      expect(rect(t, 'cmpDv').center.dx, closeTo(cmp.left + cmp.width * .85, 1));
      t.semantics.decrease(named);
      t.semantics.decrease(named);
      await t.pump();
      expect(t.getSemantics(key('cmp')).getSemanticsData().value, '75%');
    });
  });

  group("Today's reminder", () {
    testWidgets('no photo yet: after the reasons, "Your face" asks for the day-one photo (#photoRem)', (t) async {
      await open(t);
      await scrollTo(t, 'slip');
      Rect at(String k) => onPage(t, k);
      expect(textOf(t, 'remLbl'), en('photo.section'));
      expect(textOf(t, 'remText'), en('photo.empty'));
      expect(textOf(t, 'remTake'), en('photo.take'));
      expect(photoIn('remPh'), findsNothing, reason: 'the drawn face');
      near(at('reasons'), [18, 1332.6, 324, 167.9], tol: 2.5);
      near(at('photoRem'), [18, 1514.5, 324, 184], tol: 2.5);
      near(at('remPh'), [37, 1533.5, 84, 84], tol: 2.5);
      near(at('remLbl'), [135, 1537.9, 188, 21.7], tol: 2.5);
      near(at('remText'), [135, 1563.5, 188, 49.6], tol: 2.5);
      near(at('remTake'), [37, 1631.5, 134.8, 48], tol: 2.5);
      final slip = t.getRect(find.descendant(of: key('slip'), matching: find.byType(Pressable)).first);
      near(slip.translate(0, scrolled(t)), [135.6, 1712.5, 88.7, 44], tol: 2.5);
    });

    testWidgets('a week after the last photo it asks again, with that photo; before, it stays away', (t) async {
      var time = now;
      await open(t, set: [(id: 'ph1', at: now - 7 * day + minute, n: 1)], clock: () => time);
      await scrollTo(t, 'slip');
      expect(key('photoRem'), findsNothing);
      time += minute;
      await t.pump(const Duration(seconds: 1));
      expect(key('photoRem'), findsOneWidget);
      expect(textOf(t, 'remText'), en('photo.remind'));
      expect(photoIn('remPh'), findsOneWidget);
    });

    testWidgets('German: the longer words (one-de)', (t) async {
      await open(t, lang: 'de', set: oneSet);
      await scrollTo(t, 'slip');
      Rect at(String k) => onPage(t, k);
      // 22.3 lower than on the web: "Nächstes Abzeichen in" takes two lines on Today's badge tile.
      near(at('photoRem'), [18, 1560.2, 324, 184], tol: 2.5);
      near(at('remText'), [135, 1609.2, 188, 49.6], tol: 2.5);
      near(at('remTake'), [37, 1677.2, 161.4, 48], tol: 2.5);
    });

    testWidgets('a photo taken from it sends it away', (t) async {
      await open(t);
      picker(() async => face(1));
      await scrollTo(t, 'remTake');
      await tap(t, 'remTake');
      await tap(t, 'srcCamera');
      await io(t, () => photos.all().isNotEmpty);
      expect(key('photoRem'), findsNothing);
    });
  });

  group('onboarding', () {
    testWidgets('the last step starts with the selfie: a face, the title, the words and Take a photo', (t) async {
      await open(t, kind: null);
      await toPromise(t);
      expect(shown(en('ob.photo.title')), findsOneWidget);
      expect(textOf(t, 'selfieSub'), en('ob.photo.sub'));
      expect(textOf(t, 'selfieBtn'), en('photo.take'));
      expect(photoIn('selfiePrev'), findsNothing);
      near(rect(t, 'selfie'), [18, 116.7, 324, 241.1], tol: 1.5);
      near(rect(t, 'selfiePrev'), [37, 195.2, 84, 84], tol: 1.5);
      near(rect(t, 'selfieT'), [135, 135.7, 188, 39.9], tol: 1.5);
      near(rect(t, 'selfieSub'), [135, 183.6, 188, 99.2], tol: 1.5);
      near(rect(t, 'selfieBtn'), [135, 290.8, 134.8, 48], tol: 1.5);
      // Nine lines of text above it, each a whole pixel high here (24.8 px on the web, 25 here).
      near(rect(t, 'promise'), [75.6, 499.5, 208.8, 208.8], tol: 3);
    });

    testWidgets('with a photo kept: the newest shows, and the button says Take another', (t) async {
      await open(t, kind: null, set: threeSet);
      await toPromise(t);
      expect(textOf(t, 'selfieBtn'), en('photo.retake'));
      final img = t.widget<Image>(photoIn('selfiePrev'));
      expect((img.image as FileImage).file.path, photos.file('ph3').path);
      near(rect(t, 'selfieBtn'), [135, 290.8, 135.8, 48], tol: 1.5);
    });

    testWidgets('the selfie taken shows at once', (t) async {
      await open(t, kind: null);
      await toPromise(t);
      picker(() async => face(3));
      await tap(t, 'selfieBtn');
      await tap(t, 'srcCamera');
      await io(t, () => photos.all().isNotEmpty);
      expect(textOf(t, 'selfieBtn'), en('photo.retake'));
      expect(photoIn('selfiePrev'), findsOneWidget);
    });
  });

  group('files', () {
    test('a photo\'s type comes from its first bytes (JPEG when unknown)', () {
      Uint8List b(String s) => Uint8List.fromList(latin1.encode(s));
      expect(photoType(face(1)), 'image/jpeg');
      expect(photoType(b('\x89PNG\r\n\x1a\n')), 'image/png');
      expect(photoType(b('RIFF\x00\x00\x00\x00WEBPVP8 ')), 'image/webp');
      expect(photoType(b('GIF89a')), 'image/gif');
      expect(photoType(Uint8List(0)), 'image/jpeg');
    });

    test("Android's cloud backup leaves the photos out: they stay on this phone", () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
      expect(manifest, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
      final full = File('android/app/src/main/res/xml/backup_rules.xml').readAsStringSync();
      expect(full, contains('<exclude domain="file" path="photos/"/>'));
      final rules = File('android/app/src/main/res/xml/data_extraction_rules.xml').readAsStringSync();
      final cloud = RegExp(r'<cloud-backup>([\s\S]*?)</cloud-backup>').firstMatch(rules)!.group(1)!;
      expect(cloud, contains('<exclude domain="file" path="photos/"/>'));
    });
  });
}
