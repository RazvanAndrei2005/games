import 'package:flutter_test/flutter_test.dart';
import 'package:gridclash/main.dart';

void main() {
  testWidgets('GridClash app renders home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const GridClashApp());
    expect(find.text('GridClash'), findsOneWidget);
    expect(find.text('Create a Room'), findsOneWidget);
    expect(find.text('Join a Room'), findsOneWidget);
  });
}
