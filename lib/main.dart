import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/local_store.dart';
import 'data/migration.dart';
import 'data/photo_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationSupportDirectory();
  final store = await LocalStore.open(dir);
  final photos = await PhotoStore.open(dir, store);
  // The old app only ever ran on Android: there is something to move only there.
  final legacy = Platform.isAndroid && needsMigration(store) ? LegacyReader() : null;
  runApp(NafasApp(store: store, photos: photos, legacy: legacy));
}

/// The Nafas app. For now a screen with its name; the pages come next.
class NafasApp extends StatefulWidget {
  const NafasApp({super.key, required this.store, required this.photos, this.legacy});

  final LocalStore store;
  final PhotoStore photos;

  /// The old app's data to move before anything shows (first start on Android), or null.
  final LegacySource? legacy;

  @override
  State<NafasApp> createState() => _NafasAppState();
}

class _NafasAppState extends State<NafasApp> {
  late bool _moving = widget.legacy != null;

  @override
  void initState() {
    super.initState();
    final legacy = widget.legacy;
    if (legacy == null) return;
    migrateOnce(widget.store, widget.photos, read: legacy.read).then((s) {
      debugPrint('Nafas data move: ${s.name}');
      if (mounted) setState(() => _moving = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nafas',
      debugShowCheckedModeBanner: false,
      home: _moving ? _Moving(view: widget.legacy!.view()) : const Scaffold(body: Center(child: Text('Nafas'))),
    );
  }
}

/// While the old data moves: the launch screen's colour, over the WebView that reads it.
class _Moving extends StatelessWidget {
  const _Moving({required this.view});

  final Widget view;

  @override
  Widget build(BuildContext context) {
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return Stack(children: [
      Positioned(left: 0, top: 0, child: view),
      Positioned.fill(child: ColoredBox(color: dark ? const Color(0xFF0F2A7A) : const Color(0xFF1846D1))),
    ]);
  }
}
