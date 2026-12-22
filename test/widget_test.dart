
import 'package:flutter_test/flutter_test.dart';
import 'package:unicarride/main.dart';

void main() {
  testWidgets('UniCarRide opens login when signed out',
      (WidgetTester tester) async {
    await tester.pumpWidget(const UniCarRideApp());

    await tester.pump();

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });
}
