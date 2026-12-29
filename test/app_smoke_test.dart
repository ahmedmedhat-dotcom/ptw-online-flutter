import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/core/utils/kp_parser.dart';
import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/repositories/local_permit_repository.dart';
import 'package:alstom_ptw_online/main.dart';
import 'package:alstom_ptw_online/state/ptw_controller.dart';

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
    expect(find.text('ALS-LT1-Sec01-OPC-TAP-FRM-0001'), findsOneWidget);

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    expect(find.text('Permit register · CATLDP-LOT 1'), findsOneWidget);
    expect(find.text('Copy register as CSV'), findsOneWidget);
    expect(find.text('Export Excel register'), findsOneWidget);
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
    expect(find.text('ALS-LT1-Sec01-OPC-TAP-FRM-0001'), findsOneWidget);
    expect(find.text('CL1-ENR-0001'), findsNothing);

    await tester.tap(find.text('ALS-LT1-Sec01-OPC-TAP-FRM-0001'));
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
    expect(find.text('New request · CATLDP-LOT 1'), findsOneWidget);
    expect(find.textContaining('CL1 ·'), findsNothing);
    // The code that goes into a LOT 1 number.
    expect(find.text('Sector code *'), findsOneWidget);
    expect(find.text('Track Access Permit'), findsOneWidget);
  });

  testWidgets('Suspended with people inside: book-out is offered; a confirmed '
      'window can be withdrawn', (tester) async {
    tester.view.physicalSize = const Size(1280, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final today = PtwFormatters.isoDate(now);
    Permit tap(String id, String status, String window, String? bookIn) =>
        Permit(
          id: id,
          project: ProjectCode.cl1,
          type: PermitType.tap,
          number: 'CL1-TAP-$id',
          status: status,
          openedAt: now.millisecondsSinceEpoch,
          updated: 0,
          signatures: const {},
          fields: {
            'enrReq': 'Cut line',
            'track': 'UP',
            'dateFrom': today,
            'dateTo': today,
          },
          dailyWindows: [
            DailyEnrWindow(
              id: 'w',
              date: today,
              plannedStart: '00:00',
              plannedEnd: '23:59',
              requestType: 'Cut line',
              status: window,
            ),
          ],
          bookins: [
            if (bookIn != null)
              BookInRecord(
                id: 'b',
                date: today,
                blockPost: '',
                blockNo: '',
                blockStart: '00:00',
                blockEnd: '23:59',
                workers: '2',
                pic: 'Sample PIC',
                state: bookIn,
                dailyWindowId: 'w',
              ),
          ],
        );
    await tester.runAsync(() => LocalPermitRepository().savePermits([
          tap('9001', 'suspended', 'active', 'in'),
          tap('9002', 'open', 'confirmed', null),
        ]));
    await tester.pumpWidget(const ProviderScope(child: AlstomPtwOnlineApp()));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
    final ctrl = ProviderScope.containerOf(
      tester.element(find.byType(AlstomPtwOnlineApp)),
    ).read(ptwControllerProvider.notifier);

    ctrl
      ..setRole(PtwRole.pic)
      ..selectPermit('9001', switchToPermitsIfNeeded: true);
    await tester.pumpAndSettle();
    expect(find.text('Book out · Part 5 log'), findsOneWidget);

    ctrl
      ..setRole(PtwRole.pmp)
      ..selectPermit('9002');
    await tester.pumpAndSettle();
    expect(find.text('Cancelled by ENR'), findsOneWidget);
    expect(find.text('Confirm'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('New request: changing the type keeps the dates and the PIC filled',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: AlstomPtwOnlineApp()));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
    await ProviderScope.containerOf(tester.element(find.text('New request').first))
        .read(ptwControllerProvider.notifier)
        .setCurrentUserName('Ahmed Samir');
    await tester.pumpAndSettle();
    await tester.tap(find.text('New request').first);
    await tester.pumpAndSettle();

    List<String> filled() => [
          for (final l in ['Date *', 'Date from *', 'PIC name *', 'PIC phone *'])
            tester
                .widget<TextField>(find.byWidgetPredicate(
                    (w) => w is TextField && w.decoration?.labelText == l))
                .controller!
                .text,
        ];
    final first = filled();
    expect(first, everyElement(isNotEmpty));
    for (final type in ['General Work Permit', 'Track Access Permit']) {
      await tester.tap(find.text(type).first);
      await tester.pumpAndSettle();
      expect(filled(), first, reason: type);
    }
  });

  testWidgets('New request: PIC name and phone, daily time up to 12 hours',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: AlstomPtwOnlineApp()));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
    await tester.tap(find.text('New request').first);
    await tester.pumpAndSettle();

    Finder field(String label) => find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == label);
    TextField at(String label) => tester.widget<TextField>(field(label));
    expect(field('PIC name *'), findsOneWidget);
    expect(field('PIC phone *'), findsOneWidget);
    expect(find.textContaining('Requester (name'), findsNothing);

    Future<void> times(String a, String b) async {
      at('Daily time from *').controller!.text = a;
      at('Daily time to *').controller!.text = b;
      await tester.enterText(field('PIC phone *'), a);
      ProviderScope.containerOf(tester.element(field('PIC name *')))
          .read(ptwControllerProvider.notifier)
          .setSearchQuery(a + b); // rebuilds the form
      await tester.pumpAndSettle();
    }

    // The workers list and each of the 6 EHS permits: Upload, no number.
    expect(find.text('Upload'), findsNWidgets(7));
    expect(find.textContaining('Add photo'), findsNothing);
    expect(field('No.'), findsNothing);
    expect(field('Which permit *'), findsNothing);
    expect(find.text('No EHS permit required'), findsNothing);
    await tester.ensureVisible(find.text('Hot work'));
    await tester.tap(find.text('Hot work'));
    await tester.pumpAndSettle();
    final other = find.widgetWithText(CheckboxListTile, 'Other');
    await tester.ensureVisible(other.last);
    await tester.tap(other.last);
    await tester.pumpAndSettle();
    expect(field('Which permit *'), findsOneWidget);

    await times('08:00', '08:00');
    expect(find.textContaining('now 24 h'), findsOneWidget);
    await times('20:00', '08:00');
    expect(find.text('12 h a day'), findsOneWidget);
    final submit = find.text('Sign and submit as PIC');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.textContaining('Upload each selected EHS permit'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
