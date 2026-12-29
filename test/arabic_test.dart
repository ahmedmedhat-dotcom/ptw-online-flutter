// The Arabic screens: shown in Arabic, stored and printed in English.
import 'dart:io';

import 'package:alstom_ptw_online/core/i18n/arabic.dart';
import 'package:alstom_ptw_online/core/i18n/tr_widgets.dart' as ui;
import 'package:alstom_ptw_online/core/i18n/tr.dart';
import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/data/seed/sample_permits.dart';
import 'package:alstom_ptw_online/domain/ptw_engine.dart';
import 'package:alstom_ptw_online/main.dart';
import 'package:alstom_ptw_online/pdf/arabic_pdf.dart';
import 'package:alstom_ptw_online/pdf/ptw_pdf_service.dart';
import 'package:alstom_ptw_online/state/ptw_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/dart_literals.dart';
import 'support/pdf_words.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    AppLang.isArabic = true;
  });
  tearDown(() => AppLang.isArabic = false);

  test('English is untouched', () {
    AppLang.isArabic = false;
    expect(tr('Closed'), 'Closed');
  });

  test('whole phrases, lists, required marks and unknown text', () {
    expect(tr('Closed'), kArabic['Closed']);
    expect(tr('Company *'), '${kArabic['Company']} *');
    expect(tr('Civil, Track'), '${kArabic['Civil']}، ${kArabic['Track']}');
    expect(tr('TRACK'), kArabic['Track'], reason: 'headers are upper-cased');
    expect(tr('A. Samir'), 'A. Samir');
    expect(tr('Trench, cable and Track'), 'Trench, cable and Track',
        reason: 'text typed by a user is never half translated');
  });

  test('messages with values keep the values, in order', () {
    final s = tr(PtwEngine.validateDailyTime(
        {'timeFrom': '08:00', 'timeTo': '08:00'})!);
    expect(s, isNot(contains('Maximum')));
    expect(s, contains('12'));
    final own = tr('Only the PIC who requested this permit (A. Samir) can book out.');
    expect(own, contains('A. Samir'));
    expect(own, isNot(contains('Only')));
    expect(tr('Not saved: Date to is before Date from'),
        contains(kArabic['Date to is before Date from']!));
  });

  test('every translation keeps the same values as its English text', () {
    final hole = RegExp(r'\{(\d*)\}');
    for (final e in kArabic.entries) {
      expect(hole.allMatches(e.value).length, hole.allMatches(e.key).length,
          reason: e.key);
      expect(e.value.trim(), isNotEmpty, reason: e.key);
    }
  });

  test('every sentence of the app has an Arabic translation', () {
    final missing = <String>[];
    for (final f in [
      File('lib/main.dart'),
      File('lib/core/config/ptw_config.dart'),
      File('lib/domain/ptw_engine.dart'),
      File('lib/state/ptw_controller.dart'),
      ...Directory('lib/ui').listSync(recursive: true).whereType<File>(),
    ]) {
      if (!f.path.endsWith('.dart')) continue;
      for (final t in dartLiterals(f.readAsStringSync())) {
        final sentence = RegExp(r'[A-Za-z]{2,}[^{}]* [^{}]*[A-Za-z]{2,}').hasMatch(t);
        if (!sentence || RegExp(r'[\u0600-\u06FF]').hasMatch(t)) continue;
        if (kNotTranslated.contains(t)) continue;
        final sample = t.replaceAll('{}', '7');
        if (tr(sample) == sample) missing.add('${f.uri.pathSegments.last}: $t');
      }
    }
    expect(missing, isEmpty, reason: missing.join('\n'));
  });

  test('Arabic and numbers together keep their order in the PDF', () {
    // Shown right to left, "0100 000 0001" must not become "0001 000 0100".
    expect(visualArabic('محمد / 0100 000 0001'), startsWith('0100 000 0001'));
    expect(visualArabic('محمد / +20 100 000 0001'),
        startsWith('+20 100 000 0001'));
    expect(visualArabic('Cable laying'), 'Cable laying');
    expect(arabicWords('حفر من KP 12+300 إلى KP 12+800.'),
        ['حفر', 'من', 'KP 12+300', 'إلى', 'KP 12+800.']);
  });

  test('ranges and form codes keep their order on the screen', () {
    const m = '\u200E';
    expect(isolateNumbers('من 08:00 – 14:00 يوميًا'),
        'من ${m}08:00 – 14:00$m يوميًا');
    expect(isolateNumbers('08:00 – 14:00'), '08:00 – 14:00');
  });

  testWidgets('switch to Arabic: right to left, remembered, data in English',
      (tester) async {
    AppLang.isArabic = false;
    tester.view.physicalSize = const Size(390, 5000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: AlstomPtwOnlineApp()));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
    expect(find.text('My tasks'), findsWidgets);

    await tester.tap(find.text('عربي'));
    await tester.pumpAndSettle();
    expect(find.text('My tasks'), findsNothing);
    expect(find.text(kArabic['My tasks']!), findsWidgets);
    final ctx = tester.element(find.text(kArabic['My tasks']!).first);
    expect(Directionality.of(ctx), TextDirection.rtl);
    expect((await SharedPreferences.getInstance()).getString('ptw.lang'), 'ar');

    // Every tab and permit opens without an error, and nothing changed in the
    // stored data.
    final c = ProviderScope.containerOf(ctx).read(ptwControllerProvider.notifier);
    for (final tab in ['All permits', 'New request', 'Register']) {
      await tester.tap(find.text(kArabic[tab]!).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    for (final p in c.state.permits) {
      c.selectPermit(p.id, switchToPermitsIfNeeded: true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: p.id);
    }
    expect(c.state.permits.first.fields['company'], isNot(matches(r'[\u0600-\u06FF]')));

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('All permits'), findsWidgets);
  });

  test('text typed by a user that looks like a unit is not touched', () {
    expect(tr('Signalling equipment room'), 'Signalling equipment room');
    expect(tr('Telecom room h'), 'Telecom room h');
    expect(tr('5 h 59 min'), contains('59'));
    expect(tr('5 h 59 min'), isNot(contains('min')));
  });

  group('a long description never disappears from the form', () {
    const english = 'Excavate the trench and lay the FOC cables beside the '
        'UP track, then remove all the spoil, protect the existing cables, '
        'install the marker posts and leave the whole area clean and safe at '
        'the end of every shift before the crew leaves the site for the day';
    const arabic = 'حفر خندق وفرد كابلات بجوار السكة مع إزالة ناتج الحفر '
        'وتأمين المكان بالكامل بعد انتهاء الوردية وحماية الكابلات الموجودة '
        'وتركيب العلامات وترك الموقع نظيفا وآمنا في نهاية كل وردية قبل مغادرة '
        'الفريق للموقع كل يوم عمل طوال مدة التصريح المعتمدة من الجهات';
    for (final (name, text) in [('English', english), ('Arabic', arabic)]) {
      for (final id in ['s1', 's3', 's5']) {
        test('$name · $id', () async {
          final all = buildSamplePermits();
          final p = all.firstWhere((x) => x.id == id);
          Future<int> words(String desc) async => pdfWords(
                await PtwPdfService.buildPermitPdfBytes(
                  permit: p.copyWith(fields: {...p.fields, 'desc': desc}),
                  allPermits: [for (final x in all) if (x.type != PermitType.enr) x],
                  logosOverride: testPdfLogos(),
                ),
              );
          final added = await words(text) - await words('');
          expect(added, greaterThanOrEqualTo(text.split(' ').length));
        });
      }
    }
  });

  testWidgets('text typed by a user is shown as typed', (tester) async {
    AppLang.isArabic = true;
    addTearDown(() => AppLang.isArabic = false);
    await tester.pumpWidget(const MaterialApp(
      home: Column(children: [
        ui.Text('Survey', typed: true),
        ui.Text('Report sent', typed: true),
        ui.Text('Other'),
      ]),
    ));
    expect(find.text('Survey'), findsOneWidget);
    expect(find.text('Report sent'), findsOneWidget);
    expect(find.text('Other'), findsNothing);
  });

  testWidgets('an Arabic sentence with numbers reads in order on the English '
      'screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Column(children: [
        ui.Text('توريد 6 كبائن، وزن الواحدة 320 كجم', typed: true),
        ui.Text('Work: توريد 6 كبائن', typed: true),
      ]),
    ));
    final shown = tester.widgetList<RichText>(find.byType(RichText)).toList();
    expect(shown[0].textDirection, TextDirection.rtl);
    expect(shown[0].textAlign, TextAlign.left);
    expect(shown[1].textDirection, isNot(TextDirection.rtl));
  });
}
