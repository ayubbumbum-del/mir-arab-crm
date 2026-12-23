import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'data.dart';
import 'features.dart';
import 'main.dart' show store;
import 'theme.dart';
import 'mobile.dart';
import 'portal.dart';
import 'screens.dart';

// ===================================================== phone home header

class HomeHero extends StatelessWidget {
  final ValueChanged<String> onOpen;
  const HomeHero({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = monthKey(now);
    final h = now.hour;
    final greet = h < 12 ? 'Xayrli tong' : (h < 18 ? 'Xayrli kun' : 'Xayrli kech');
    final todayIncome = store.payments.where((p) => dayKey(p.date) == dayKey(now)).fold(0, (a, p) => a + p.amount);
    final income = store.incomeIn(month);
    final expected = store.groups.where((g) => !g.archived).fold(0, (a, g) => a + store.expectedFor(g, month));
    final ratio = expected == 0 ? 0.0 : (income / expected).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF12957A), brand, brandDeep],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(children: [
        Positioned(
          right: -6,
          top: -14,
          child: Text('ع', style: TextStyle(fontSize: 110, color: Colors.white.withValues(alpha: 0.08), height: 1)),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$greet!', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
          Text('${uzWeekdays[now.weekday - 1]}, ${now.day} ${uzMonths[now.month - 1].toLowerCase()}',
              style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _num('Bugun tushum', money(todayIncome))),
            Container(width: 1, height: 36, color: Colors.white24),
            const SizedBox(width: 14),
            Expanded(child: _num('${uzMonths[now.month - 1]} tushum', money(income))),
          ]),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation(brandGold),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            expected == 0
                ? "Guruh narxlarini kiriting, shunda oylik reja ko'rinadi"
                : "Oylik reja: ${money(expected)} • ${(ratio * 100).round()}% yig'ildi",
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ]),
      ]),
    );
  }

  Widget _num(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
        ),
      ]);
}

/// Small square stat for the phone home page.
class MiniStat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const MiniStat({super.key, required this.label, required this.value, required this.icon, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

// ===================================================== birthdays

class BirthdaysCard extends StatelessWidget {
  const BirthdaysCard({super.key});

  @override
  Widget build(BuildContext context) {
    final list = store.birthdays(days: 7);
    if (list.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.cake, color: Color(0xFFE91E63)),
            const SizedBox(width: 8),
            Text("Tug'ilgan kunlar", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          for (final (s, left) in list.take(6))
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: CircleAvatar(
                backgroundColor: left == 0 ? const Color(0xFFFCE4EC) : null,
                child: Text(left == 0 ? '🎉' : '$left', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text([
                left == 0 ? 'Bugun!' : (left == 1 ? 'Ertaga' : '$left kundan keyin'),
                if (store.ageOf(s) != null) '${store.ageOf(s)! + (left == 0 ? 0 : 1)} yosh',
              ].join('  •  ')),
              trailing: s.phone.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Tabriklash (SMS)',
                      icon: const Icon(Icons.sms_outlined),
                      onPressed: () => smsPhone(context, s.phone,
                          "Assalomu alaykum, ${s.name.split(' ').skip(1).firstOrNull ?? s.name}! Tug'ilgan kuningiz muborak bo'lsin! ${store.centerName}"),
                    ),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StudentDetailPage(s.id))),
            ),
        ]),
      ),
    );
  }
}

// ===================================================== payment receipt

pw.Font? _f, _fb;

