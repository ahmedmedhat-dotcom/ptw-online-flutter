import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:alstom_ptw_online/main.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App renders cleanly on desktop (1280x800) and switches tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const ProviderScope(child: AlstomPtwOnlineApp()));

    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    expect(find.text('PTW Online'), findsOneWidget);
    expect(find.text('My tasks'), findsOneWidget);
    expect(find.text('All permits'), findsOneWidget);
    expect(find.text('New request'), findsOneWidget);
    expect(find.text('Register'), findsOneWidget);

    await tester.tap(find.text('All permits'));
    await tester.pumpAndSettle();
    expect(find.text('CL1-TAP-0001'), findsOneWidget);

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    expect(find.text('Permit register · CL1'), findsOneWidget);
    expect(find.text('Copy register as CSV'), findsOneWidget);
  });

  testWidgets('ENR Notice is part of its TAP, not a separate list entry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const ProviderScope(child: AlstomPtwOnlineApp()));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    await tester.tap(find.text('All permits'));
    await tester.pumpAndSettle();
    expect(find.text('CL1-TAP-0001'), findsOneWidget);
    expect(find.text('CL1-ENR-0001'), findsNothing);

    await tester.tap(find.text('CL1-TAP-0001'));
    await tester.pumpAndSettle();
    expect(find.text('ENR Notice (Ifada)'), findsOneWidget);

    // One book-in/out section only: Part 5 log, shown after Part 4 renewal.
    final part4 = find.text('Part 4 · Weekly renewal');
    final part5 = find.text('Part 5 · Daily book-in / book-out log');
    expect(part4, findsOneWidget);
    expect(part5, findsOneWidget);
    expect(find.text('Daily book-in / book-out'), findsNothing);
    expect(
      tester.getTopLeft(part5).dy,
      greaterThan(tester.getTopLeft(part4).dy),
    );
  });

  testWidgets('App renders cleanly on mobile (390x844)', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const ProviderScope(child: AlstomPtwOnlineApp()));

    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    expect(find.text('PTW Online'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.text('New request'));
    await tester.pumpAndSettle();
    expect(find.text('New request · CL1'), findsOneWidget);
    expect(find.text('Track Access Permit'), findsOneWidget);
  });
}
