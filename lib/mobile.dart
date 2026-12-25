import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'main.dart' show store;
import 'screens.dart';

// ===================================================== contact buttons

/// Phone number in international form for links: +998901234567.
String intlPhone(String raw) {
  var d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.length == 9) d = '998$d';
  return d.isEmpty ? '' : '+$d';
}

Future<void> _open(BuildContext context, Uri uri) async {
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) toast(context, "Ochib bo'lmadi");
  } catch (_) {
    if (context.mounted) toast(context, "Ochib bo'lmadi");
  }
}

Future<void> callPhone(BuildContext context, String phone) => _open(context, Uri.parse('tel:${intlPhone(phone)}'));
Future<void> smsPhone(BuildContext context, String phone, [String text = '']) =>
    _open(context, Uri.parse('sms:${intlPhone(phone)}${text.isEmpty ? '' : '?body=${Uri.encodeComponent(text)}'}'));
/// SMS to several numbers at once ("+998..,+998..").
Future<void> smsMany(BuildContext context, String numbers, String text) =>
    _open(context, Uri.parse('sms:$numbers?body=${Uri.encodeComponent(text)}'));
Future<void> telegramPhone(BuildContext context, String phone) =>
    _open(context, Uri.parse('https://t.me/${intlPhone(phone)}'));

/// Row of round buttons: call, SMS, Telegram, copy.
class ContactButtons extends StatelessWidget {
  final String phone;
  final String? smsText;
  final bool compact;
  const ContactButtons(this.phone, {super.key, this.smsText, this.compact = false});

  @override
  Widget build(BuildContext context) {
    if (intlPhone(phone).isEmpty) return const SizedBox.shrink();
    Widget b(IconData i, String tip, Color c, VoidCallback f) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: IconButton.filledTonal(
            tooltip: tip,
            visualDensity: compact ? VisualDensity.compact : null,
            style: IconButton.styleFrom(foregroundColor: c),
            onPressed: f,
            icon: Icon(i, size: compact ? 18 : 22),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      b(Icons.call, "Qo'ng'iroq", Colors.green.shade700, () => callPhone(context, phone)),
      b(Icons.sms_outlined, 'SMS', Colors.blue.shade700, () => smsPhone(context, phone, smsText ?? '')),
      b(Icons.send, 'Telegram', const Color(0xFF229ED9), () => telegramPhone(context, phone)),
      if (!compact)
        b(Icons.copy, 'Nusxa olish', Colors.grey.shade700, () {
          Clipboard.setData(ClipboardData(text: phone));
          toast(context, 'Nusxa olindi: $phone');
        }),
    ]);
  }
}

/// Text reminding about a debt, for SMS.
String debtSmsText(Student s) {
  final debt = -store.balance(s);
  return "Assalomu alaykum. ${store.centerName}: ${s.name} uchun to'lov qarzdorligi ${money(debt)}. "
      "Iltimos, to'lovni amalga oshiring. Rahmat.";
}

// ===================================================== weekly journal (like the paper journal)

DateTime weekStart(DateTime d) => DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));

/// Lesson days of the week starting at [monday]: the group's weekdays (Mon–Sat if none set).
List<DateTime> journalDays(Group g, DateTime monday) {
  final wds = g.weekdays.isEmpty ? [1, 2, 3, 4, 5, 6] : (List.of(g.weekdays)..sort());
  return [for (final w in wds) monday.add(Duration(days: w - 1))];
}

String _mark(bool? v) => switch (v) { true => '+', false => 'nb', null => '' };

pw.Font? _font, _bold;

