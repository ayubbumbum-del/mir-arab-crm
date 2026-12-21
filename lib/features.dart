import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'main.dart' show store, brand, brandGold;
import 'mobile.dart';
import 'screens.dart';

// ===================================================== CSV export (opens in Excel)

String _csvCell(Object? v) {
  final s = '${v ?? ''}';
  return (s.contains(';') || s.contains('"') || s.contains('\n')) ? '"${s.replaceAll('"', '""')}"' : s;
}

Future<void> exportCsv(BuildContext context, String fileName, List<String> header, List<List<Object?>> rows) async {
  // Semicolon separator + UTF-8 BOM: Excel in Uzbek/Russian locales opens it directly with correct letters.
  final text = [header, ...rows].map((r) => r.map(_csvCell).join(';')).join('\r\n');
  final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(text)]);
  try {
    final uri = await FilePicker.saveFile(fileName: '$fileName.csv', bytes: bytes, mimeType: 'text/csv');
    if (uri != null && context.mounted) toast(context, 'Excel fayl saqlandi');
  } catch (e) {
    if (context.mounted) toast(context, 'Xato: $e');
  }
}

String _groupsOf(Student s) =>
    s.enrollments.where((e) => e.end == null).map((e) => store.group(e.groupId)?.name).whereType<String>().join(', ');

Future<void> exportStudents(BuildContext context) => exportCsv(
  context,
  'oquvchilar',
  ['Ism', 'Telefon', 'Ota-ona telefoni', 'Guruhlar', "Qo'shilgan", 'Hisoblangan', "To'langan", 'Balans', 'Holat'],
  [
    for (final s in [...store.students]..sort((a, b) => a.name.compareTo(b.name)))
      [
        s.name,
        s.phone,
        s.parentPhone,
        _groupsOf(s),
        fmtDate(s.createdAt),
        store.charged(s),
        store.paid(s),
        store.balance(s),
        s.archived ? 'Arxiv' : 'Faol',
      ],
  ],
);

Future<void> exportPayments(BuildContext context, String month) => exportCsv(
  context,
  "tolovlar_$month",
  ['Sana', "O'quvchi", 'Guruh', 'Summa', 'Usul', 'Izoh'],
  [
    for (final p
        in store.payments.where((p) => monthKey(p.date) == month).toList()..sort((a, b) => a.date.compareTo(b.date)))
      [
        fmtDate(p.date),
        store.student(p.studentId)?.name ?? '',
        store.group(p.groupId)?.name ?? '',
        p.amount,
        p.method,
        p.note,
      ],
  ],
);

Future<void> exportDebtors(BuildContext context) => exportCsv(
  context,
  'qarzdorlar',
  ['Ism', 'Telefon', 'Ota-ona telefoni', 'Guruhlar', 'Qarz'],
  [
    for (final s in store.debtors) [s.name, s.phone, s.parentPhone, _groupsOf(s), -store.balance(s)],
  ],
);

// ===================================================== dashboard pieces

class StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback? onTap;
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.colors,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    // phones: two cards per row
    final phone = w < 600;
    return SizedBox(
      width: phone ? (w - 32 - 12) / 2 : 240,
      height: phone ? 96 : 112,
      child: Material(
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                Positioned(
                  right: -14,
                  bottom: -18,
                  child: Icon(icon, size: 96, color: Colors.white.withValues(alpha: 0.15)),
                ),
                Padding(
                  padding: EdgeInsets.all(phone ? 12 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icon, color: Colors.white, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          value,
                          style: TextStyle(color: Colors.white, fontSize: phone ? 22 : 26, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bar chart of income and expenses for the last 6 months.
class IncomeChart extends StatelessWidget {
  const IncomeChart({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months = [for (var i = 5; i >= 0; i--) monthKey(DateTime(now.year, now.month - i))];
    final inc = [for (final m in months) store.incomeIn(m)];
    final exp = [for (final m in months) store.expenseIn(m)];
    final maxV = [...inc, ...exp, 1].reduce((a, b) => a > b ? a : b);
    final hint = Theme.of(context).hintColor;

    Widget bar(int v, Color c) => Tooltip(
      message: money(v),
      child: Container(
        width: 14,
        height: 140 * v / maxV + 2,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(5)),
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Tushum va xarajat (6 oy)',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [_legend(brand, 'Tushum'), const SizedBox(width: 12), _legend(brandGold, 'Xarajat')],
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 175,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < months.length; i++)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [bar(inc[i], brand), const SizedBox(width: 4), bar(exp[i], brandGold)],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            uzMonths[int.parse(months[i].substring(5)) - 1].substring(0, 3),
                            style: TextStyle(fontSize: 12, color: hint),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(Color c, String t) => Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 4),
      Text(t, style: const TextStyle(fontSize: 12)),
    ],
  );
}

/// Today's classes, from the weekly schedule.
class TodayClasses extends StatelessWidget {
  const TodayClasses({super.key});
  @override
  Widget build(BuildContext context) {
    final wd = DateTime.now().weekday;
    final today = dayKey(DateTime.now());
    final list = store.groups.where((g) => !g.archived && g.weekdays.contains(wd)).toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bugungi darslar (${uzWeekdays[wd - 1]})',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (list.isEmpty)
              Text(
                "Bugun dars yo'q (guruhlarda dars kunlarini belgilang)",
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
            for (final g in list)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 56,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: brand.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    g.time.isEmpty ? '—' : g.time,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: brand),
                  ),
                ),
                title: Text(g.name),
                subtitle: Text(
                  [
                    store.teacher(g.teacherId)?.name,
                    if (g.room.isNotEmpty) 'Xona: ${g.room}',
                  ].whereType<String>().join('  •  '),
                ),
                trailing: store.attendance.containsKey('${g.id}|$today')
                    ? const Icon(Icons.check_circle, color: Colors.green)
                    : const Icon(Icons.radio_button_unchecked, color: Colors.grey),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AttendancePage(g.id))),
              ),
          ],
        ),
      ),
    );
  }
}

// ===================================================== weekly schedule

class SchedulePage extends StatelessWidget {
  const SchedulePage({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = store.groups.where((g) => !g.archived).toList();
    final unscheduled = groups.where((g) => g.weekdays.isEmpty).toList();
    final todayWd = DateTime.now().weekday;
    final wide = MediaQuery.sizeOf(context).width >= 1100;

    Widget dayColumn(int wd) {
      final list = groups.where((g) => g.weekdays.contains(wd)).toList()..sort((a, b) => a.time.compareTo(b.time));
      final isToday = wd == todayWd;
      return Card(
        color: isToday ? brand.withValues(alpha: 0.08) : null,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                uzWeekdays[wd - 1],
                style: TextStyle(fontWeight: FontWeight.w800, color: isToday ? brand : null, fontSize: 15),
              ),
              const SizedBox(height: 8),
              if (list.isEmpty) Text('—', style: TextStyle(color: Theme.of(context).hintColor)),
              for (final g in list)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border(
                      left: BorderSide(
                        color: Colors.primaries[g.name.hashCode.abs() % Colors.primaries.length],
                        width: 4,
                      ),
                    ),
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.time.isEmpty ? 'Vaqt yo\'q' : g.time, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(g.name, style: const TextStyle(fontSize: 13)),
                      Text(
                        [
                          store.teacher(g.teacherId)?.name,
                          if (g.room.isNotEmpty) g.room,
                        ].whereType<String>().join(' • '),
                        style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return PageBody(
      title: 'Dars jadvali',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        children: [
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (var wd = 1; wd <= 7; wd++) Expanded(child: dayColumn(wd))],
            )
          else
            for (var wd = 1; wd <= 7; wd++) dayColumn(wd),
          if (unscheduled.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              "Dars kunlari belgilanmagan guruhlar: ${unscheduled.map((g) => g.name).join(', ')}",
              style: TextStyle(color: Theme.of(context).hintColor),
            ),
            const Text("Guruhni tahrirlab, dars kunlarini tanlang."),
          ],
        ],
      ),
    );
  }
}

