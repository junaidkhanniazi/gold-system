// integration_test/app_login_test.dart
// Drives the REAL app: boot → splash → first auth screen. On a fresh desktop
// (empty local DB) the offline-first flow routes to REGISTER; online-only mobile
// routes to LOGIN. We assert an interactive auth form renders, and when the LOGIN
// screen is shown we perform a live login (QA Pro) against http://localhost:3000.
//   flutter test integration_test/app_login_test.dart -d macos
//   flutter test integration_test/app_login_test.dart -d <ios-sim-id>
import 'package:assan_jewel/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('boot → interactive auth screen renders (+ live login if login screen)', (tester) async {
    app.main();
    await tester.pump(const Duration(seconds: 1));

    // Splash bootstraps (~2s + setup), then routes to login or register.
    var formUp = false;
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.byType(TextFormField).evaluate().isNotEmpty) { formUp = true; break; }
    }
    expect(formUp, isTrue, reason: 'app booted to an interactive auth screen (login or register)');

    final onLogin = find.text('Sign in').evaluate().isNotEmpty;
    debugPrint('QA: auth screen = ${onLogin ? "LOGIN" : "REGISTER"}');

    if (onLogin) {
      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), 'qa.pro@test.local');
      await tester.enterText(fields.at(1), 'Test@1234');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Sign in'));
      var leftLogin = false;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        if (find.text('Sign in').evaluate().isEmpty) { leftLogin = true; break; }
      }
      expect(leftLogin, isTrue, reason: 'live login succeeded and navigated away from login');
    }
  });
}
