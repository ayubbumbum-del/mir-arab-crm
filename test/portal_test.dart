import 'package:flutter_test/flutter_test.dart';
import 'package:mirarab_crm/data.dart';
import 'package:mirarab_crm/portal.dart';

// Needs the fake database: python3 /tmp/fake/rtdb.py (127.0.0.1:8765)
void main() {
  test('codes', () {
    final c = newPortalCode();
    expect(c.length, 10);
    expect(cleanCode(prettyCode(c).toLowerCase()), c);
    expect(cleanCode('abc'), '');
  });
  test('publish, read, teacher marks come back', () async {
    const url = 'http://127.0.0.1:8765';
    final store = Store();
    final t = Teacher(id: 't1', name: 'Rustamov Jamshid', portalCode: newPortalCode());
    final g = Group(id: 'g1', name: 'Ona tili 1-guruh', teacherId: 't1', price: 300000, weekdays: [1, 2, 3, 4, 5, 6]);
    final s = Student(id: 's1', name: 'Ali Valiyev', portalCode: newPortalCode(),
        enrollments: [Enrollment(groupId: 'g1', start: monthKey(DateTime.now()))]);
    final s2 = Student(id: 's2', name: 'Boshqa', enrollments: [Enrollment(groupId: 'g1', start: monthKey(DateTime.now()))]);
    store.teachers.add(t);
    store.groups.add(g);
    store.students.addAll([s, s2]);
    store.payments.add(Payment(id: 'p1', studentId: 's1', groupId: 'g1', amount: 100000, date: DateTime.now()));
    final pub = PortalPublisher(store);
    await pub.run(url, 'tok');
    expect(pub.lastError, isNull);

    final client = PortalClient(url);
    final sd = await client.student(s.portalCode);
    expect(sd!['name'], 'Ali Valiyev');
    expect(sd['balance'], -200000);
    expect((sd['groups'] as List).first['teacher'], 'Rustamov Jamshid');
    expect(sd.toString().contains('Boshqa'), isFalse); // no other students' data

    final td = await client.teacher(t.portalCode);
    expect((td!['students'] as List).length, 2);

    final key = 'g1|${dayKey(DateTime.now())}';
    await client.sendMarks(t.portalCode, {key: {'s1': true, 's2': false}});
    // a mark for a group that is not the teacher's is ignored
    await client.sendMarks(t.portalCode, {'gX|2026-01-01': {'s1': false}});
    await pub.run(url, 'tok');
    expect(store.attendance[key], {'s1': true, 's2': false});
    expect(store.attendance.containsKey('gX|2026-01-01'), isFalse);
    final sd2 = await client.student(s.portalCode);
    expect((sd2!['marks'] as List).length, 1);

    // lesson topic, homework and grades from the teacher app
    await client.sendMarks(t.portalCode, {key: {'s1': true, 's2': false}},
        lessons: {key: Lesson(topic: 'Alifbo', homework: '5-mashq', grades: {'s1': 5, 's2': 3})});
    store.notices.add(Notice(id: 'n1', title: 'Imtihon'));
    store.notices.add(Notice(id: 'n2', title: 'Ustozlar yig\'ilishi', to: 'teachers'));
    await pub.run(url, 'tok');
    expect(store.lessons[key]!.grades, {'s1': 5, 's2': 3});
    final sd3 = await client.student(s.portalCode);
    final j = (sd3!['journal'] as List).first as Map;
    expect(j['topic'], 'Alifbo');
    expect(j['hw'], '5-mashq');
    expect(j['grade'], 5); // own grade only
    expect(sd3.toString().contains("'s2'"), isFalse);
    expect([for (final n in sd3['notices'] as List) n['title']], ['Imtihon']);
    final td2 = await client.teacher(t.portalCode);
    expect((td2!['notices'] as List).length, 2);
    expect((td2['lessons'] as Map)[key]['t'], 'Alifbo');
    // clearing the lesson in the teacher app removes it
    await client.sendMarks(t.portalCode, {key: {'s1': true, 's2': false}}, lessons: {key: Lesson()});
    await pub.run(url, 'tok');
    expect(store.lessons.containsKey(key), isFalse);
    expect(store.attendance[key], {'s1': true, 's2': false});

    // removing the code deletes the document
    final old = s.portalCode;
    s.portalCode = '';
    await pub.run(url, 'tok');
    expect(await client.student(old), isNull);
  });
}
