// integration_test/mobile_gate_test.dart
// Verifies the mobile-app gate (BUG-05): logging in on mobile with a Basic plan
// (hasMobileApp=0) must show the full-screen "Mobile app not included" block.
// Run on an iOS simulator:
//   flutter test integration_test/mobile_gate_test.dart -d <ios-sim-id>
import 'package:assan_jewel/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Basic plan on mobile → blocked with upgrade screen', (tester) async {
    app.main();
    await tester.pump(const Duration(seconds: 1));

    // wait for login screen
    var atLogin = false;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.text('Sign in').evaluate().isNotEmpty) { atLogin = true; break; }
    }
    expect(atLogin, isTrue, reason: 'reached login screen');

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'qa.basic@test.local');
    await tester.enterText(fields.at(1), 'Test@1234');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Sign in'));

    // After login the gate should render the block screen.
    var blocked = false;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.text('Mobile app not included').evaluate().isNotEmpty) { blocked = true; break; }
    }
    expect(blocked, isTrue, reason: 'Basic plan is blocked from the mobile app (BUG-05)');
  });
}
