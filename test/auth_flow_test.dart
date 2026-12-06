import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zitface_mobile/screens/legal_information_screen.dart';
import 'package:zitface_mobile/screens/login_screen.dart';
import 'package:zitface_mobile/screens/signup_screen.dart';

void main() {
  testWidgets('login requires Supabase configuration instead of fake success', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    await tester.enterText(find.byType(TextField).first, 'student@example.com');
    await tester.enterText(find.byType(TextField).last, 'correct-horse');
    await tester.tap(find.text('Sign In'));
    await tester.pump();

    expect(find.text('Configure Supabase to sign in.'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('resend confirmation requires Supabase configuration', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.enterText(find.byType(TextField).first, 'student@example.com');
    await tester.tap(find.text('Resend confirmation email'));
    await tester.pump();

    expect(
      find.text('Configure Supabase to resend a confirmation email.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'signup requires Supabase configuration instead of fake success',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));

      await tester.enterText(
        find.widgetWithText(TextField, 'Display name'),
        'Campus Student',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Email address'),
        'student@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'correct-horse',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm password'),
        'correct-horse',
      );
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pump();

      expect(
        find.text('Configure Supabase to create an account.'),
        findsOneWidget,
      );
      expect(find.byType(SignUpScreen), findsOneWidget);
    },
  );

  testWidgets('signup presents legal and minimum-age acknowledgement', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));

    await tester.ensureVisible(
      find.text('I confirm that I am at least 16 years old.'),
    );
    expect(
      find.text('I confirm that I am at least 16 years old.'),
      findsOneWidget,
    );
    expect(
      find.text('I accept the Privacy Policy and Terms of Use.'),
      findsOneWidget,
    );
    expect(find.text('Read the Privacy Policy and Terms'), findsOneWidget);
  });

  testWidgets('legal screen states the active retention policy', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LegalInformationScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Privacy Policy'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Permanent deletion is scheduled after 30 days'),
      400,
      scrollable: find.byType(Scrollable),
    );
    expect(
      find.textContaining('Permanent deletion is scheduled after 30 days'),
      findsOneWidget,
    );
    expect(find.textContaining('Jackframes Innovation'), findsWidgets);
  });
}
