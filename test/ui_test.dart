import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mirarab_crm/auth.dart';
import 'package:mirarab_crm/data.dart';
import 'package:mirarab_crm/main.dart';

void main() {
  testWidgets('admin pages and teacher shell render', (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    store.teachers.add(Teacher(id: 't1', name: 'Ustoz', pin: '1234'));
    store.groups.add(Group(id: 'g1', name: 'Arab A1', price: 300000, teacherId: 't1'));
    store.students.add(Student(id: 's1', name: 'Ali', enrollments: [Enrollment(groupId: 'g1', start: '2026-11')]));
    store.payments.add(Payment(id: 'p1', studentId: 's1', groupId: 'g1', amount: 100000, date: DateTime.now()));
    store.leads.add(Lead(id: 'l1', name: 'Lid'));
    store.expenses.add(Expense(id: 'e1', title: 'Ijara', amount: 50000, date: DateTime.now()));
    await tester.pumpWidget(const MirArabApp());
    expect(find.text('Administrator'), findsOneWidget);
    expect(find.text('Ustoz'), findsOneWidget);
    await tester.tap(find.text('Administrator'));
    await tester.pumpAndSettle();
    store.groups.first.weekdays = [DateTime.now().weekday];
    store.groups.first.time = '14:00';
    store.teachers.first.salaryValue = 40;
    for (final label in ['Lidlar', "O'quvchilar", 'Guruhlar', 'Davomat', 'Dars jadvali', "O'qituvchilar", "E'lonlar", "To'lovlar", 'Qarzdorlar', 'Xarajatlar', 'Sozlamalar', 'Bosh sahifa']) {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }
    await tester.tap(find.text('Qarzdorlar').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('500 000'), findsWidgets); // 2 months * 300k - 100k
    // global search
    await tester.tap(find.text('Qidirish...').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'al');
    await tester.pumpAndSettle();
    expect(find.text('Ali'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    // announcement
    await tester.tap(find.text("E'lonlar").first);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Yangi e'lon"));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Sarlavha'), 'Imtihon');
    await tester.tap(find.text('Saqlash'));
    await tester.pumpAndSettle();
    expect(store.notices.single.title, 'Imtihon');
    await tester.tap(find.text('Davomat').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Jurnal').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oylik jurnal'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Ali'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guruhlar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arab A1'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Davomat'));
    await tester.pumpAndSettle();
    expect(find.text('Ali'), findsOneWidget);
    await tester.tap(find.text('Ali'));
    await tester.pump();
    expect(find.text('Kelmadi'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Mavzu'), 'Alifbo');
    await tester.tap(find.byTooltip('Baho'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Saqlash'));
    await tester.pumpAndSettle();
    final lk = store.lessons.keys.single;
    expect(store.lessons[lk]!.topic, 'Alifbo');
    expect(store.lessons[lk]!.grades, {'s1': 4});
    expect(store.attendance[lk], {'s1': false});
    await tester.tap(find.byTooltip('Haftalik jurnal'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Ali'), findsOneWidget);
  });
  testWidgets('phone size, dark mode, schedule', (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    await session.login('admin', withPin: false);
    await session.toggleDark();
    await tester.pumpWidget(const MirArabApp());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text("Ko'proq"), findsOneWidget);
    for (final label in ["O'quvchilar", 'Davomat', "To'lovlar", 'Asosiy']) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }
    for (final label in ['Dars jadvali', 'Qarzdorlar', 'Guruhlar', 'Sozlamalar']) {
      await tester.tap(find.text("Ko'proq"));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }
  });
}
