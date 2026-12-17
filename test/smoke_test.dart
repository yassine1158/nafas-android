import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/main.dart';

void main() {
  testWidgets('The app starts and shows its name', (tester) async {
    await tester.pumpWidget(const NafasApp());
    expect(find.text('Nafas'), findsOneWidget);
  });
}
