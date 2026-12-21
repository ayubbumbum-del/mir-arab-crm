import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirarab_crm/data.dart';
import 'package:mirarab_crm/features.dart';

void main() {
  test('import history students csv', () {
    final text = utf8.decode(File('/mnt/project-files/mir-arab-crm/tarix_oquvchilar.csv').readAsBytesSync());
    final store = Store();
    final rows = parseCsv(text);
    final r = importStudentRows(store, rows);
    expect(r.added, 51);
    expect(r.groupsCreated, 4);
    expect(store.groups.map((g) => g.name).toSet(), {'Tarix 1-guruh', 'Tarix 2-guruh', 'Tarix 3-guruh', 'Tarix 4-guruh'});
    expect(store.groups.first.course, 'Tarix');
    expect(store.students.map((s) => s.id).toSet().length, 51);
    final s = store.students.first;
    expect(s.phone, '+998 90 400 42 04');
    expect(s.parentPhone, '+998 94 574 75 80');
    expect(s.birthDate, '01.10.2004');
    expect(s.address, 'Sirdaryo viloyati Guliston shahri');
    expect(store.studentsOf(store.groups[2].id).length, 15);
    final again = importStudentRows(store, rows);
    expect(again.added, 0);
    expect(again.skipped, 51);
  });
  test('import arab + ona tili csv merges people', () {
    final store = Store();
    final tarix = parseCsv(utf8.decode(File('/mnt/project-files/mir-arab-crm/tarix_oquvchilar.csv').readAsBytesSync()));
    importStudentRows(store, tarix);
    final rows = parseCsv(utf8.decode(File('/mnt/project-files/mir-arab-crm/arab_ona_tili_oquvchilar.csv').readAsBytesSync()));
    final r = importStudentRows(store, rows);
    // ignore: avoid_print
    print('added ${r.added} enrolled ${r.enrolled} skipped ${r.skipped} groups ${r.groupsCreated} ${r.skippedNames}');
    expect(r.groupsCreated, 6);
    expect(r.added + r.enrolled + r.skipped, 87);
    final again = importStudentRows(store, rows);
    expect(again.added, 0);
    expect(again.enrolled, 0);
  });
}