// ===================================================== CSV import

List<List<String>> parseCsv(String text) {
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  final firstLine = text.split('\n').first;
  final sep = ';'.allMatches(firstLine).length >= ','.allMatches(firstLine).length ? ';' : ',';
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == sep) {
      row.add(cell.toString().trim());
      cell.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString().trim());
      cell.clear();
      if (row.any((c) => c.isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  row.add(cell.toString().trim());
  if (row.any((c) => c.isNotEmpty)) rows.add(row);
  return rows;
}

class ImportResult {
  int added = 0, skipped = 0, groupsCreated = 0, enrolled = 0;
  final skippedNames = <String>[];
}

/// Adds students from CSV rows (first row = header).
/// A student who already exists (same name, or same phone and birth date) is not duplicated:
/// they are only added to the row's group, and their empty fields are filled in.
ImportResult importStudentRows(Store store, List<List<String>> rows, {String? startMonth}) {
  final res = ImportResult();
  if (rows.isEmpty) return res;
  String norm(String s) => s.toLowerCase().replaceAll(RegExp("[’‘`ʻʼ']"), "'").replaceAll(RegExp(r'\s+'), ' ').trim();
  String digits(String s) => s.replaceAll(RegExp(r'\D'), '');
  final header = rows.first.map(norm).toList();
  int col(List<String> keys) => header.indexWhere((h) => keys.any((k) => h.contains(k)));
  final cName = col(['ism', 'name', 'f.i.o', 'fio']);
  final cPhone = col(['telefon', 'phone', 'tel']);
  final cPhone2 = header.indexWhere((h) => h.contains("qo'shimcha") || h.contains('ota-ona') || h.contains('parent'));
  final cGroup = col(['guruh', 'group']);
  final cBirth = col(["tug'ilgan", 'birth']);
  final cAddr = col(['manzil', 'address']);
  final cNote = col(['izoh', 'note']);
  if (cName < 0) throw "Faylda 'Ism' ustuni topilmadi";
  String at(List<String> r, int c) => (c >= 0 && c < r.length) ? r[c].trim() : '';
  final month = startMonth ?? monthKey(DateTime.now());
  Student? find(String name, String phone, String birth) {
    final n = norm(name);
    final byName = store.students.where((s) => norm(s.name) == n).firstOrNull;
    if (byName != null) return byName;
    final p = digits(phone);
    if (p.length >= 7 && birth.isNotEmpty) {
      return store.students.where((s) => digits(s.phone) == p && digits(s.birthDate) == digits(birth)).firstOrNull;
    }
    return null;
  }

  for (final r in rows.skip(1)) {
    final name = at(r, cName).replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) continue;
    Group? g;
    final gname = at(r, cGroup);
    if (gname.isNotEmpty) {
      g = store.groups.where((g) => norm(g.name) == norm(gname)).firstOrNull;
      if (g == null) {
        g = Group(id: newId(), name: gname, course: gname.split(RegExp(r'\s+\d')).first);
        store.groups.add(g);
        res.groupsCreated++;
      }
    }
    final phone = at(r, cPhone), birth = at(r, cBirth);
    final old = find(name, phone, birth);
    if (old != null) {
      if (old.phone.isEmpty) old.phone = phone;
      if (old.parentPhone.isEmpty) old.parentPhone = at(r, cPhone2);
      if (old.birthDate.isEmpty) old.birthDate = birth;
      if (old.address.isEmpty) old.address = at(r, cAddr);
      if (old.note.isEmpty) old.note = at(r, cNote);
      if (g != null && !old.enrollments.any((e) => e.groupId == g!.id && e.end == null)) {
        old.enrollments.add(Enrollment(groupId: g.id, start: month));
        old.archived = false;
        res.enrolled++;
      } else {
        res.skipped++;
        res.skippedNames.add(name);
      }
      continue;
    }
    store.students.add(
      Student(
        id: newId(),
        name: name,
        phone: phone,
        parentPhone: at(r, cPhone2),
        birthDate: birth,
        address: at(r, cAddr),
        note: at(r, cNote),
        enrollments: [if (g != null) Enrollment(groupId: g.id, start: month)],
      ),
    );
    res.added++;
  }
  return res;
}

