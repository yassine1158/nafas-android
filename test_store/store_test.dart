// The Google Play pictures, drawn by the app's own code into build/store: the icon (512 x 512, with alpha),
// and for each listing language the feature graphic (1024 x 500) and six phone screenshots (1080 x 1920),
// without alpha as Play asks: Today, SOS, Health, Progress, the community and Move, each with its caption
// from store/shots.json. Run: TZ=Europe/Paris flutter test test_store (tools/site's --store reads them).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/community/community.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/sos.dart';
import 'package:nafas/ui/today.dart';

import '../test/support/community_seed.dart';
import '../test/support/fake_firebase.dart';
import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';
import 'frame.dart';
import 'png.dart';

/// The listing's languages and the app language each is drawn in.
const listing = {
  'en-US': 'en', 'ar': 'ar', 'fr-FR': 'fr', 'es-ES': 'es', 'de-DE': 'de', 'it-IT': 'it', 'tr-TR': 'tr', 'pt-BR': 'pt', //
};

const out = 'build/store';

/// Sami's post in the community picture, in each language (the tests' mock writes it in English).
const day12 = {
  'en': 'Day 12 without smoking. The mornings are the hardest, but coffee tastes better now.',
  'ar': 'اليوم 12 بلا تدخين. الصباح هو الأصعب، لكنّ طعم القهوة صار أطيب.',
  'fr': 'Jour 12 sans fumer. Les matins sont les plus durs, mais le café a meilleur goût maintenant.',
  'es': 'Día 12 sin fumar. Las mañanas son lo más difícil, pero el café ya sabe mejor.',
  'de': 'Tag 12 ohne Rauchen. Die Morgen sind am schwersten, aber der Kaffee schmeckt jetzt besser.',
  'it': 'Giorno 12 senza fumare. Le mattine sono le più dure, ma il caffè ora ha un sapore migliore.',
  'tr': 'Sigarasız 12. gün. Sabahlar en zoru ama kahvenin tadı artık daha güzel.',
  'pt': 'Dia 12 sem fumar. As manhãs são as mais difíceis, mas o café está com um gosto melhor agora.',
};

/// The phone: a Pixel's 412 x 915 points at 2 pixels a point, with Android's status bar (32 points) and
/// gesture bar (20) around the app.
const phone = Size(824, 1830), statusBar = 64.0, gestureBar = 40.0;

/// What the view shows, with real shadows (tests draw them flat) and its pictures (the Move page's photo),
/// which are decoded off the tests' clock.
Future<ui.Image> capture(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  final view = t.binding.renderViews.first;
  debugDisableShadows = false;
  try {
    view.reassemble();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    final layer = view.debugLayer! as OffsetLayer;
    return (await t.runAsync(() => layer.toImage(Offset.zero & t.view.physicalSize, pixelRatio: 1)))!;
  } finally {
    debugDisableShadows = true;
  }
}

/// Draws [picture] at [size] (a pixel a point) and writes it to [path], with its alpha channel only if [alpha].
Future<void> draw(WidgetTester t, Widget picture, Size size, String path, {bool rtl = false, bool alpha = false}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.view.padding = FakeViewPadding.zero;
  t.view.viewPadding = FakeViewPadding.zero;
  await t.pumpWidget(Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: picture));
  // The mark's SVG is read off the tests' clock.
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  await t.pump();
  final image = await capture(t);
  final rgba = (await t.runAsync(() async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    return data!.buffer.asUint8List();
  }))!;
  image.dispose();
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(encodePng(rgba, size.width.toInt(), size.height.toInt(), alpha: alpha));
}

