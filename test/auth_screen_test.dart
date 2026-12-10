import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:staywise/features/auth/auth_screen.dart';

void main() {
  testWidgets('renders the sign-in form and bundled Lottie animation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Good to have you back.'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switches to account creation fields', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.pump();

    await tester.tap(find.text('Create account'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Let’s get you settled.'), findsOneWidget);
    expect(find.text('Your name'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);
    expect(
      find.text('I agree to the Terms of Service and Privacy Policy.'),
      findsOneWidget,
    );
  });
}