Future<Uint8List> buildReceiptPdf(Payment p) async {
  _f ??= pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
  _fb ??= pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'));
  final s = store.student(p.studentId);
  final g = store.group(p.groupId);
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: _f, bold: _fb));
  pw.Widget row(String a, String b, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(a, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.SizedBox(width: 8),
          pw.Flexible(
            child: pw.Text(b,
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(fontSize: bold ? 13 : 10, fontWeight: bold ? pw.FontWeight.bold : null)),
          ),
        ]),
      );
  final bal = s == null ? 0 : store.balance(s);
  doc.addPage(pw.Page(
    pageFormat: const PdfPageFormat(80 * PdfPageFormat.mm, 150 * PdfPageFormat.mm, marginAll: 6 * PdfPageFormat.mm),
    build: (c) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Text(store.centerName, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      pw.Text("To'lov cheki", textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 10)),
      pw.Divider(),
      row('Chek №', p.id.toUpperCase().substring(0, p.id.length.clamp(0, 8))),
      row('Sana', '${fmtDate(p.date)} ${p.date.hour.toString().padLeft(2, '0')}:${p.date.minute.toString().padLeft(2, '0')}'),
      row("O'quvchi", s?.name ?? '—'),
      if (g != null) row('Guruh', g.name),
      row("To'lov turi", p.method),
      if (p.note.isNotEmpty) row('Izoh', p.note),
      pw.Divider(),
      row('Summa', money(p.amount), bold: true),
      row('Balans', bal >= 0 ? '+${money(bal)}' : '-${money(-bal)}'),
      pw.Divider(),
      pw.SizedBox(height: 14),
      pw.Text('Qabul qildi: ______________', style: const pw.TextStyle(fontSize: 10)),
      pw.SizedBox(height: 10),
      pw.Text('Rahmat!', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
    ]),
  ));
  return doc.save();
}

Future<void> showReceipt(BuildContext context, Payment p, {bool share = false}) async {
  try {
    final bytes = await buildReceiptPdf(p);
    final name = 'chek_${(store.student(p.studentId)?.name ?? 'tolov').split(' ').first}_${dayKey(p.date)}.pdf';
    if (share) {
      await Printing.sharePdf(bytes: bytes, filename: name);
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
    }
  } catch (e) {
    if (context.mounted) toast(context, 'Xato: $e');
  }
}

// ===================================================== reports

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  String month = monthKey(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final groups = store.groups.where((g) => !g.archived).toList()..sort((a, b) => a.name.compareTo(b.name));
    final income = store.incomeIn(month);
    final expense = store.expenseIn(month);
    final newStudents = store.students.where((s) => monthKey(s.createdAt) == month).length;
    final left = store.students.where((s) => s.enrollments.any((e) => e.end == month)).length;
    final att = store.attendanceStat(month: month);
    final byMethod = <String, int>{};
    for (final p in store.payments.where((p) => monthKey(p.date) == month)) {
      byMethod[p.method] = (byMethod[p.method] ?? 0) + p.amount;
    }
    final byCourse = <String, int>{};
    for (final p in store.payments.where((p) => monthKey(p.date) == month)) {
      final c = store.group(p.groupId)?.course ?? '';
      final k = c.isEmpty ? 'Boshqa' : c;
      byCourse[k] = (byCourse[k] ?? 0) + p.amount;
    }
    final title = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    final hint = Theme.of(context).hintColor;

    final rows = [
      for (final g in groups)
        (
          g,
          store.studentsOf(g.id).length,
          store.expectedFor(g, month),
          store.payments.where((p) => p.groupId == g.id && monthKey(p.date) == month).fold(0, (a, p) => a + p.amount),
          store.attendanceStat(groupId: g.id, month: month).percent,
        ),
    ];

    return PageBody(
      title: 'Hisobot',
      actions: [
        MonthSwitcher(month: month, onChanged: (m) => setState(() => month = m)),
        IconButton(
          tooltip: 'Excelga eksport',
          icon: const Icon(Icons.file_download_outlined),
          onPressed: () => exportCsv(context, 'hisobot_$month', [
            'Guruh',
            "O'quvchilar",
            'Kutilgan',
            "To'langan",
            'Qolgan',
            'Davomat %',
          ], [
            for (final r in rows) [r.$1.name, r.$2, r.$3, r.$4, (r.$3 - r.$4).clamp(0, 1 << 40), r.$5 < 0 ? '' : r.$5],
          ]),
        ),
      ],
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        GridView.count(
          crossAxisCount: MediaQuery.sizeOf(context).width < 600 ? 2 : 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            MiniStat(label: 'Tushum', value: money(income), icon: Icons.trending_up, color: Colors.green.shade700),
            MiniStat(label: 'Xarajat', value: money(expense), icon: Icons.trending_down, color: Colors.orange.shade800),
            MiniStat(label: 'Foyda', value: money(income - expense), icon: Icons.account_balance_wallet, color: brand),
            MiniStat(
                label: 'Davomat',
                value: att.percent < 0 ? '—' : '${att.percent}%',
                icon: Icons.fact_check,
                color: Colors.indigo),
            MiniStat(label: "Yangi o'quvchi", value: '$newStudents', icon: Icons.person_add, color: Colors.teal),
            MiniStat(label: 'Ketganlar', value: '$left', icon: Icons.person_remove, color: Colors.red.shade700),
          ],
        ),
        const SizedBox(height: 16),
        Text("Guruhlar bo'yicha", style: title),
        const SizedBox(height: 6),
        for (final r in rows)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(r.$1.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text("${r.$2} o'quvchi", style: TextStyle(color: hint, fontSize: 12)),
                ]),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: r.$3 == 0 ? 0 : (r.$4 / r.$3).clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: Colors.grey.withValues(alpha: 0.15),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(spacing: 14, runSpacing: 2, children: [
                  Text("To'landi: ${money(r.$4)}", style: const TextStyle(fontSize: 12)),
                  Text('Kutilgan: ${r.$3 == 0 ? "narx yo'q" : money(r.$3)}', style: TextStyle(fontSize: 12, color: hint)),
                  Text('Davomat: ${r.$5 < 0 ? '—' : '${r.$5}%'}', style: TextStyle(fontSize: 12, color: hint)),
                ]),
              ]),
            ),
          ),
        if (byCourse.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text("Fanlar bo'yicha tushum", style: title),
          _bars(context, byCourse),
        ],
        if (byMethod.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text("To'lov turlari", style: title),
          _bars(context, byMethod),
        ],
      ]),
    );
  }

  Widget _bars(BuildContext context, Map<String, int> m) {
    final total = m.values.fold(0, (a, b) => a + b);
    final list = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    const colors = [brand, brandGold, Colors.indigo, Colors.teal, Colors.deepOrange, Colors.purple];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          for (var i = 0; i < list.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(width: 90, child: Text(list[i].key, overflow: TextOverflow.ellipsis)),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0 : list[i].value / total,
                      minHeight: 10,
                      backgroundColor: Colors.grey.withValues(alpha: 0.12),
                      valueColor: AlwaysStoppedAnimation(colors[i % colors.length]),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                    width: 110,
                    child: Text(money(list[i].value),
                        textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
              ]),
            ),
        ]),
      ),
    );
  }
}

