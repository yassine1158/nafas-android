import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const NafasApp());
}

/// The Nafas app. For now an empty screen with its name; the pages come next.
class NafasApp extends StatelessWidget {
  const NafasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Nafas',
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: Center(child: Text('Nafas'))),
    );
  }
}