Future<Uint8List> buildJournalPdf(Group g, List<DateTime> weeks, {bool blank = false}) async {
  _font ??= pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
  _bold ??= pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'));
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: _font, bold: _bold));
  final studs = store.studentsOf(g.id)..sort((a, b) => a.name.compareTo(b.name));
  final teacher = store.teacher(g.teacherId)?.name ?? '';
  for (final monday in weeks) {
    final days = journalDays(g, monday);
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(24),
      build: (c) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Text(store.centerName, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text('${g.name} — davomat jurnali', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 13)),
        pw.SizedBox(height: 6),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text("O'qituvchi: ${teacher.isEmpty ? '________________' : teacher}"),
          pw.Text('Hafta: ${fmtDate(days.first)} — ${fmtDate(days.last)}'),
          if (g.time.isNotEmpty) pw.Text('Vaqt: ${g.time}'),
        ]),
        pw.SizedBox(height: 8),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
          cellStyle: const pw.TextStyle(fontSize: 10),
          headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFE0F2EF)),
          cellAlignment: pw.Alignment.center,
          cellAlignments: {1: pw.Alignment.centerLeft},
          columnWidths: {
            0: const pw.FixedColumnWidth(26),
            1: const pw.FlexColumnWidth(5),
            for (var i = 0; i < days.length; i++) i + 2: const pw.FlexColumnWidth(1.2),
            days.length + 2: const pw.FlexColumnWidth(1.3),
          },
          headers: [
            '№',
            "F.I.Sh",
            for (final d in days) '${uzWeekdaysShort[d.weekday - 1]}\n${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}',
            'Kelmadi',
          ],
          data: [
            for (var i = 0; i < studs.length; i++)
              [
                '${i + 1}',
                studs[i].name,
                for (final d in days) blank ? '' : _mark(store.attendance['${g.id}|${dayKey(d)}']?[studs[i].id]),
                blank
                    ? ''
                    : '${days.where((d) => store.attendance['${g.id}|${dayKey(d)}']?[studs[i].id] == false).length}',
              ],
          ],
        ),
        pw.Spacer(),
        pw.Text("+ keldi,  nb — kelmadi.   O'qituvchi imzosi: ______________", style: const pw.TextStyle(fontSize: 9)),
      ]),
    ));
  }
  return doc.save();
}

class WeeklyJournalPage extends StatefulWidget {
  final String groupId;
  const WeeklyJournalPage(this.groupId, {super.key});
  @override
  State<WeeklyJournalPage> createState() => _WeeklyJournalPageState();
}

class _WeeklyJournalPageState extends State<WeeklyJournalPage> {
  DateTime monday = weekStart(DateTime.now());

  Future<void> _toggle(Group g, Student s, DateTime d) async {
    final key = '${g.id}|${dayKey(d)}';
    final m = store.attendance[key] ??= {for (final x in store.studentsOf(g.id)) x.id: true};
    m[s.id] = !(m[s.id] ?? true);
    await store.save();
    setState(() {});
  }