// ===================================================== quick actions

class QuickActions extends StatelessWidget {
  final ValueChanged<String> onOpen;
  const QuickActions({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.fact_check, 'Davomat', 'Davomat', const Color(0xFF0B6E5F)),
      (Icons.person_add_alt_1, "Yangi o'quvchi", '+student', const Color(0xFF3949AB)),
      (Icons.add_card, "To'lov", '+payment', const Color(0xFF2E7D32)),
      (Icons.insights, 'Hisobot', 'Hisobot', const Color(0xFFB7791F)),
    ];
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(children: [
          for (final a in items)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => switch (a.$3) {
                  '+student' => editStudent(context, null),
                  '+payment' => addPayment(context),
                  _ => onOpen(a.$3),
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(color: a.$4.withValues(alpha: 0.12), shape: BoxShape.circle),
                      child: Icon(a.$1, color: a.$4, size: 24),
                    ),
                    const SizedBox(height: 6),
                    Text(a.$2,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

// ===================================================== square group tiles

Color courseColor(String course) {
  const colors = [
    Color(0xFF0B6E5F), Color(0xFF3949AB), Color(0xFFB7791F), Color(0xFF8E24AA),
    Color(0xFF00838F), Color(0xFFD84315), Color(0xFF2E7D32), Color(0xFFAD1457),
  ];
  final c = course.toLowerCase();
  if (c.contains('arab')) return colors[0];
  if (c.contains('tarix')) return colors[1];
  if (c.contains('ona')) return colors[2];
  return colors[c.codeUnits.fold(0, (a, b) => a + b) % colors.length];
}

/// Grid of square tiles: 2 per row on phones, more on wide screens.
class TileGrid extends StatelessWidget {
  final List<Widget> children;
  const TileGrid({super.key, required this.children});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (c, box) => GridView.count(
          crossAxisCount: (box.maxWidth / 200).floor().clamp(2, 8),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1,
          children: children,
        ),
      );
}

class GroupTile extends StatelessWidget {
  final Group g;
  final List<String> lines;
  final String? badge;
  final Color? badgeColor;
  final VoidCallback onTap;
  final Widget? corner;
  const GroupTile(this.g,
      {super.key, required this.lines, required this.onTap, this.badge, this.badgeColor, this.corner});

  @override
  Widget build(BuildContext context) {
    final c = courseColor(g.course.isEmpty ? g.name : g.course);
    final num = RegExp(r'\d+').firstMatch(g.name)?.group(0);
    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      color: Theme.of(context).cardTheme.color,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.withValues(alpha: 0.25)),
            gradient: LinearGradient(
              colors: [c.withValues(alpha: 0.16), c.withValues(alpha: 0.03)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(13)),
                  child: num != null
                      ? Text(num, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800))
                      : const Icon(Icons.groups, color: Colors.white),
                ),
                const Spacer(),
                ?corner,
              ]),
              const Spacer(),
              Text(g.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.15)),
              const SizedBox(height: 3),
              for (final l in lines.where((l) => l.isNotEmpty).take(2))
                Text(l,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
              if (badge != null) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      color: (badgeColor ?? c).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                  child: Text(badge!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: badgeColor ?? c)),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

