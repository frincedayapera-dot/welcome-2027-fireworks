import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:welcome_2027_fireworks/main.dart';

void main() {
  testWidgets('start screen, then 10 second countdown begins', (tester) async {
    await tester.pumpWidget(const FireworksApp());
    await tester.pump(const Duration(milliseconds: 500));

    // Title is in the tree (hidden until the countdown ends).
    expect(find.text('WELCOME'), findsOneWidget);
    expect(find.text('2027'), findsOneWidget);
    expect(find.text('START COUNTDOWN'), findsOneWidget);

    await tester.tap(find.text('START COUNTDOWN'));
    await tester.pump();
    expect(find.text('10'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('9'), findsOneWidget);

    // Dispose the screen so the countdown timer is cancelled.
    await tester.pumpWidget(const SizedBox());
  });
}
