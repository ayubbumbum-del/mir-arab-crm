import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'main.dart' show store, brand, brandGold;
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

String _groupsOf(Student s) => s.enrollments
    .where((e) => e.end == null)
    .map((e) => store.group(e.groupId)?.name)
    .whereType<String>()
    .join(', ');

Future<void> exportStudents(BuildContext context) => exportCsv(
      context,
      'oquvchilar',
      ['Ism', 'Telefon', 'Ota-ona telefoni', 'Guruhlar', "Qo'shilgan", 'Hisoblangan', "To'langan", 'Balans', 'Holat'],
      [
        for (final s in [...store.students]..sort((a, b) => a.name.compareTo(b.name)))
          [
            s.name, s.phone, s.parentPhone, _groupsOf(s), fmtDate(s.createdAt), store.charged(s), store.paid(s),
            store.balance(s), s.archived ? 'Arxiv' : 'Faol',
          ],
      ],
    );

Future<void> exportPayments(BuildContext context, String month) => exportCsv(
      context,
      "tolovlar_$month",
      ['Sana', "O'quvchi", 'Guruh', 'Summa', 'Usul', 'Izoh'],
      [
        for (final p in store.payments.where((p) => monthKey(p.date) == month).toList()
          ..sort((a, b) => a.date.compareTo(b.date)))
          [
            fmtDate(p.date), store.student(p.studentId)?.name ?? '', store.group(p.groupId)?.name ?? '', p.amount,
            p.method, p.note,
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
  const StatCard({super.key, required this.label, required this.value, required this.icon, required this.colors, this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 240,
        height: 112,
        child: Material(
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: InkWell(
              onTap: onTap,
              child: Stack(children: [
                Positioned(right: -14, bottom: -18, child: Icon(icon, size: 96, color: Colors.white.withValues(alpha: 0.15))),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(icon, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600))),
                    ]),
                    const Spacer(),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(value,
                          style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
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
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Tushum va xarajat (6 oy)', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const Spacer(),
            _legend(brand, 'Tushum'),
            const SizedBox(width: 12),
            _legend(brandGold, 'Xarajat'),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            height: 175,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < months.length; i++)
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      bar(inc[i], brand),
                      const SizedBox(width: 4),
                      bar(exp[i], brandGold),
                    ]),
                    const SizedBox(height: 6),
                    Text(uzMonths[int.parse(months[i].substring(5)) - 1].substring(0, 3),
                        style: TextStyle(fontSize: 12, color: hint)),
                  ]),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _legend(Color c, String t) => Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 4),
        Text(t, style: const TextStyle(fontSize: 12)),
      ]);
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
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Bugungi darslar (${uzWeekdays[wd - 1]})',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (list.isEmpty)
            Text("Bugun dars yo'q (guruhlarda dars kunlarini belgilang)", style: TextStyle(color: Theme.of(context).hintColor)),
          for (final g in list)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 56,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(color: brand.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                alignment: Alignment.center,
                child: Text(g.time.isEmpty ? '—' : g.time, style: const TextStyle(fontWeight: FontWeight.w700, color: brand)),
              ),
              title: Text(g.name),
              subtitle: Text([store.teacher(g.teacherId)?.name, if (g.room.isNotEmpty) 'Xona: ${g.room}']
                  .whereType<String>()
                  .join('  •  ')),
              trailing: store.attendance.containsKey('${g.id}|$today')
                  ? const Icon(Icons.check_circle, color: Colors.green)
                  : const Icon(Icons.radio_button_unchecked, color: Colors.grey),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AttendancePage(g.id))),
            ),
        ]),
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
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(uzWeekdays[wd - 1],
                style: TextStyle(fontWeight: FontWeight.w800, color: isToday ? brand : null, fontSize: 15)),
            const SizedBox(height: 8),
            if (list.isEmpty) Text('—', style: TextStyle(color: Theme.of(context).hintColor)),
            for (final g in list)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border(left: BorderSide(color: Colors.primaries[g.name.hashCode.abs() % Colors.primaries.length], width: 4)),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(g.time.isEmpty ? 'Vaqt yo\'q' : g.time, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(g.name, style: const TextStyle(fontSize: 13)),
                  Text([store.teacher(g.teacherId)?.name, if (g.room.isNotEmpty) g.room].whereType<String>().join(' • '),
                      style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                ]),
              ),
          ]),
        ),
      );
    }

    return PageBody(
      title: 'Dars jadvali',
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 24), children: [
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var wd = 1; wd <= 7; wd++) Expanded(child: dayColumn(wd)),
          ])
        else
          for (var wd = 1; wd <= 7; wd++) dayColumn(wd),
        if (unscheduled.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text("Dars kunlari belgilanmagan guruhlar: ${unscheduled.map((g) => g.name).join(', ')}",
              style: TextStyle(color: Theme.of(context).hintColor)),
          const Text("Guruhni tahrirlab, dars kunlarini tanlang."),
        ],
      ]),
    );
  }
}