// ===================================================== student / teacher app codes

String appCodeMessage(String name, String code, {required bool teacher}) =>
    "Assalomu alaykum, $name! ${store.centerName} ${teacher ? "\"Mir Arab Ustoz\"" : "\"Mir Arab O'quvchi\""} "
    "ilovasi uchun shaxsiy kodingiz: ${prettyCode(code)}. Kodni hech kimga bermang.";

Future<void> showAppCode(BuildContext context, {Student? student, Teacher? teacher}) async {
  final isT = teacher != null;
  String get() => isT ? teacher.portalCode : student!.portalCode;
  Future<void> set(String c) async {
    if (isT) {
      teacher.portalCode = c;
    } else {
      student!.portalCode = c;
    }
    await store.save();
  }

  if (get().isEmpty) await set(newPortalCode());
  if (!context.mounted) return;
  final name = isT ? teacher.name : student!.name;
  final phone = isT ? teacher.phone : (student!.phone.isNotEmpty ? student.phone : student.parentPhone);
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final code = get();
        final msg = appCodeMessage(name.split(' ').take(2).join(' '), code, teacher: isT);
        return AlertDialog(
          title: Text(isT ? 'Ustoz ilovasi kodi' : "O'quvchi ilovasi kodi"),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(gradient: headerGradient, borderRadius: BorderRadius.circular(16)),
              child: SelectableText(prettyCode(code),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: brandGold, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 3)),
            ),
            const SizedBox(height: 10),
            Text(
              isT
                  ? "Bu kod bilan ustoz o'z guruhlarini ko'radi va davomat qiladi. Davomat sizning ilovangizga o'zi keladi."
                  : "Bu kod bilan o'quvchi faqat o'z to'lovlari, guruhlari va davomatini ko'radi.",
              style: TextStyle(color: Theme.of(c).hintColor, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: msg));
                  toast(c, 'Nusxa olindi');
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Nusxa'),
              ),
              if (phone.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => smsPhone(c, phone, msg),
                  icon: const Icon(Icons.sms_outlined, size: 18),
                  label: const Text('SMS'),
                ),
              OutlinedButton.icon(
                onPressed: () => launchShare(c, msg),
                icon: const Icon(Icons.send, size: 18),
                label: const Text('Telegram'),
              ),
            ]),
          ]),
          actions: [
            TextButton(
              onPressed: () async {
                if (!await confirm(c, "Eski kod ishlamay qoladi. Yangi kod yaratilsinmi?")) return;
                await set(newPortalCode());
                setState(() {});
              },
              child: const Text('Yangi kod'),
            ),
            TextButton(
              onPressed: () async {
                if (!await confirm(c, "Kod o'chirilsinmi? Ilovaga kira olmay qoladi.")) return;
                await set('');
                if (c.mounted) Navigator.pop(c);
              },
              child: const Text("O'chirish", style: TextStyle(color: Colors.red)),
            ),
            FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Tayyor')),
          ],
        );
      },
    ),
  );
}

