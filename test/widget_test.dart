import 'package:flutter_test/flutter_test.dart';
import 'package:speak_easy/main.dart';

void main() {
  testWidgets('SpeakEasy app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SpeakEasyApp());
    expect(find.byType(SpeakEasyApp), findsOneWidget);
  });
}
