import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'community/blob_image.dart';
import 'community/community.dart';
import 'community/firebase.dart';
import 'core/formats.dart';
import 'data/android_phone.dart';
import 'data/local_store.dart';
import 'data/migration.dart';
import 'data/photo_store.dart';
import 'i18n/i18n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The pages run under the see-through system bars, as the web app did; each page keeps clear of them.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // The reminders, the widget and the icon's shortcuts: Android only (the app ships there alone).
  final phone = Platform.isAndroid ? AndroidPhone.start() : null;
  final dir = await getApplicationSupportDirectory();
  final (store, i18n, formats) = await (LocalStore.open(dir), I18n.load(), Formats.load()).wait;
  final photos = await PhotoStore.open(dir, store);
  // The community's pictures are kept with the app's cache: the phone may clear them, they come again.
  BlobImage.dir = await getApplicationCacheDirectory();
  // The old app only ever ran on Android: there is something to move only there.
  final legacy = Platform.isAndroid && await prepareMigration(store, dir) ? LegacyReader() : null;
  final community =
      Community(connect: () => startFirebase(store), store: store, clock: () => DateTime.now().millisecondsSinceEpoch);
  runApp(NafasApp(
      store: store,
      photos: photos,
      i18n: i18n,
      formats: formats,
      legacy: legacy,
      community: community,
      phone: await phone));
}
