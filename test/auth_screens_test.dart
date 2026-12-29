import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:u_and_me/screens/auth/login_screen.dart';
import 'package:u_and_me/screens/auth/signup_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LoginScreen Widget & Validation Tests', () {
    testWidgets('renders login form fields and action links', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            onSignUpTap: () {},
            onLoginSuccess: () {},
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Welcome Back!'), findsOneWidget);
      expect(find.text('Email Address'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Log In'), findsOneWidget);
      expect(find.text('Forgot?'), findsOneWidget);
    });

    testWidgets('blocks login and shows error when email or password is empty', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      bool loginSucceeded = false;
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            onSignUpTap: () {},
            onLoginSuccess: () => loginSucceeded = true,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Log In'));
      await tester.pump();

      expect(loginSucceeded, isFalse);
      expect(
        find.text('Please enter both your email address and password.'),
        findsOneWidget,
      );
    });

    testWidgets('blocks login when Supabase fails with uninitialized/invalid credentials', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      bool loginSucceeded = false;
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            onSignUpTap: () {},
            onLoginSuccess: () => loginSucceeded = true,
          ),
        ),
      );
      await tester.pump();

      final textFields = find.byType(TextField);
      expect(textFields, findsNWidgets(2));
      await tester.enterText(textFields.at(0), 'user@company.com');
      await tester.enterText(textFields.at(1), 'wrongpassword');
      await tester.tap(find.text('Log In'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(loginSucceeded, isFalse);
      expect(
        find.text('Invalid email or password. Please check your credentials and try again.'),
        findsOneWidget,
      );
    });

    testWidgets('triggers onSignUpTap when Join the team is tapped', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      bool signUpTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            onSignUpTap: () => signUpTapped = true,
            onLoginSuccess: () {},
          ),
        ),
      );
      await tester.pump();

      final signUpFinder = find.textContaining('Join the team', findRichText: true);
      await tester.ensureVisible(signUpFinder);
      await tester.tap(signUpFinder);
      await tester.pump();

      expect(signUpTapped, isTrue);
    });
  });

  group('SignupScreen Multi-Step & Validation Tests', () {
    testWidgets('renders role selection step initially', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: SignupScreen(
            onLoginTap: () {},
            onSignUpSuccess: () {},
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(SignupScreen), findsOneWidget);
      expect(find.textContaining('Founder'), findsWidgets);
      expect(find.textContaining('Employee'), findsWidgets);
    });
  });
}