void main() {
  late I18n i18n;
  late Formats formats;
  late Map<String, dynamic> words;
  setUpAll(() async {
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
    words = jsonDecode(File('store/shots.json').readAsStringSync()) as Map<String, dynamic>;
  });

  /// The six pages in [lang], in the pictures' order: Today, SOS, Health, Progress, the community and Move, 40
  /// days in (the 'rich' state, less its slips since the restart: 40 days smoke-free, as the first caption
  /// says) with the reasons from the app's list, and the tests' community; each with whether the page asks for
  /// light status bar icons.
  Future<List<(ui.Image, bool)>> pages(WidgetTester t, String lang) async {
    t.platformDispatcher.localesTestValue = [Locale(lang)];
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = phone;
    t.view.padding = const FakeViewPadding(top: statusBar, bottom: gestureBar);
    t.view.viewPadding = const FakeViewPadding(top: statusBar, bottom: gestureBar);
    addTearDown(() {
      t.platformDispatcher.clearLocalesTestValue();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
      t.view.reset();
    });
    final dir = Directory.systemTemp.createTempSync('nafas_store');
    addTearDown(() => deleteTestDir(dir));
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      final events = [for (final e in richEvents()) if (e['type'] != 'slip' || (e['at']! as int) < richQuit) e];
      await s.setItem(
          'nafas.v1', state('rich', lang: lang, reasons: const ['@health', '@money', '@kids'], eventList: events));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    final sami = mockSami(now);
    final db = seedMock(now)
      ..put('feed/u2', {
        ...sami,
        'posts': [
          for (final p in (sami['posts']! as List).cast<Map<String, Object?>>())
            p['id'] == 'p1' ? {...p, 'text': day12[lang]} : p,
        ],
      });
    final com = Community(
        connect: () async => fakeBackend(store, db: db, uid: 'me1', clock: () => now), store: store, clock: () => now);
    addTearDown(com.dispose);
    await t.pumpWidget(
        NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now, community: com));
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await t.pump();
      }
    }

    await settle();
    final nav = NafasScope.read(t.element(find.byType(Shell))).nav;
    final shots = <String, (ui.Image, bool)>{};
    Future<void> shoot(String id) async {
      final image = await capture(t);
      // A test, which the analyzer only knows by the folder test/.
      // ignore: invalid_use_of_visible_for_testing_member
      shots[id] = (image, SystemChrome.latestStyle?.statusBarIconBrightness != Brightness.dark);
    }

    await shoot('home');
    for (final id in ['health', 'progress', 'community', 'move']) {
      nav.go(id);
      await settle();
      await shoot(id);
    }
    nav.go('home');
    await settle();
    openSos(t.element(find.byType(TodayPage)), tips: const [3, 8, 9]);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await shoot('sos');
    return [for (final id in ['home', 'sos', 'health', 'progress', 'community', 'move']) shots[id]!];
  }

  testWidgets('the icon', (t) async {
    addTearDown(t.view.reset);
    await draw(t, const StoreIcon(), const Size(512, 512), '$out/icon.png', alpha: true);
  });

  for (final MapEntry(key: locale, value: lang) in listing.entries) {
    testWidgets('$locale: the six screenshots and the feature graphic', (t) async {
      final screens = await pages(t, lang);
      final w = words[locale] as Map<String, dynamic>;
      final captions = (w['captions'] as List).cast<String>();
      for (final (i, (screen, lightIcons)) in screens.indexed) {
        await draw(
            t,
            StoreShot(
                caption: captions[i],
                captions: captions,
                screen: screen,
                lightIcons: lightIcons,
                part: (i + 1) / 7,
                statusBar: statusBar,
                gestureBar: gestureBar),
            const Size(1080, 1920),
            '$out/$locale/phoneScreenshots/${i + 1}.png',
            rtl: lang == 'ar');
        screen.dispose();
      }
      await draw(t, FeatureGraphic(tagline: w['feature'] as String), const Size(1024, 500),
          '$out/$locale/featureGraphic.png',
          rtl: lang == 'ar');
    });
  }

  test("the pictures are there, with Play's sizes and colour types, and not one colour", () {
    expect(Map<String, dynamic>.from(jsonDecode(File('store/shots.json').readAsStringSync()) as Map).keys.toSet(),
        listing.keys.toSet());
    void check(String path, int width, int height, int colourType) {
      final bytes = File('$out/$path').readAsBytesSync();
      final header = ByteData.sublistView(bytes, 16, 26);
      expect((header.getUint32(0), header.getUint32(4)), (width, height), reason: path);
      expect(header.getUint8(8), 8, reason: '$path: 8 bits a channel');
      expect(header.getUint8(9), colourType, reason: '$path: PNG colour type');
      final image = img.decodePng(bytes)!;
      final colours = {
        for (var y = 0; y < height; y += height ~/ 40)
          for (var x = 0; x < width; x += width ~/ 40) image.getPixel(x, y).toList().join(','),
      };
      expect(colours.length, greaterThan(2), reason: '$path: a picture, not one colour');
    }

    check('icon.png', 512, 512, 6);
    for (final locale in listing.keys) {
      check('$locale/featureGraphic.png', 1024, 500, 2);
      for (var i = 1; i <= 6; i++) {
        check('$locale/phoneScreenshots/$i.png', 1080, 1920, 2);
      }
    }
  });
}
