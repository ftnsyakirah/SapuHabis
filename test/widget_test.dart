import 'package:flutter_test/flutter_test.dart';

import 'package:sapuhabis/main.dart';

void main() {
  testWidgets('app starts on the welcome screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SapuHabisApp());

    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
  });
}
