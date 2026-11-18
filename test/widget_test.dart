import 'package:flutter_test/flutter_test.dart';
import 'package:commute_share/main.dart';

void main() {
  testWidgets('CommuteShare smoke test', (WidgetTester tester) async {
    // Basic smoke test
    expect(find.byType(CommuteShareApp), isNotNull);
  });
}