Future<void> importStudentsCsv(BuildContext context) async {
  try {
    final files = await FilePicker.pickFiles(dialogTitle: 'CSV faylni tanlang');
    if (files.isEmpty) return;
    final bytes = await files.first.xFile.readAsBytes();
    String text;
    try {
      text = utf8.decode(bytes);
    } catch (_) {
      text = latin1.decode(bytes);
    }
    final rows = parseCsv(text);
    final res = importStudentRows(store, rows);
    await store.save();
    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Import tugadi'),
        content: Text(
          "Qo'shildi: ${res.added} ta o'quvchi\n"
          "Yangi guruhlar: ${res.groupsCreated} ta\n"
          "Bor o'quvchilar yangi guruhga qo'shildi: ${res.enrolled} ta\n"
          "O'zgarishsiz (allaqachon bor): ${res.skipped} ta"
          "${res.skippedNames.isEmpty ? '' : '\n${res.skippedNames.take(10).join('\n')}'}"
          "${res.groupsCreated > 0 ? "\n\nYangi guruhlarning oylik narxini Guruhlar bo'limida kiriting." : ''}",
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );
  } catch (e) {
    if (context.mounted) toast(context, 'Xato: $e');
  }
}

// ===================================================== attendance hub + monthly journal

class AttendanceHubPage extends StatefulWidget {
  const AttendanceHubPage({super.key});
  @override
  State<AttendanceHubPage> createState() => _AttendanceHubPageState();
}

class _AttendanceHubPageState extends State<AttendanceHubPage> {
  DateTime date = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final wd = date.weekday;
    final dk = dayKey(date);
    final all = store.groups.where((g) => !g.archived).toList()..sort((a, b) => a.time.compareTo(b.time));
    final todays = all.where((g) => g.weekdays.contains(wd)).toList();
    final others = all.where((g) => !g.weekdays.contains(wd)).toList();
    final isToday = dayKey(DateTime.now()) == dk;

    Widget tile(Group g) {
      final m = store.attendance['${g.id}|$dk'];
      final studs = store.studentsOf(g.id).length;
      final absent = m == null ? 0 : m.values.where((v) => !v).length;
      return Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: (m != null ? Colors.green : Colors.grey).withValues(alpha: 0.15),
            child: Icon(m != null ? Icons.check : Icons.schedule, color: m != null ? Colors.green : Colors.grey),
          ),
          title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            [
              if (g.time.isNotEmpty) g.time,
              store.teacher(g.teacherId)?.name ?? '',
              "$studs o'quvchi",
              m == null ? 'Belgilanmagan' : 'Kelmadi: $absent',
            ].where((e) => e.isNotEmpty).join('  •  '),
          ),
          onTap: () =>
              Navigator.push(context, MaterialPageRoute(builder: (_) => AttendancePage(g.id, initialDate: date))),
          trailing: PopupMenuButton<String>(
            tooltip: 'Jurnal',
            icon: const Icon(Icons.table_chart_outlined),
            onSelected: (v) => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => v == 'week' ? WeeklyJournalPage(g.id) : AttendanceJournalPage(g.id)),
            ),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'week', child: Text('Haftalik jurnal (chop etish)')),
              PopupMenuItem(value: 'month', child: Text('Oylik jurnal')),
            ],
          ),
        ),
      );
    }

    return PageBody(
      title: 'Davomat',
      actions: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () => setState(() => date = date.subtract(const Duration(days: 1))),
        ),
        Flexible(
          child: TextButton.icon(
            icon: const Icon(Icons.calendar_month),
            label: Text(
              '${isToday ? 'Bugun, ' : ''}${fmtDate(date)} (${uzWeekdaysShort[wd - 1]})',
              overflow: TextOverflow.ellipsis,
            ),
            onPressed: () async {
              final d = await pickDate(context, date);
              if (d != null) setState(() => date = d);
            },
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () => setState(() => date = date.add(const Duration(days: 1))),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        children: [
          Text(
            'Shu kuni darsi bor guruhlar',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          if (todays.isEmpty)
            Text("Yo'q. (Guruhlarda dars kunlarini belgilang)", style: TextStyle(color: Theme.of(context).hintColor)),
          for (final g in todays) tile(g),
          if (others.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Boshqa guruhlar',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final g in others) tile(g),
          ],
        ],
      ),
    );
  }
}