/// Settings card: about the two apps, bulk codes, rules check.
class AppsCard extends StatefulWidget {
  final String dbUrl;
  const AppsCard({super.key, required this.dbUrl});
  @override
  State<AppsCard> createState() => _AppsCardState();
}

class _AppsCardState extends State<AppsCard> {
  String? rulesState; // null = not checked, 'ok', 'no', 'err'

  Future<void> _check() async {
    setState(() => rulesState = '...');
    try {
      final r = await PortalClient(widget.dbUrl).student('ZZZZZZZZZZ');
      rulesState = r == null ? 'ok' : 'ok';
    } catch (e) {
      rulesState = '$e'.contains('sozlanmagan') ? 'no' : 'err';
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final sCodes = store.students.where((s) => s.portalCode.isNotEmpty && !s.archived).length;
    final active = store.students.where((s) => !s.archived).length;
    final tCodes = store.teachers.where((t) => t.portalCode.isNotEmpty).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.phone_android, color: brand),
            const SizedBox(width: 8),
            Expanded(
              child: Text("O'quvchi va ustoz ilovalari",
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            "Har bir o'quvchi va ustozga shaxsiy kod bering. O'quvchi faqat o'z ma'lumotini ko'radi, "
            "ustoz o'z guruhlarida davomat qiladi. Ma'lumotlar shu ilova bulutga ulangan va ochiq turganda yangilanadi.",
            style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Text("Kodlar: o'quvchilar $sCodes / $active,  ustozlar $tCodes / ${store.teachers.length}",
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.tonalIcon(
              onPressed: () async {
                var n = 0;
                for (final s in store.students.where((s) => !s.archived && s.portalCode.isEmpty)) {
                  s.portalCode = newPortalCode();
                  n++;
                }
                for (final t in store.teachers.where((t) => t.portalCode.isEmpty)) {
                  t.portalCode = newPortalCode();
                  n++;
                }
                await store.save();
                if (context.mounted) toast(context, '$n ta yangi kod yaratildi');
                setState(() {});
              },
              icon: const Icon(Icons.key),
              label: const Text('Hammaga kod yaratish'),
            ),
            OutlinedButton.icon(
              onPressed: () => exportCsv(context, 'ilova_kodlari', [
                'Kim',
                'Ism',
                'Telefon',
                'Guruh',
                'Kod',
              ], [
                for (final t in store.teachers.where((t) => t.portalCode.isNotEmpty))
                  ['Ustoz', t.name, t.phone, '', prettyCode(t.portalCode)],
                for (final s in store.students.where((s) => s.portalCode.isNotEmpty && !s.archived))
                  [
                    "O'quvchi",
                    s.name,
                    s.phone,
                    s.enrollments.where((e) => e.end == null).map((e) => store.group(e.groupId)?.name ?? '').join(', '),
                    prettyCode(s.portalCode),
                  ],
              ]),
              icon: const Icon(Icons.file_download_outlined),
              label: const Text("Kodlar ro'yxati (Excel)"),
            ),
          ]),
          const Divider(height: 26),
          Row(children: [
            Expanded(
              child: Text(
                switch (rulesState) {
                  null => 'Bulut ruxsatlari tekshirilmagan',
                  '...' => 'Tekshirilmoqda...',
                  'ok' => '✓ Bulut ilovalar uchun sozlangan',
                  'no' => '✗ Bulut ruxsatlari hali qo\'yilmagan (pastdagi tugma)',
                  _ => "Tekshirib bo'lmadi (internet?)",
                },
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: rulesState == 'ok' ? Colors.green.shade700 : (rulesState == 'no' ? Colors.red.shade700 : null)),
              ),
            ),
            TextButton(onPressed: _check, child: const Text('Tekshirish')),
          ]),
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(const ClipboardData(text: portalRules));
              toast(context, "Ruxsatlar matni nusxalandi: Firebase → Realtime Database → Rules ga qo'ying");
            },
            icon: const Icon(Icons.rule),
            label: const Text('Firebase ruxsatlari matnini nusxalash'),
          ),
        ]),
      ),
    );
  }
}
