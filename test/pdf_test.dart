import 'package:flutter_test/flutter_test.dart';
import 'package:mirarab_crm/data.dart';
import 'package:mirarab_crm/main.dart';
import 'package:mirarab_crm/mobile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('weekly journal pdf', () async {
    final g = Group(id: 'g', name: "Ona tili 1-guruh", weekdays: [1, 2, 3, 4, 5, 6]);
    store.groups.add(g);
    store.students.add(Student(id: 's', name: "G'ulomov Ali O'tkir o'g'li", enrollments: [Enrollment(groupId: 'g', start: '2026-12')]));
    final mon = weekStart(DateTime(2026, 12, 16));
    expect(mon, DateTime(2026, 12, 14));
    store.attendance['g|${dayKey(mon)}'] = {'s': false};
    final bytes = await buildJournalPdf(g, [mon, mon.add(const Duration(days: 7))]);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(intlPhone('+998 90 400 42 04'), '+998904004204');
    expect(intlPhone('90 400 42 04'), '+998904004204');
  });
}