/// Month grid: students x lesson days, ✓ came / ✗ absent.
class AttendanceJournalPage extends StatefulWidget {
  final String groupId;
  const AttendanceJournalPage(this.groupId, {super.key});
  @override
  State<AttendanceJournalPage> createState() => _AttendanceJournalPageState();
}

class _AttendanceJournalPageState extends State<AttendanceJournalPage> {
  String month = monthKey(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final g = store.group(widget.groupId);
    if (g == null) return const Scaffold(body: Empty('Guruh topilmadi'));
    final studs = store.studentsOf(g.id);
    final y = int.parse(month.substring(0, 4)), m = int.parse(month.substring(5));
    final daysInMonth = DateTime(y, m + 1, 0).day;
    // columns: lesson days of the group, plus any day that has a record
    final cols = <int>[
      for (var d = 1; d <= daysInMonth; d++)
        if (g.weekdays.contains(DateTime(y, m, d).weekday) ||
            store.attendance.containsKey('${g.id}|$month-${d.toString().padLeft(2, '0')}'))
          d,
    ];
    final hint = Theme.of(context).hintColor;
    return Scaffold(
      appBar: AppBar(
        title: Text('Jurnal: ${g.name}'),
        actions: [
          MonthSwitcher(month: month, onChanged: (v) => setState(() => month = v)),
          IconButton(
            tooltip: 'Excelga eksport',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () => exportCsv(
              context,
              'davomat_${g.name}_$month',
              ["O'quvchi", for (final d in cols) '$d', 'Kelmadi'],
              [
                for (final s in studs)
                  [
                    s.name,
                    for (final d in cols)
                      switch (store.attendance['${g.id}|$month-${d.toString().padLeft(2, '0')}']?[s.id]) {
                        true => '+',
                        false => '-',
                        null => '',
                      },
                    store.absences(s.id, month: month, groupId: g.id),
                  ],
              ],
            ),
          ),
        ],
      ),
      body: studs.isEmpty
          ? const Empty("Guruhda o'quvchi yo'q")
          : SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 10,
                  headingRowHeight: 40,
                  dataRowMinHeight: 36,
                  dataRowMaxHeight: 40,
                  columns: [
                    const DataColumn(label: Text("O'quvchi")),
                    for (final d in cols)
                      DataColumn(
                        label: InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => AttendancePage(g.id, initialDate: DateTime(y, m, d))),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('$d', style: const TextStyle(fontWeight: FontWeight.bold)),
                              Text(
                                uzWeekdaysShort[DateTime(y, m, d).weekday - 1],
                                style: TextStyle(fontSize: 10, color: hint),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const DataColumn(label: Text('Kelmadi'), numeric: true),
                  ],
                  rows: [
                    for (final s in studs)
                      DataRow(
                        cells: [
                          DataCell(Text(s.name)),
                          for (final d in cols)
                            DataCell(
                              Center(
                                child:
                                    switch (store.attendance['${g.id}|$month-${d.toString().padLeft(2, '0')}']?[s.id]) {
                                      true => const Icon(Icons.check, color: Colors.green, size: 18),
                                      false => const Icon(Icons.close, color: Colors.red, size: 18),
                                      null => Text('·', style: TextStyle(color: hint)),
                                    },
                              ),
                            ),
                          DataCell(Text('${store.absences(s.id, month: month, groupId: g.id)}')),
                        ],
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
