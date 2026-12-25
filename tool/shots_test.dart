// Renders phone screenshots with real fonts. Run:
//   flutter test test/shots/shots_test.dart --update-goldens
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mirarab_crm/auth.dart';
import 'package:mirarab_crm/data.dart';
import 'package:mirarab_crm/main.dart';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

void main() {
  final out = Platform.environment['SHOTS'] ?? 'out';
  setUpAll(() async {
    const m = '/root/sdk/flutter/bin/cache/artifacts/material_fonts';
    await _font('Roboto', ['$m/Roboto-Regular.ttf', '$m/Roboto-Medium.ttf', '$m/Roboto-Bold.ttf']);
    await _font('MaterialIcons', ['$m/MaterialIcons-Regular.otf']);
    final f = File('/tmp/merge/mirarab_data.json');
    if (f.existsSync()) store.fromJson(jsonDecode(f.readAsStringSync()));
    final now = DateTime.now();
    final st = store.students.take(12).toList();
    for (var i = 0; i < st.length; i++) {
      final e = st[i].enrollments.firstOrNull;
      store.payments.add(Payment(id: 'p$i', studentId: st[i].id, groupId: e?.groupId ?? '', amount: 300000 + i * 50000,
          date: now.subtract(Duration(days: i * 9)), method: payMethods[i % payMethods.length]));
    }
    for (final g in store.groups) {
      if (g.price == 0) g.price = 400000;
      if (g.weekdays.isEmpty) g.weekdays = [1, 3, 5];
      if (g.time.isEmpty) g.time = '14:00';
    }
    for (final g in store.groups) {
      final ss = store.studentsOf(g.id);
      for (var d = 1; d <= 20; d++) {
        final day = DateTime(now.year, now.month, d);
        if (!g.weekdays.contains(day.weekday)) continue;
        store.attendance['${g.id}|${dayKey(day)}'] = {for (var i = 0; i < ss.length; i++) ss[i].id: (i + d) % 7 != 0};
      }
    }
    if (store.students.length > 3) store.students[2].birthDate = '${now.day.toString().padLeft(2, '0')}.${now.month.toString().padLeft(2, '0')}.2008';
  });

  Future<void> shot(WidgetTester t, String name) async {
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('$out/$name.png'));
  }

  testWidgets('phone screens', (t) async {
    t.view.physicalSize = const Size(412 * 2.0, 915 * 2.0);
    t.view.devicePixelRatio = 2;
    await session.login('admin', withPin: false);
    await t.pumpWidget(const MirArabApp());
    await shot(t, '01_home');
    final names = Platform.environment['PAGES']?.split(',') ?? ["O'quvchilar", 'Davomat', "To'lovlar"];
    for (final n in names) {
      await t.tap(find.text(n).last);
      await shot(t, '02_${n.replaceAll("'", '')}');
    }
    for (final n in ['Qarzdorlar', 'Guruhlar', 'Hisobot']) {
      if (find.text("Ko'proq").evaluate().isEmpty) break;
      await t.tap(find.text("Ko'proq"));
      await t.pumpAndSettle();
      if (n == 'Qarzdorlar') await shot(t, '03_more');
      final f = find.text(n);
      if (f.evaluate().isEmpty) {
        await t.tapAt(const Offset(200, 100));
        continue;
      }
      await t.tap(f.last);
      await shot(t, '04_$n');
    }
    // student profile
    await t.tap(find.text("O'quvchilar").last);
    await t.pumpAndSettle();
    await t.tap(find.byType(ListTile).first);
    await shot(t, '05_student');
    await t.drag(find.byType(ListView).first, const Offset(0, -700));
    await shot(t, '06_student_more');
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Davomat').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Ona tili 1-guruh').first, 300, scrollable: find.byType(Scrollable).first);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await t.pumpAndSettle();
    await t.tap(find.text('Ona tili 1-guruh').first);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Abdu').first);
    await shot(t, '07_attendance');
    await t.tap(find.byTooltip('Haftalik jurnal'));
    await shot(t, '08_week');
  });
}
