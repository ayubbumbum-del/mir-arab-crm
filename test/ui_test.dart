import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mirarab_crm/data.dart';
import 'package:mirarab_crm/main.dart';

void main() {
  testWidgets('admin pages and teacher shell render', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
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
    for (final label in ['Lidlar', "O'quvchilar", 'Guruhlar', "O'qituvchilar", "To'lovlar", 'Qarzdorlar', 'Xarajatlar', 'Sozlamalar', 'Bosh sahifa']) {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }
    await tester.tap(find.text('Qarzdorlar').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('500 000'), findsWidgets); // 2 months * 300k - 100k
    await tester.tap(find.text('Guruhlar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arab A1'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Davomat'));
    await tester.pumpAndSettle();
    expect(find.text('Ali'), findsOneWidget);
  });
}
