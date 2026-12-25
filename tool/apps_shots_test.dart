// Screenshots of the student and teacher apps. Copy to test/ and run with --update-goldens.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mirarab_crm/apps.dart';
import 'package:mirarab_crm/data.dart';
import 'package:mirarab_crm/main.dart' show store;
import 'package:mirarab_crm/portal.dart';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

class MemClient extends PortalClient {
  final Store admin;
  final sent = <String, Map<String, bool>>{};
  final sentL = <String, Lesson>{};
  MemClient(this.admin) : super('mem');
  Map<String, dynamic>? _round(Map<String, dynamic>? m) => m == null ? null : jsonDecode(jsonEncode(m));
  @override
  Future<Map<String, dynamic>?> student(String code) async {
    final s = admin.students.where((s) => s.portalCode == code).firstOrNull;
    return s == null ? null : _round(studentDoc(admin, s));
  }
  @override
  Future<Map<String, dynamic>?> teacher(String code) async {
    final t = admin.teachers.where((t) => t.portalCode == code).firstOrNull;
    return t == null ? null : _round(teacherDoc(admin, t));
  }
  @override
  Future<void> sendMarks(String code, Map<String, Map<String, bool>> marks, {Map<String, Lesson> lessons = const {}}) async {
    sent.addAll(marks);
    sentL.addAll(lessons);
  }
}

void main() {
  final out = Platform.environment['SHOTS'] ?? 'out';
  final admin = Store();
  setUpAll(() async {
    const m = '/root/sdk/flutter/bin/cache/artifacts/material_fonts';
    await _font('Roboto', ['$m/Roboto-Regular.ttf', '$m/Roboto-Medium.ttf', '$m/Roboto-Bold.ttf', '$m/Roboto-Black.ttf']);
    await _font('MaterialIcons', ['$m/MaterialIcons-Regular.otf']);
    admin.fromJson(jsonDecode(File('/tmp/merge/mirarab_data.json').readAsStringSync()));
    final now = DateTime.now();
    for (final g in admin.groups) {
      if (g.price == 0) g.price = 400000;
      if (g.time.isEmpty) g.time = '14:00';
      if (g.weekdays.isEmpty) g.weekdays = [1, 3, 5];
      final ss = admin.studentsOf(g.id);
      for (var d = 1; d < now.day; d++) {
        final day = DateTime(now.year, now.month, d);
        if (!g.weekdays.contains(day.weekday)) continue;
        admin.attendance['${g.id}|${dayKey(day)}'] = {for (var i = 0; i < ss.length; i++) ss[i].id: (i + d) % 6 != 0};
      }
    }
    final s = admin.students.firstWhere((s) => s.enrollments.length >= 2);
    s.portalCode = 'AAAAABBBBB';
    final topics = ['Alifbo: ب ت ث', 'Fe\'l zamonlari', 'Ot va sifat', 'Matn o\'qish', 'Lug\'at: oila'];
    var i = 0;
    for (final e in s.enrollments) {
      for (final k in admin.attendance.keys.where((k) => k.startsWith('${e.groupId}|')).toList()..sort()) {
        i++;
        admin.lessons[k] = Lesson(
            topic: topics[i % topics.length],
            homework: i % 2 == 0 ? '12-betdagi 3-4 mashqlar, 10 ta yangi so\'zni yodlash' : '',
            grades: {s.id: 3 + i % 3},
            notes: i % 4 == 0 ? {s.id: 'Yaxshi tayyorlangan, faol qatnashdi'} : {});
      }
    }
    admin.notices.add(Notice(id: 'n1', title: 'Imtihon shanba kuni', text: 'Shanba soat 10:00 da oraliq imtihon bo\'ladi.', pinned: true));
    admin.notices.add(Notice(id: 'n2', title: 'Yangi yil bayrami', text: '1-2 yanvar dam olish kunlari.', to: 'students'));
    admin.notices.add(Notice(id: 'n3', title: 'Faqat ustozlarga', to: 'teachers'));
    admin.payments.add(Payment(id: 'p1', studentId: s.id, groupId: s.enrollments.first.groupId, amount: 400000,
        date: now.subtract(const Duration(days: 3)), method: 'Click'));
    final t = admin.teachers.firstWhere((t) => t.name.contains('Rustamov'));
    t.portalCode = 'CCCCCDDDDD';
  });

  Future<void> shot(WidgetTester t, String name) async {
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: name);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('$out/$name.png'));
  }

  testWidgets('student app', (t) async {
    t.view.physicalSize = const Size(412 * 2.0, 915 * 2.0);
    t.view.devicePixelRatio = 2;
    final box = AppBox('x');
    final c = MemClient(admin);
    await t.pumpWidget(portalApp(title: 's', home: StudentApp(client: c, box: box)));
    await shot(t, 's1_login');
    await t.enterText(find.byType(TextField), 'wrong');
    await t.tap(find.text('Kirish'));
    await t.pumpAndSettle();
    expect(find.textContaining('10 ta belgi'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'aaaaa-bbbbb');
    await t.tap(find.text('Kirish'));
    await shot(t, 's2_home');
    expect(find.text('Faqat ustozlarga'), findsNothing);
    expect(find.text('Imtihon shanba kuni'), findsOneWidget);
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await shot(t, 's3_home_more');
    await t.tap(find.text('Darslar'));
    await shot(t, 's4_lessons');
    await t.tap(find.text("To'lov"));
    await shot(t, 's5_payments');
    await t.tap(find.text('Profil'));
    await shot(t, 's6_profile');
    await t.drag(find.byType(ListView).first, const Offset(0, -1200));
    await shot(t, 's7_profile_more');
    final mp = box.data['doc'] as Map;
    expect(mp.toString().contains('+998'), isTrue); // own phone only
  });

  testWidgets('teacher app', (t) async {
    t.view.physicalSize = const Size(412 * 2.0, 915 * 2.0);
    t.view.devicePixelRatio = 2;
    final box = AppBox('y');
    final c = MemClient(admin);
    await t.pumpWidget(portalApp(title: 't', home: TeacherApp(client: c, box: box)));
    await t.enterText(find.byType(TextField), 'CCCCCDDDDD');
    await t.tap(find.text('Kirish'));
    await shot(t, 't1_home');
    expect(store.groups.length, 1);
    await t.tap(find.text('Ona tili 1-guruh').first);
    await t.pumpAndSettle();
    await t.tap(find.text(store.studentsOf(store.groups.first.id).first.name)); // first student row
    await t.pump();
    await t.enterText(find.widgetWithText(TextField, 'Mavzu'), 'Kesim va ega');
    await t.enterText(find.widgetWithText(TextField, 'Uyga vazifa'), '25-mashq');
    await t.tap(find.byTooltip('Baho').at(1));
    await t.pumpAndSettle();
    await shot(t, 't2b_grade');
    await t.tap(find.text('5'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Saqlash'));
    await shot(t, 't2_attendance');
    expect(c.sent.isNotEmpty, isTrue);
    expect(c.sent.values.first.values.where((v) => !v).length, 1);
    final l = c.sentL.values.first;
    expect(l.topic, 'Kesim va ega');
    expect(l.homework, '25-mashq');
    expect(l.grades.values, [5]);
    // the teacher app keeps nothing pending after a successful send
    expect(box.data['pendingL'], isEmpty);
    await t.tap(find.byTooltip('Haftalik jurnal'));
    await shot(t, 't3_week');
  });
}
