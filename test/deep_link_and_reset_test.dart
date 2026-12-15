import 'package:alstom_ptw_online/data/repositories/local_permit_repository.dart';
import 'package:alstom_ptw_online/domain/enr_link_policy.dart';
import 'package:alstom_ptw_online/main.dart';
import 'package:alstom_ptw_online/ui/screens/enr_external_portal_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _gate(String route) => ProviderScope(
      child: MaterialApp(
        home: EnrDeepLinkGate(link: EnrLinkPolicy.parse(route)!),
      ),
    );

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> sized(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets('tampered ENR link shows the problem screen and no permit data', (tester) async {
    await sized(tester);
    await tester.pumpWidget(_gate('/enr-approve?stage=2&no=CL1-ENR-0001&token=forged'));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
    expect(find.byType(EnrLinkProblemScreen), findsOneWidget);
    expect(find.textContaining('CL1-ENR-0001'), findsNothing);
  });

  testWidgets('unknown ENR number shows the problem screen', (tester) async {
    await sized(tester);
    await tester.pumpWidget(_gate('/enr-approve?stage=1&no=CL9-ENR-9999&token=x'));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
    expect(find.byType(EnrLinkProblemScreen), findsOneWidget);
  });

  testWidgets('valid token for a completed notice opens read-only portal', (tester) async {
    await sized(tester);
    await tester.pumpWidget(
      _gate('/enr-approve?stage=2&no=CL1-ENR-0001&token=sample-s2-cl1-enr-0001'),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
    expect(find.byType(EnrExternalPortalScreen), findsOneWidget);
    expect(find.byType(EnrLinkProblemScreen), findsNothing);
    expect(find.text('Sign & Save Decision · توقيع واعتماد القرار'), findsNothing);
  });

  testWidgets('reset asks for confirmation and cancel keeps data', (tester) async {
    await sized(tester);
    await tester.pumpWidget(const ProviderScope(child: AlstomPtwOnlineApp()));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset sample demo data…'));
    await tester.pumpAndSettle();
    expect(find.text('Replace all permits with sample data?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LocalPermitRepository.keyBackup), isNull,
        reason: 'nothing was reset');
  });
}