  Future<void> _pdf(Group g, {required bool share, bool blank = false, bool month = false}) async {
    try {
      final weeks = month
          ? [
              for (var w = weekStart(DateTime(monday.year, monday.month, 1));
                  w.isBefore(DateTime(monday.year, monday.month + 1, 1));
                  w = w.add(const Duration(days: 7)))
                w
            ]
          : [monday];
      final bytes = await buildJournalPdf(g, weeks, blank: blank);
      final name = 'davomat_${g.name}_${dayKey(weeks.first)}.pdf'.replaceAll(' ', '_');
      if (share) {
        await Printing.sharePdf(bytes: bytes, filename: name);
      } else {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: name, format: PdfPageFormat.a4.landscape);
      }
    } catch (e) {
      if (mounted) toast(context, 'Xato: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = store.group(widget.groupId);
    if (g == null) return const Scaffold(body: Empty('Guruh topilmadi'));
    final studs = store.studentsOf(g.id)..sort((a, b) => a.name.compareTo(b.name));
    final days = journalDays(g, monday);
    final today = dayKey(DateTime.now());
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('Haftalik jurnal: ${g.name}'), actions: [
        IconButton(tooltip: 'Chop etish', icon: const Icon(Icons.print), onPressed: () => _pdf(g, share: false)),
        PopupMenuButton<String>(
          onSelected: (v) => switch (v) {
            'share' => _pdf(g, share: true),
            'month' => _pdf(g, share: false, month: true),
            'blank' => _pdf(g, share: false, blank: true),
            _ => null,
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'share', child: ListTile(leading: Icon(Icons.share), title: Text('PDF yuborish (Telegram...)'))),
            PopupMenuItem(value: 'month', child: ListTile(leading: Icon(Icons.calendar_month), title: Text('Butun oyni chop etish'))),
            PopupMenuItem(value: 'blank', child: ListTile(leading: Icon(Icons.grid_on), title: Text("Bo'sh jurnal (qog'oz uchun)"))),
          ],
        ),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(children: [
            IconButton(
                onPressed: () => setState(() => monday = monday.subtract(const Duration(days: 7))),
                icon: const Icon(Icons.chevron_left)),
            Expanded(
              child: Column(children: [
                Text('${fmtDate(monday)} — ${fmtDate(monday.add(const Duration(days: 5)))}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text("O'qituvchi: ${store.teacher(g.teacherId)?.name ?? '—'}",
                    style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)),
              ]),
            ),
            IconButton(
                onPressed: () => setState(() => monday = monday.add(const Duration(days: 7))),
                icon: const Icon(Icons.chevron_right)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text("Katakni bosing: + keldi / nb kelmadi", style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)),
        ),
        Expanded(
          child: studs.isEmpty
              ? const Empty("Guruhda o'quvchi yo'q")
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columnSpacing: 4,
                      horizontalMargin: 6,
                      headingRowHeight: 48,
                      dataRowMinHeight: 40,
                      dataRowMaxHeight: 44,
                      columns: [
                        const DataColumn(label: Text('№')),
                        const DataColumn(label: Text('F.I.Sh')),
                        for (final d in days)
                          DataColumn(
                            label: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                              decoration: BoxDecoration(
                                  color: dayKey(d) == today ? scheme.primaryContainer : null,
                                  borderRadius: BorderRadius.circular(8)),
                              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                Text(uzWeekdaysShort[d.weekday - 1], style: const TextStyle(fontWeight: FontWeight.bold)),
                                Text('${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}',
                                    style: const TextStyle(fontSize: 11)),
                              ]),
                            ),
                          ),
                      ],
                      rows: [
                        for (var i = 0; i < studs.length; i++)
                          DataRow(cells: [
                            DataCell(Text('${i + 1}')),
                            DataCell(ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width < 600 ? 120 : 220),
                                child: Text(studs[i].name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)))),
                            for (final d in days)
                              DataCell(
                                Center(child: _cell(store.attendance['${g.id}|${dayKey(d)}']?[studs[i].id])),
                                onTap: () => _toggle(g, studs[i], d),
                              ),
                          ]),
                      ],
                    ),
                  ),
                ),
        ),
      ]),
    );
  }

  Widget _cell(bool? v) => Container(
        width: 32,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: switch (v) {
            true => Colors.green.withValues(alpha: 0.15),
            false => Colors.red.withValues(alpha: 0.15),
            null => Colors.grey.withValues(alpha: 0.08),
          },
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(_mark(v),
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: v == false ? Colors.red.shade700 : Colors.green.shade700)),
      );
}

// ===================================================== "more" sheet for the phone bottom bar

class MoreItem {
  final String label;
  final IconData icon;
  final String? badge;
  const MoreItem(this.label, this.icon, {this.badge});
}

Future<String?> showMoreSheet(BuildContext context, List<MoreItem> items, {List<Widget> footer = const []}) =>
    showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.25,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final it in items)
                  Material(
                    color: Theme.of(c).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.pop(c, it.label),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Badge(
                          isLabelVisible: it.badge != null,
                          label: Text(it.badge ?? ''),
                          child: Icon(it.icon, size: 28, color: Theme.of(c).colorScheme.primary),
                        ),
                        const SizedBox(height: 6),
                        Text(it.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
                      ]),
                    ),
                  ),
              ],
            ),
            if (footer.isNotEmpty) ...[const SizedBox(height: 8), Row(children: footer)],
          ]),
        ),
      ),
    );

/// Opens Telegram's share screen with [text] (the user picks the chat).
Future<void> launchShare(BuildContext context, String text) =>
    _open(context, Uri.parse('https://t.me/share/url?url=${Uri.encodeComponent(' ')}&text=${Uri.encodeComponent(text)}'));
