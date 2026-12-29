import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:u_and_me/main.dart';
import 'package:u_and_me/screens/auth/onboarding_wrapper_screen.dart';

void main() {
  testWidgets('App loads onboarding wrapper smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const ProviderScope(child: UAndMeApp()));
    await tester.pump();
    expect(find.byType(OnboardingWrapperScreen), findsOneWidget);
  });
}
