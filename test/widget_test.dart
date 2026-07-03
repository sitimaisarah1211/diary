import 'package:flutter_test/flutter_test.dart';
import 'package:diary_app/main.dart'; 

void main() {
  testWidgets('Counter value test placeholder', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
  });
}