// ===================================================== teacher salaries

class SalaryPage extends StatefulWidget {
  const SalaryPage({super.key});
  @override
  State<SalaryPage> createState() => _SalaryPageState();
}

class _SalaryPageState extends State<SalaryPage> {
  String month = monthKey(DateTime.now());

  Future<void> _pay(Teacher t, int amount) async {
    final ok = await confirm(context, "${t.name} uchun ${monthName(month)} maoshi ${money(amount)} to'landi deb yozilsinmi?\n(Xarajatlarga qo'shiladi)");
    if (!ok) return;
    store.expenses.add(Expense(
      id: newId(),
      title: 'Maosh: ${t.name} (${monthName(month)})',
      category: 'Maosh',
      amount: amount,
      date: DateTime.now(),
      teacherId: t.id,
      forMonth: month,
    ));
    await store.save();
    if (mounted) toast(context, 'Maosh xarajatlarga yozildi');
  }

  @override
  Widget build(BuildContext context) {
    final teachers = [...store.teachers]..sort((a, b) => a.name.compareTo(b.name));
    final total = teachers.fold(0, (a, t) => a + store.salaryFor(t, month));
    final paid = teachers.fold(0, (a, t) => a + store.salaryPaid(t, month));
    return PageBody(
      title: 'Maoshlar',
      actions: [MonthSwitcher(month: month, onChanged: (m) => setState(() => month = m))],
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 24), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(spacing: 24, runSpacing: 8, children: [
              Text('Jami hisoblangan: ${money(total)}', style: const TextStyle(fontWeight: FontWeight.bold)),
              Text("To'langan: ${money(paid)}", style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.bold)),
              Text('Qoldiq: ${money(total - paid)}', style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold)),
            ]),
          ),
        ),
        if (teachers.isEmpty) const Empty("O'qituvchilar yo'q"),
        for (final t in teachers)
          Builder(builder: (context) {
            final salary = store.salaryFor(t, month);
            final got = store.salaryPaid(t, month);
            final rule = t.salaryType == 'fixed'
                ? 'Belgilangan: ${money(t.salaryValue)}/oy'
                : "${t.salaryValue}% × guruhlari to'lovi ${money(store.teacherIncome(t.id, month))}";
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                    backgroundColor: brand.withValues(alpha: 0.12),
                    child: Text(t.name.isEmpty ? '?' : t.name[0], style: const TextStyle(color: brand))),
                title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('$rule\nTo\'langan: ${money(got)}'),
                isThreeLine: true,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(money(salary), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(width: 8),
                  if (got >= salary && salary > 0)
                    const Chip(label: Text("To'landi"), avatar: Icon(Icons.check, size: 16))
                  else
                    FilledButton(
                      onPressed: salary - got > 0 ? () => _pay(t, salary - got) : null,
                      child: const Text("To'lash"),
                    ),
                ]),
              ),
            );
          }),
        const SizedBox(height: 8),
        Text("Maosh turini O'qituvchilar bo'limida o'qituvchini tahrirlab belgilang (foiz yoki belgilangan summa).",
            style: TextStyle(color: Theme.of(context).hintColor)),
      ]),
    );
  }
}
