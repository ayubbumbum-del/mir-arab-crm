import 'package:flutter_test/flutter_test.dart';
import 'package:mirarab_crm/data.dart';
import 'package:mirarab_crm/sync.dart';

void main() {
  test('two devices sync add, edit, delete', () async {
    final a = Store(), b = Store();
    final ca = CloudSync(a)..setupForTest('http://127.0.0.1:8765', 't');
    final cb = CloudSync(b)..setupForTest('http://127.0.0.1:8765', 't');

    a.groups.add(Group(id: 'g1', name: 'Arab A1', price: 300000));
    a.students.add(Student(id: 's1', name: 'Ali', enrollments: [Enrollment(groupId: 'g1', start: '2026-12')]));
    await ca.sync();
    expect(ca.lastError, isNull);

    b.students.add(Student(id: 's2', name: 'Vali'));
    await cb.sync();
    expect(cb.lastError, isNull);
    expect(b.students.map((s) => s.name).toSet(), {'Ali', 'Vali'});
    expect(b.group('g1')!.price, 300000);
    expect(b.student('s1')!.enrollments.single.groupId, 'g1');

    await ca.sync();
    expect(a.students.length, 2);

    await Future.delayed(const Duration(milliseconds: 5));
    b.payments.add(Payment(id: 'p1', studentId: 's1', amount: 300000, date: DateTime(2026, 12, 17)));
    b.student('s2')!.name = 'Vali Valiyev';
    await cb.sync();
    await ca.sync();
    expect(a.payments.single.amount, 300000);
    expect(a.student('s2')!.name, 'Vali Valiyev');
    expect(a.balance(a.student('s1')!), 0);

    await Future.delayed(const Duration(milliseconds: 5));
    a.students.removeWhere((s) => s.id == 's2');
    await ca.sync();
    await cb.sync();
    expect(b.student('s2'), isNull);

    // stable: another round changes nothing
    await ca.sync();
    await cb.sync();
    expect(a.students.length, 1);
    expect(b.students.length, 1);

    // lessons and announcements sync too, under /centers/extra (older versions read only /centers/main)
    await Future.delayed(const Duration(milliseconds: 5));
    a.lessons['g1|2026-12-21'] = Lesson(topic: 'Alifbo', homework: '3-mashq', grades: {'s1': 5});
    a.notices.add(Notice(id: 'n1', title: 'Imtihon'));
    await ca.sync();
    await cb.sync();
    expect(cb.lastError, isNull);
    expect(b.lessons['g1|2026-12-21']!.grades, {'s1': 5});
    expect(b.notices.single.title, 'Imtihon');
    await Future.delayed(const Duration(milliseconds: 5));
    b.lessons.clear();
    await cb.sync();
    await ca.sync();
    expect(a.lessons, isEmpty);
    expect(a.notices.length, 1);
  });
}
