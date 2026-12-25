import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'auth.dart' show session;
import 'data.dart';
import 'extras.dart';
import 'features.dart';
import 'mobile.dart';
import 'main.dart' show store, cloud, brand;
import 'sync.dart' show defaultApiKey, defaultDbUrl;
import 'v3.dart';

// ===================================================== helpers

class PageBody extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  final Widget child;
  final Widget? fab;
  const PageBody({super.key, required this.title, this.actions = const [], required this.child, this.fab});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    return Scaffold(
      floatingActionButton: fab,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide || actions.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(16, wide ? 20 : 4, 16, wide ? 8 : 4),
            child: Row(
              children: [
                if (wide)
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                if (!wide && actions.length < 2) const Spacer(),
                ...actions,
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class SearchBox extends StatelessWidget {
  final ValueChanged<String> onChanged;
  final String hint;
  const SearchBox({super.key, required this.onChanged, this.hint = 'Qidirish...'});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    child: TextField(
      decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: hint),
      onChanged: onChanged,
    ),
  );
}

class Empty extends StatelessWidget {
  final String text;
  const Empty(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).hintColor),
      ),
    ),
  );
}

class BalanceChip extends StatelessWidget {
  final int balance;
  const BalanceChip(this.balance, {super.key});
  @override
  Widget build(BuildContext context) {
    final color = balance < 0 ? Colors.red.shade700 : (balance > 0 ? Colors.green.shade700 : Colors.grey.shade700);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
      child: Text(
        money(balance),
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class MonthSwitcher extends StatelessWidget {
  final String month;
  final ValueChanged<String> onChanged;
  const MonthSwitcher({super.key, required this.month, required this.onChanged});
  String _shift(int d) {
    var y = int.parse(month.substring(0, 4)), m = int.parse(month.substring(5, 7)) + d;
    if (m < 1) {
      m = 12;
      y--;
    } else if (m > 12) {
      m = 1;
      y++;
    }
    return '$y-${m.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => onChanged(_shift(-1))),
      Text(monthName(month), style: const TextStyle(fontWeight: FontWeight.w600)),
      IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => onChanged(_shift(1))),
    ],
  );
}

Future<bool> confirm(BuildContext context, String text) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ha')),
        ],
      ),
    ) ??
    false;

void toast(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

int parseMoney(String s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

final _digits = FilteringTextInputFormatter.digitsOnly;

Future<DateTime?> pickDate(BuildContext context, DateTime initial) =>
    showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2015), lastDate: DateTime(2100));

Future<String?> pickMonth(BuildContext context, String initial) async {
  var m = initial;
  return showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('Oyni tanlang'),
        content: MonthSwitcher(month: m, onChanged: (v) => set(() => m = v)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(c, m), child: const Text('Tanlash')),
        ],
      ),
    ),
  );
}

Future<Student?> pickStudent(BuildContext context) => showDialog<Student>(
  context: context,
  builder: (c) {
    var q = '';
    return StatefulBuilder(
      builder: (c, set) {
        final list =
            store.students
                .where((s) => !s.archived && (s.name.toLowerCase().contains(q) || s.phone.contains(q)))
                .toList()
              ..sort((a, b) => a.name.compareTo(b.name));
        return AlertDialog(
          title: const Text("O'quvchini tanlang"),
          content: SizedBox(
            width: 400,
            height: 420,
            child: Column(
              children: [
                TextField(
                  autofocus: true,
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Ism yoki telefon'),
                  onChanged: (v) => set(() => q = v.toLowerCase()),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    children: [
                      for (final s in list)
                        ListTile(
                          title: Text(s.name),
                          subtitle: Text(s.phone),
                          trailing: BalanceChip(store.balance(s)),
                          onTap: () => Navigator.pop(c, s),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  },
);

// ===================================================== dashboard

class DashboardPage extends StatelessWidget {
  final ValueChanged<String> onOpen;
  const DashboardPage({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final now = monthKey(DateTime.now());
    final active = store.students.where((s) => !s.archived).length;
    final groups = store.groups.where((g) => !g.archived).length;
    final debtors = store.debtors;
    final debtSum = debtors.fold(0, (a, s) => a - store.balance(s));
    final income = store.incomeIn(now);
    final expense = store.expenseIn(now);
    final leads = store.leads.where((l) => l.status != 'Rad etdi').length;
    final recent = [...store.payments]..sort((a, b) => b.date.compareTo(a.date));
    final wide = MediaQuery.sizeOf(context).width >= 1200;
    final h = DateTime.now().hour;
    final greet = h < 12 ? 'Xayrli tong' : (h < 18 ? 'Xayrli kun' : 'Xayrli kech');

    final recentCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  "So'nggi to'lovlar",
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                TextButton(onPressed: () => onOpen("To'lovlar"), child: const Text('Hammasi')),
              ],
            ),
            if (recent.isEmpty) const Empty("Hali to'lovlar yo'q"),
            for (final p in recent.take(6)) PaymentTile(p),
          ],
        ),
      ),
    );

    if (MediaQuery.sizeOf(context).width < 600) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
        children: [
          HomeHero(onOpen: onOpen),
          const SizedBox(height: 14),
          QuickActions(onOpen: onOpen),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.3,
            children: [
              MiniStat(label: "Faol o'quvchilar", value: '$active', icon: Icons.school, color: brand,
                  onTap: () => onOpen("O'quvchilar")),
              MiniStat(label: 'Guruhlar', value: '$groups', icon: Icons.groups, color: Colors.indigo,
                  onTap: () => onOpen('Guruhlar')),
              MiniStat(label: 'Qarzdorlar (${debtors.length})', value: money(debtSum), icon: Icons.warning_amber,
                  color: Colors.red.shade700, onTap: () => onOpen('Qarzdorlar')),
              MiniStat(label: '${uzMonths[DateTime.now().month - 1]} foyda', value: money(income - expense),
                  icon: Icons.account_balance_wallet, color: Colors.teal, onTap: () => onOpen('Hisobot')),
            ],
          ),
          const SizedBox(height: 8),
          const BirthdaysCard(),
          const TodayClasses(),
          const SizedBox(height: 8),
          const IncomeChart(),
          const SizedBox(height: 8),
          recentCard,
        ],
      );
    }

    return PageBody(
      title: '$greet!',
      actions: [
        if (MediaQuery.sizeOf(context).width >= 900)
          FilledButton.icon(
            onPressed: () => addPayment(context),
            icon: const Icon(Icons.add_card),
            label: const Text("To'lov qabul qilish"),
          ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          QuickActions(onOpen: onOpen),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              StatCard(
                label: "Faol o'quvchilar",
                value: '$active',
                icon: Icons.school,
                colors: const [Color(0xFF0B6E5F), Color(0xFF15A085)],
                onTap: () => onOpen("O'quvchilar"),
              ),
              StatCard(
                label: 'Guruhlar',
                value: '$groups',
                icon: Icons.groups,
                colors: const [Color(0xFF3949AB), Color(0xFF5C6BC0)],
                onTap: () => onOpen('Guruhlar'),
              ),
              StatCard(
                label: 'Faol lidlar',
                value: '$leads',
                icon: Icons.person_search,
                colors: const [Color(0xFF7B1FA2), Color(0xFFAB47BC)],
                onTap: () => onOpen('Lidlar'),
              ),
              StatCard(
                label: 'Qarzdorlar (${debtors.length})',
                value: money(debtSum),
                icon: Icons.warning_amber,
                colors: const [Color(0xFFC62828), Color(0xFFEF5350)],
                onTap: () => onOpen('Qarzdorlar'),
              ),
              StatCard(
                label: '${monthName(now)} tushum',
                value: money(income),
                icon: Icons.trending_up,
                colors: const [Color(0xFF2E7D32), Color(0xFF66BB6A)],
                onTap: () => onOpen("To'lovlar"),
              ),
              StatCard(
                label: '${monthName(now)} xarajat',
                value: money(expense),
                icon: Icons.trending_down,
                colors: const [Color(0xFFB7791F), Color(0xFFE0A93B)],
                onTap: () => onOpen('Xarajatlar'),
              ),
              StatCard(
                label: '${monthName(now)} foyda',
                value: money(income - expense),
                icon: Icons.account_balance_wallet,
                colors: const [Color(0xFF00838F), Color(0xFF26C6DA)],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(flex: 3, child: IncomeChart()),
                const SizedBox(width: 12),
                const Expanded(flex: 2, child: TodayClasses()),
              ],
            )
          else ...[
            const IncomeChart(),
            const SizedBox(height: 8),
            const TodayClasses(),
          ],
          const SizedBox(height: 8),
          recentCard,
        ],
      ),
    );
  }
}

// ===================================================== students

class StudentsPage extends StatefulWidget {
  const StudentsPage({super.key});
  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> {
  String q = '';
  String groupFilter = '';
  String mode = 'all'; // all | debt | archive

  @override
  Widget build(BuildContext context) {
    final ql = q.toLowerCase().trim();
    final digits = ql.replaceAll(RegExp(r'\D'), '');
    final list = store.students.where((s) {
      if (s.archived != (mode == 'archive')) return false;
      if (mode == 'debt' && store.balance(s) >= 0) return false;
      if (groupFilter.isNotEmpty && !s.enrollments.any((e) => e.groupId == groupFilter && e.end == null)) return false;
      if (ql.isEmpty) return true;
      if (s.name.toLowerCase().contains(ql)) return true;
      return digits.length >= 3 &&
          (s.phone.replaceAll(RegExp(r'\D'), '').contains(digits) ||
              s.parentPhone.replaceAll(RegExp(r'\D'), '').contains(digits));
    }).toList()..sort((a, b) => a.name.compareTo(b.name));
    final groups = store.groups.where((g) => !g.archived).toList()..sort((a, b) => a.name.compareTo(b.name));

    Widget chip(String label, bool sel, VoidCallback onTap, {Color? color}) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(
            label: Text(label),
            selected: sel,
            onSelected: (_) => onTap(),
            selectedColor: color?.withValues(alpha: 0.18),
            showCheckmark: false,
          ),
        );

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => editStudent(context, null),
        icon: const Icon(Icons.person_add),
        label: const Text("Yangi o'quvchi"),
      ),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
          child: Row(children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Ism yoki telefon raqam',
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
                onChanged: (v) => setState(() => q = v),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Excel',
              icon: const Icon(Icons.more_vert),
              onSelected: (v) => v == 'export' ? exportStudents(context) : importStudentsCsv(context),
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'export',
                    child: ListTile(leading: Icon(Icons.file_download_outlined), title: Text('Excelga eksport'))),
                PopupMenuItem(
                    value: 'import', child: ListTile(leading: Icon(Icons.upload_file), title: Text('Exceldan import (CSV)'))),
              ],
            ),
          ]),
        ),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            chip('Hammasi', mode == 'all', () => setState(() => mode = 'all')),
            chip('Qarzdorlar', mode == 'debt', () => setState(() => mode = 'debt'), color: Colors.red),
            chip('Arxiv', mode == 'archive', () => setState(() => mode = 'archive'), color: Colors.grey),
            const VerticalDivider(width: 14, indent: 10, endIndent: 10),
            chip('Barcha guruhlar', groupFilter.isEmpty, () => setState(() => groupFilter = '')),
            for (final g in groups) chip(g.name, groupFilter == g.id, () => setState(() => groupFilter = g.id)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Text("${list.length} ta o'quvchi",
              style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12, fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: list.isEmpty
              ? const Empty("O'quvchi topilmadi")
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 90),
                  itemCount: list.length,
                  itemBuilder: (c, i) {
                    final s = list[i];
                    final gs = s.enrollments
                        .where((e) => e.end == null)
                        .map((e) => store.group(e.groupId)?.name)
                        .whereType<String>()
                        .join(', ');
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(12, 2, 10, 2),
                        leading: StudentAvatar(s),
                        title: Text(s.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text([s.phone, gs].where((e) => e.isNotEmpty).join('  •  '),
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        trailing: BalanceChip(store.balance(s)),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StudentDetailPage(s.id))),
                        onLongPress: s.phone.isEmpty ? null : () => callPhone(context, s.phone),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

/// Round avatar with the student's initials, color picked from the name.
class StudentAvatar extends StatelessWidget {
  final Student s;
  final double radius;
  const StudentAvatar(this.s, {super.key, this.radius = 20});

  static const _colors = [
    Color(0xFF0B6E5F), Color(0xFF3949AB), Color(0xFF8E24AA), Color(0xFFD81B60),
    Color(0xFFEF6C00), Color(0xFF00838F), Color(0xFF6D4C41), Color(0xFF2E7D32),
  ];

  @override
  Widget build(BuildContext context) {
    final parts = s.name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final ini = parts.take(2).map((e) => e[0].toUpperCase()).join();
    final c = _colors[s.name.codeUnits.fold(0, (a, b) => a + b) % _colors.length];
    return CircleAvatar(
      radius: radius,
      backgroundColor: c.withValues(alpha: 0.15),
      child: Text(ini.isEmpty ? '?' : ini,
          style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: radius * 0.7)),
    );
  }
}

Future<void> editStudent(BuildContext context, Student? s) async {
  final name = TextEditingController(text: s?.name);
  final phone = TextEditingController(text: s?.phone ?? '+998 ');
  final parent = TextEditingController(text: s?.parentPhone);
  final note = TextEditingController(text: s?.note);
  final birth = TextEditingController(text: s?.birthDate);
  final address = TextEditingController(text: s?.address);
  String groupId = '';
  String start = monthKey(DateTime.now());
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(s == null ? "Yangi o'quvchi" : "O'quvchini tahrirlash"),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Ism familiya *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Telefon'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: parent,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: "Qo'shimcha / ota-ona telefoni"),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: birth,
                  decoration: const InputDecoration(labelText: "Tug'ilgan sana"),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: address,
                  decoration: const InputDecoration(labelText: 'Manzil'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: note,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Izoh'),
                ),
                if (s == null) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: groupId,
                    decoration: const InputDecoration(labelText: 'Guruhga qo\'shish'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Hozircha guruhsiz')),
                      for (final g in store.groups.where((g) => !g.archived))
                        DropdownMenuItem(value: g.id, child: Text('${g.name} (${money(g.price)})')),
                    ],
                    onChanged: (v) => set(() => groupId = v ?? ''),
                  ),
                  if (groupId.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Boshlagan oyi'),
                      subtitle: Text(monthName(start)),
                      trailing: const Icon(Icons.edit_calendar),
                      onTap: () async {
                        final m = await pickMonth(c, start);
                        if (m != null) set(() => start = m);
                      },
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty) return;
              Navigator.pop(c, true);
            },
            child: const Text('Saqlash'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final ph = phone.text.trim() == '+998' ? '' : phone.text.trim();
  if (s == null) {
    store.students.add(
      Student(
        id: newId(),
        name: name.text.trim(),
        phone: ph,
        parentPhone: parent.text.trim(),
        note: note.text.trim(),
        birthDate: birth.text.trim(),
        address: address.text.trim(),
        enrollments: groupId.isEmpty ? [] : [Enrollment(groupId: groupId, start: start)],
      ),
    );
  } else {
    s
      ..name = name.text.trim()
      ..phone = ph
      ..parentPhone = parent.text.trim()
      ..note = note.text.trim()
      ..birthDate = birth.text.trim()
      ..address = address.text.trim();
  }
  await store.save();
}

class StudentDetailPage extends StatelessWidget {
  final String id;
  const StudentDetailPage(this.id, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = store.student(id);
        if (s == null) return const Scaffold(body: Empty("O'quvchi topilmadi"));
        final pays = store.paymentsOf(s.id);
        final bal = store.balance(s);
        return Scaffold(
          appBar: AppBar(
            title: Text(s.name),
            actions: [
              IconButton(tooltip: 'Tahrirlash', icon: const Icon(Icons.edit), onPressed: () => editStudent(context, s)),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'code') showAppCode(context, student: s);
                  if (v == 'archive') {
                    s.archived = !s.archived;
                    await store.save();
                  } else if (v == 'delete') {
                    if (await confirm(context, "${s.name} va uning barcha to'lovlari o'chirilsinmi?")) {
                      store.payments.removeWhere((p) => p.studentId == s.id);
                      store.students.remove(s);
                      await store.save();
                      if (context.mounted) Navigator.pop(context);
                    }
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'code', child: Text("O'quvchi ilovasi kodi")),
                  PopupMenuItem(value: 'archive', child: Text(s.archived ? 'Arxivdan chiqarish' : 'Arxivlash (ketdi)')),
                  const PopupMenuItem(value: 'delete', child: Text("O'chirish")),
                ],
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => addPayment(context, student: s),
            icon: const Icon(Icons.add_card),
            label: const Text("To'lov qilish"),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
            children: [
              _header(context, s, bal),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (s.phone.isNotEmpty) ...[
                        _info(Icons.phone, s.phone),
                        Padding(
                          padding: const EdgeInsets.only(left: 22, bottom: 4),
                          child: ContactButtons(s.phone, smsText: bal < 0 ? debtSmsText(s) : null),
                        ),
                      ],
                      if (s.parentPhone.isNotEmpty) ...[
                        _info(Icons.family_restroom, "Qo'shimcha tel: ${s.parentPhone}"),
                        Padding(
                          padding: const EdgeInsets.only(left: 22, bottom: 4),
                          child: ContactButtons(s.parentPhone, smsText: bal < 0 ? debtSmsText(s) : null),
                        ),
                      ],
                      if (s.birthDate.isNotEmpty)
                        _info(Icons.cake_outlined,
                            "Tug'ilgan: ${s.birthDate}${store.ageOf(s) != null ? '  (${store.ageOf(s)} yosh)' : ''}"),
                      if (s.address.isNotEmpty) _info(Icons.home_outlined, s.address),
                      _info(Icons.calendar_today, "Qo'shilgan: ${fmtDate(s.createdAt)}"),
                      if (s.note.isNotEmpty) _info(Icons.notes, s.note),
                      _info(Icons.calculate_outlined,
                          "Jami hisoblangan: ${money(store.charged(s))}   •   To'langan: ${money(store.paid(s))}"),
                    ],
                  ),
                ),
              ),
              _attendanceCard(context, s),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Text('Guruhlar', style: Theme.of(context).textTheme.titleMedium)),
                  TextButton.icon(
                    onPressed: () => enrollDialog(context, s),
                    icon: const Icon(Icons.add),
                    label: const Text("Guruhga qo'shish"),
                  ),
                ],
              ),
              if (s.enrollments.isEmpty) const Empty("Guruhga qo'shilmagan"),
              for (final e in s.enrollments)
                Card(
                  child: ListTile(
                    title: Text(store.group(e.groupId)?.name ?? "O'chirilgan guruh"),
                    subtitle: Text(
                      '${monthName(e.start)} — ${e.end == null ? 'hozirgacha' : monthName(e.end!)}'
                      '${e.discount > 0 ? '   •   Chegirma: ${money(e.discount)}/oy' : ''}',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'end') {
                          final m = await pickMonth(context, monthKey(DateTime.now()));
                          if (m == null) return;
                          e.end = m;
                        } else if (v == 'resume') {
                          e.end = null;
                        } else if (v == 'discount') {
                          final d = await askNumber(context, 'Oylik chegirma (so\'m)', e.discount);
                          if (d == null) return;
                          e.discount = d;
                        } else if (v == 'remove') {
                          if (!await confirm(
                            context,
                            "Guruhdan butunlay olib tashlansinmi? (hisob-kitobdan ham chiqadi)",
                          )) {
                            return;
                          }
                          s.enrollments.remove(e);
                        }
                        await store.save();
                      },
                      itemBuilder: (_) => [
                        if (e.end == null) const PopupMenuItem(value: 'end', child: Text("Guruhni tark etdi")),
                        if (e.end != null) const PopupMenuItem(value: 'resume', child: Text('Qayta davom ettirish')),
                        const PopupMenuItem(value: 'discount', child: Text('Chegirma belgilash')),
                        const PopupMenuItem(value: 'remove', child: Text("O'chirish")),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text("To'lovlar tarixi", style: Theme.of(context).textTheme.titleMedium),
              if (pays.isEmpty) const Empty("To'lovlar yo'q"),
              for (final p in pays) PaymentTile(p, showStudent: false),
            ],
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context, Student s, int bal) {
    final gs = s.enrollments.where((e) => e.end == null).map((e) => store.group(e.groupId)?.name).whereType<String>();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: bal < 0
              ? const [Color(0xFFB71C1C), Color(0xFFE53935)]
              : const [Color(0xFF12957A), Color(0xFF0F4A3F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: Colors.white24,
          child: Text(
            s.name.trim().split(RegExp(r'\s+')).take(2).map((e) => e.isEmpty ? '' : e[0].toUpperCase()).join(),
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
            if (gs.isNotEmpty)
              Text(gs.join(', '), style: const TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 8),
            Row(children: [
              Text(bal < 0 ? 'Qarz: ' : 'Balans: ', style: const TextStyle(color: Colors.white70)),
              Flexible(
                child: Text(money(bal.abs()),
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              ),
            ]),
            if (s.archived)
              const Text('Arxivda', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }

  Widget _attendanceCard(BuildContext context, Student s) {
    final month = monthKey(DateTime.now());
    final m = store.attendanceStat(studentId: s.id, month: month);
    final all = store.attendanceStat(studentId: s.id);
    final last = store.attendance.entries.where((e) => e.value.containsKey(s.id)).toList()
      ..sort((a, b) => b.key.split('|').last.compareTo(a.key.split('|').last));
    Widget stat(String label, AttendanceStat st) => Expanded(
          child: Column(children: [
            Text(st.percent < 0 ? '—' : '${st.percent}%',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: st.percent < 0 ? null : (st.percent >= 80 ? Colors.green.shade700 : Colors.orange.shade800))),
            Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
            if (st.total > 0)
              Text('Kelmadi: ${st.missed}', style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Davomat', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(children: [stat(uzMonths[DateTime.now().month - 1], m), stat('Jami', all)]),
          if (last.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 4, runSpacing: 4, children: [
              for (final e in last.take(14))
                Tooltip(
                  message: e.key.split('|').last,
                  child: Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: (e.value[s.id]! ? Colors.green : Colors.red).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(e.key.split('-').last,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: e.value[s.id]! ? Colors.green.shade800 : Colors.red.shade800)),
                  ),
                ),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _info(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 8),
        Expanded(child: SelectableText(text)),
      ],
    ),
  );
}

Future<int?> askNumber(BuildContext context, String label, int initial) async {
  final c = TextEditingController(text: initial == 0 ? '' : '$initial');
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [_digits],
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Bekor qilish')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Saqlash')),
      ],
    ),
  );
  return ok == true ? parseMoney(c.text) : null;
}

Future<void> enrollDialog(BuildContext context, Student s, {String? fixedGroup}) async {
  String groupId = fixedGroup ?? '';
  String start = monthKey(DateTime.now());
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text("${s.name}: guruhga qo'shish"),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: groupId.isEmpty ? null : groupId,
                decoration: const InputDecoration(labelText: 'Guruh'),
                items: [
                  for (final g in store.groups.where((g) => !g.archived))
                    DropdownMenuItem(value: g.id, child: Text('${g.name} (${money(g.price)})')),
                ],
                onChanged: (v) => set(() => groupId = v ?? ''),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Boshlagan oyi'),
                subtitle: Text(monthName(start)),
                trailing: const Icon(Icons.edit_calendar),
                onTap: () async {
                  final m = await pickMonth(c, start);
                  if (m != null) set(() => start = m);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(c, groupId.isNotEmpty), child: const Text("Qo'shish")),
        ],
      ),
    ),
  );
  if (ok != true) return;
  s.enrollments.add(Enrollment(groupId: groupId, start: start));
  await store.save();
}

// ===================================================== payments

class PaymentTile extends StatelessWidget {
  final Payment p;
  final bool showStudent;
  const PaymentTile(this.p, {super.key, this.showStudent = true});
  @override
  Widget build(BuildContext context) {
    final s = store.student(p.studentId);
    final g = store.group(p.groupId);
    return ListTile(
      dense: true,
      leading: const Icon(Icons.payments, color: Colors.green),
      title: Text(showStudent ? (s?.name ?? "O'chirilgan o'quvchi") : money(p.amount)),
      subtitle: Text([fmtDate(p.date), p.method, if (g != null) g.name, if (p.note.isNotEmpty) p.note].join('  •  ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showStudent) Text(money(p.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') addPayment(context, existing: p);
              if (v == 'receipt') showReceipt(context, p);
              if (v == 'share') showReceipt(context, p, share: true);
              if (v == 'delete' && await confirm(context, "To'lov (${money(p.amount)}) o'chirilsinmi?")) {
                store.payments.remove(p);
                await store.save();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'receipt', child: Text('Chek (chop etish)')),
              PopupMenuItem(value: 'share', child: Text('Chekni yuborish (PDF)')),
              PopupMenuItem(value: 'edit', child: Text('Tahrirlash')),
              PopupMenuItem(value: 'delete', child: Text("O'chirish")),
            ],
          ),
        ],
      ),
      onTap: s == null || !showStudent
          ? null
          : () => Navigator.push(context, MaterialPageRoute(builder: (_) => StudentDetailPage(s.id))),
    );
  }
}

Future<void> addPayment(BuildContext context, {Student? student, Payment? existing}) async {
  Student? s = existing != null ? store.student(existing.studentId) : student;
  s ??= await pickStudent(context);
  if (s == null || !context.mounted) return;
  final st = s;
  final activeGroups = st.enrollments.map((e) => e.groupId).toSet();
  String groupId = existing?.groupId ?? (st.enrollments.where((e) => e.end == null).firstOrNull?.groupId ?? '');
  final debt = -store.balance(st);
  int suggested = 0;
  if (groupId.isNotEmpty) suggested = store.group(groupId)?.price ?? 0;
  if (debt > 0) suggested = debt;
  final amount = TextEditingController(
    text: existing != null ? '${existing.amount}' : (suggested > 0 ? '$suggested' : ''),
  );
  final note = TextEditingController(text: existing?.note);
  String method = existing?.method ?? 'Naqd';
  DateTime date = existing?.date ?? DateTime.now();

  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text("To'lov: ${st.name}"),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Row(children: [const Text('Joriy balans: '), BalanceChip(store.balance(st))]),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amount,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [_digits],
                  decoration: const InputDecoration(labelText: "Summa (so'm) *"),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: groupId,
                  decoration: const InputDecoration(labelText: 'Guruh'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('—')),
                    for (final gid in activeGroups)
                      if (store.group(gid) != null) DropdownMenuItem(value: gid, child: Text(store.group(gid)!.name)),
                  ],
                  onChanged: (v) => set(() => groupId = v ?? ''),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final m in payMethods)
                      ChoiceChip(label: Text(m), selected: method == m, onSelected: (_) => set(() => method = m)),
                  ],
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sana'),
                  subtitle: Text(fmtDate(date)),
                  trailing: const Icon(Icons.calendar_month),
                  onTap: () async {
                    final d = await pickDate(c, date);
                    if (d != null) set(() => date = d);
                  },
                ),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(labelText: 'Izoh'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(c, parseMoney(amount.text) > 0), child: const Text('Saqlash')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  if (existing != null) {
    existing
      ..amount = parseMoney(amount.text)
      ..groupId = groupId
      ..method = method
      ..date = date
      ..note = note.text.trim();
  } else {
    final p = Payment(
      id: newId(),
      studentId: st.id,
      groupId: groupId,
      amount: parseMoney(amount.text),
      date: date.copyWith(hour: DateTime.now().hour, minute: DateTime.now().minute),
      method: method,
      note: note.text.trim(),
    );
    store.payments.add(p);
    await store.save();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("To'lov saqlandi: ${money(p.amount)}"),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'Chek', onPressed: () => showReceipt(context, p)),
      ));
    }
    return;
  }
  await store.save();
  if (context.mounted) toast(context, "To'lov saqlandi: ${money(parseMoney(amount.text))}");
}

class PaymentsPage extends StatefulWidget {
  const PaymentsPage({super.key});
  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<PaymentsPage> {
  String month = monthKey(DateTime.now());
  @override
  Widget build(BuildContext context) {
    final list = store.payments.where((p) => monthKey(p.date) == month).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final total = list.fold(0, (a, p) => a + p.amount);
    final byMethod = <String, int>{};
    for (final p in list) {
      byMethod[p.method] = (byMethod[p.method] ?? 0) + p.amount;
    }
    return PageBody(
      title: "To'lovlar",
      fab: FloatingActionButton.extended(
        onPressed: () => addPayment(context),
        icon: const Icon(Icons.add_card),
        label: const Text("To'lov qilish"),
      ),
      actions: [
        MonthSwitcher(month: month, onChanged: (m) => setState(() => month = m)),
        IconButton(
          tooltip: 'Excelga eksport',
          icon: const Icon(Icons.file_download_outlined),
          onPressed: () => exportPayments(context, month),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 80),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Jami: ${money(total)}  (${list.length} ta)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  if (byMethod.isNotEmpty) const SizedBox(height: 6),
                  Wrap(spacing: 16, children: [for (final e in byMethod.entries) Text('${e.key}: ${money(e.value)}')]),
                ],
              ),
            ),
          ),
          if (list.isEmpty) const Empty("Bu oyda to'lovlar yo'q"),
          for (final p in list) PaymentTile(p),
        ],
      ),
    );
  }
}

// ===================================================== debtors

class DebtorsPage extends StatefulWidget {
  const DebtorsPage({super.key});
  @override
  State<DebtorsPage> createState() => _DebtorsPageState();
}

class _DebtorsPageState extends State<DebtorsPage> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final list = store.debtors.where((s) => s.name.toLowerCase().contains(q.toLowerCase())).toList();
    final total = list.fold(0, (a, s) => a - store.balance(s));
    return PageBody(
      title: 'Qarzdorlar',
      actions: [
        Flexible(child: SearchBox(onChanged: (v) => setState(() => q = v))),
        IconButton(
          tooltip: 'Hammaga SMS eslatma',
          icon: const Icon(Icons.sms_outlined),
          onPressed: () => remindAllDebtors(context),
        ),
        IconButton(
          tooltip: 'Excelga eksport',
          icon: const Icon(Icons.file_download_outlined),
          onPressed: () => exportDebtors(context),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
        children: [
          Card(
            color: Colors.red.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '${list.length} ta qarzdor, jami qarz: ${money(total)}',
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red.shade800, fontSize: 16),
              ),
            ),
          ),
          if (list.isEmpty) const Empty("Qarzdorlar yo'q"),
          for (final s in list)
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StudentDetailPage(s.id))),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                          ),
                          BalanceChip(store.balance(s)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          s.phone,
                          s.enrollments
                              .where((e) => e.end == null)
                              .map((e) => store.group(e.groupId)?.name ?? '')
                              .join(', '),
                        ].where((e) => e.isNotEmpty).join('  •  '),
                        style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          ContactButtons(
                            s.phone.isNotEmpty ? s.phone : s.parentPhone,
                            smsText: debtSmsText(s),
                            compact: true,
                          ),
                          const Spacer(),
                          FilledButton.tonalIcon(
                            onPressed: () => addPayment(context, student: s),
                            icon: const Icon(Icons.add_card, size: 18),
                            label: const Text("To'lov"),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ===================================================== groups

class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});
  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage> {
  bool showArchived = false;
  @override
  Widget build(BuildContext context) {
    final list = store.groups.where((g) => g.archived == showArchived).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return PageBody(
      title: 'Guruhlar',
      fab: FloatingActionButton.extended(
        onPressed: () => editGroup(context, null),
        icon: const Icon(Icons.group_add),
        label: const Text('Yangi guruh'),
      ),
      actions: [
        FilterChip(
          label: const Text('Arxiv'),
          selected: showArchived,
          onSelected: (v) => setState(() => showArchived = v),
        ),
      ],
      child: list.isEmpty
          ? const Empty("Guruhlar yo'q. Yangi guruh yarating.")
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
              children: [
                TileGrid(children: [
                  for (final g in list)
                    GroupTile(
                      g,
                      lines: [
                        [if (g.days.isNotEmpty) g.days, if (g.time.isNotEmpty) g.time].join(' '),
                        store.teacher(g.teacherId)?.name ?? '',
                      ],
                      badge: "${store.studentsOf(g.id).length} o'quvchi • ${g.price == 0 ? "narx yo'q" : money(g.price)}",
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => GroupDetailPage(g.id))),
                    ),
                ]),
              ],
            )    );
  }
}

Future<void> editGroup(BuildContext context, Group? g) async {
  final name = TextEditingController(text: g?.name);
  final course = TextEditingController(text: g?.course ?? 'Arab tili');
  final price = TextEditingController(text: g == null ? '' : '${g.price}');
  final weekdays = <int>{...?g?.weekdays};
  final time = TextEditingController(text: g?.time);
  final room = TextEditingController(text: g?.room);
  String teacherId = g?.teacherId ?? '';
  if (store.teacher(teacherId) == null) teacherId = '';
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(g == null ? 'Yangi guruh' : 'Guruhni tahrirlash'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Guruh nomi *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: course,
                  decoration: const InputDecoration(labelText: 'Kurs'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: price,
                  keyboardType: TextInputType.number,
                  inputFormatters: [_digits],
                  decoration: const InputDecoration(labelText: "Oylik narx (so'm) *"),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: teacherId,
                  decoration: const InputDecoration(labelText: "O'qituvchi"),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('—')),
                    for (final t in store.teachers) DropdownMenuItem(value: t.id, child: Text(t.name)),
                  ],
                  onChanged: (v) => set(() => teacherId = v ?? ''),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Dars kunlari', style: Theme.of(c).textTheme.labelLarge),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 1; i <= 7; i++)
                      FilterChip(
                        label: Text(uzWeekdaysShort[i - 1]),
                        selected: weekdays.contains(i),
                        onSelected: (v) => set(() => v ? weekdays.add(i) : weekdays.remove(i)),
                      ),
                    ActionChip(
                      label: const Text('Toq (Du-Chor-Ju)'),
                      onPressed: () => set(
                        () => weekdays
                          ..clear()
                          ..addAll([1, 3, 5]),
                      ),
                    ),
                    ActionChip(
                      label: const Text('Juft (Se-Pay-Sha)'),
                      onPressed: () => set(
                        () => weekdays
                          ..clear()
                          ..addAll([2, 4, 6]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: time,
                  readOnly: true,
                  decoration: const InputDecoration(labelText: 'Dars vaqti', suffixIcon: Icon(Icons.schedule)),
                  onTap: () async {
                    final parts = time.text.split(':');
                    final t = await showTimePicker(
                      context: c,
                      initialTime: parts.length == 2
                          ? TimeOfDay(hour: int.tryParse(parts[0]) ?? 14, minute: int.tryParse(parts[1]) ?? 0)
                          : const TimeOfDay(hour: 14, minute: 0),
                      builder: (ctx, child) =>
                          MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!),
                    );
                    if (t != null) {
                      time.text = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: room,
                  decoration: const InputDecoration(labelText: 'Xona'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(c, name.text.trim().isNotEmpty), child: const Text('Saqlash')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final target = g ?? Group(id: newId(), name: '');
  target
    ..name = name.text.trim()
    ..course = course.text.trim()
    ..price = parseMoney(price.text)
    ..teacherId = teacherId
    ..weekdays = (weekdays.toList()..sort())
    ..days = weekdaysText(weekdays.toList())
    ..time = time.text.trim()
    ..room = room.text.trim();
  if (g == null) store.groups.add(target);
  await store.save();
}

class GroupDetailPage extends StatelessWidget {
  final String id;
  const GroupDetailPage(this.id, {super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final g = store.group(id);
        if (g == null) return const Scaffold(body: Empty('Guruh topilmadi'));
        final studs = store.studentsOf(g.id);
        final month = monthKey(DateTime.now());
        final paidThisMonth = store.payments
            .where((p) => p.groupId == g.id && monthKey(p.date) == month)
            .fold(0, (a, p) => a + p.amount);
        return Scaffold(
          appBar: AppBar(
            title: Text(g.name),
            actions: [
              IconButton(
                tooltip: 'Davomat',
                icon: const Icon(Icons.fact_check_outlined),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AttendancePage(g.id))),
              ),
              IconButton(
                tooltip: 'Haftalik jurnal',
                icon: const Icon(Icons.table_chart_outlined),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WeeklyJournalPage(g.id))),
              ),
              IconButton(icon: const Icon(Icons.edit), onPressed: () => editGroup(context, g)),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'archive') {
                    g.archived = !g.archived;
                    await store.save();
                  } else if (v == 'delete') {
                    if (await confirm(context, "${g.name} guruhi o'chirilsinmi? O'quvchilar o'chmaydi.")) {
                      for (final s in store.students) {
                        s.enrollments.removeWhere((e) => e.groupId == g.id);
                      }
                      store.groups.remove(g);
                      await store.save();
                      if (context.mounted) Navigator.pop(context);
                    }
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'archive', child: Text(g.archived ? 'Arxivdan chiqarish' : 'Arxivlash')),
                  const PopupMenuItem(value: 'delete', child: Text("O'chirish")),
                ],
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            icon: const Icon(Icons.person_add),
            label: const Text("O'quvchi qo'shish"),
            onPressed: () async {
              final s = await pickStudent(context);
              if (s != null && context.mounted) await enrollDialog(context, s, fixedGroup: g.id);
            },
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 24,
                    runSpacing: 8,
                    children: [
                      Text('Kurs: ${g.course}'),
                      Text("O'qituvchi: ${store.teacher(g.teacherId)?.name ?? '—'}"),
                      Text('Narx: ${money(g.price)}/oy'),
                      Text('Kunlar: ${g.days.isEmpty ? '—' : g.days}  ${g.time}'),
                      Text('Xona: ${g.room.isEmpty ? '—' : g.room}'),
                      Text("${monthName(month)} to'landi: ${money(paidThisMonth)}"),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text("O'quvchilar (${studs.length})", style: Theme.of(context).textTheme.titleMedium),
              if (studs.isEmpty) const Empty("Guruhda o'quvchi yo'q"),
              for (final s in studs)
                ListTile(
                  title: Text(s.name),
                  subtitle: Text(
                    [
                      s.phone,
                      '${monthName(month)}: ${store.absences(s.id, month: month, groupId: g.id)} marta kelmadi',
                    ].where((e) => e.isNotEmpty).join('  •  '),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BalanceChip(store.balance(s)),
                      IconButton(
                        icon: const Icon(Icons.add_card),
                        onPressed: () => addPayment(context, student: s),
                      ),
                    ],
                  ),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StudentDetailPage(s.id))),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ===================================================== teachers

class TeachersPage extends StatelessWidget {
  const TeachersPage({super.key});
  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: "O'qituvchilar",
      fab: FloatingActionButton.extended(
        onPressed: () => editTeacher(context, null),
        icon: const Icon(Icons.person_add),
        label: const Text("Yangi o'qituvchi"),
      ),
      child: store.teachers.isEmpty
          ? const Empty("O'qituvchilar yo'q")
          : ListView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 80),
              children: [
                for (final t in store.teachers)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text(t.name.isEmpty ? '?' : t.name[0])),
                      title: Text(t.name),
                      subtitle: Text(
                        [
                          t.phone,
                          store.groups.where((g) => g.teacherId == t.id && !g.archived).map((g) => g.name).join(', '),
                          t.pin.isEmpty ? "PIN yo'q" : 'PIN bor',
                          if (t.portalCode.isNotEmpty) 'Ilova kodi bor',
                        ].where((e) => e.isNotEmpty).join('  •  '),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'edit') editTeacher(context, t);
                          if (v == 'code') showAppCode(context, teacher: t);
                          if (v == 'delete' && await confirm(context, "${t.name} o'chirilsinmi?")) {
                            store.teachers.remove(t);
                            await store.save();
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'code', child: Text('Ustoz ilovasi kodi')),
                          PopupMenuItem(value: 'edit', child: Text('Tahrirlash')),
                          PopupMenuItem(value: 'delete', child: Text("O'chirish")),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

Future<void> editTeacher(BuildContext context, Teacher? t) async {
  final name = TextEditingController(text: t?.name);
  final phone = TextEditingController(text: t?.phone ?? '+998 ');
  final note = TextEditingController(text: t?.note);
  final pin = TextEditingController(text: t?.pin);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, _) => AlertDialog(
        title: Text(t == null ? "Yangi o'qituvchi" : "O'qituvchini tahrirlash"),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Ism familiya *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Telefon'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(labelText: 'Izoh'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pin,
                  keyboardType: TextInputType.number,
                  inputFormatters: [_digits],
                  decoration: const InputDecoration(
                    labelText: 'Kirish PIN-kodi',
                    helperText: "O'qituvchi o'z telefonida shu PIN bilan kirib davomat qiladi",
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(c, name.text.trim().isNotEmpty), child: const Text('Saqlash')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final target = t ?? Teacher(id: newId(), name: '');
  target
    ..name = name.text.trim()
    ..phone = phone.text.trim() == '+998' ? '' : phone.text.trim()
    ..note = note.text.trim()
    ..pin = pin.text.trim();
  if (t == null) store.teachers.add(target);
  await store.save();
}

// ===================================================== expenses

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({super.key});
  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> {
  String month = monthKey(DateTime.now());
  @override
  Widget build(BuildContext context) {
    final list = store.expenses.where((e) => monthKey(e.date) == month).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final total = list.fold(0, (a, e) => a + e.amount);
    final income = store.incomeIn(month);
    return PageBody(
      title: 'Xarajatlar',
      fab: FloatingActionButton.extended(
        onPressed: () => editExpense(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Xarajat qo\'shish'),
      ),
      actions: [MonthSwitcher(month: month, onChanged: (m) => setState(() => month = m))],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 80),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 24,
                runSpacing: 8,
                children: [
                  Text(
                    'Tushum: ${money(income)}',
                    style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Xarajat: ${money(total)}',
                    style: TextStyle(color: Colors.orange.shade800, fontWeight: FontWeight.bold),
                  ),
                  Text('Foyda: ${money(income - total)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          if (list.isEmpty) const Empty("Bu oyda xarajatlar yo'q"),
          for (final e in list)
            ListTile(
              leading: const Icon(Icons.receipt_long, color: Colors.orange),
              title: Text(e.title.isEmpty ? e.category : e.title),
              subtitle: Text('${fmtDate(e.date)}  •  ${e.category}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(money(e.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
                  PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') editExpense(context, e);
                      if (v == 'delete' && await confirm(context, "Xarajat o'chirilsinmi?")) {
                        store.expenses.remove(e);
                        await store.save();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Tahrirlash')),
                      PopupMenuItem(value: 'delete', child: Text("O'chirish")),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> editExpense(BuildContext context, Expense? e) async {
  final title = TextEditingController(text: e?.title);
  final amount = TextEditingController(text: e == null ? '' : '${e.amount}');
  String category = e?.category ?? 'Ijara';
  DateTime date = e?.date ?? DateTime.now();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(e == null ? 'Yangi xarajat' : 'Xarajatni tahrirlash'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final cat in expenseCategories)
                    ChoiceChip(
                      label: Text(cat),
                      selected: category == cat,
                      onSelected: (_) => set(() => category = cat),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Nomi / izoh'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                inputFormatters: [_digits],
                decoration: const InputDecoration(labelText: "Summa (so'm) *"),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sana'),
                subtitle: Text(fmtDate(date)),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final d = await pickDate(c, date);
                  if (d != null) set(() => date = d);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(c, parseMoney(amount.text) > 0), child: const Text('Saqlash')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final target = e ?? Expense(id: newId(), title: '', amount: 0, date: date);
  target
    ..title = title.text.trim()
    ..amount = parseMoney(amount.text)
    ..category = category
    ..date = date;
  if (e == null) store.expenses.add(target);
  await store.save();
}

// ===================================================== settings

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _export(BuildContext context) async {
    final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent(' ').convert(store.toJson())));
    final d = DateTime.now();
    final name =
        'mirarab_backup_${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}.json';
    try {
      final uri = await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: 'application/json');
      if (uri != null && context.mounted) toast(context, 'Zaxira nusxa saqlandi');
    } catch (e) {
      if (context.mounted) toast(context, 'Xato: $e');
    }
  }

  Future<void> _import(BuildContext context) async {
    try {
      final files = await FilePicker.pickFiles(dialogTitle: 'Zaxira faylni tanlang');
      if (files.isEmpty) return;
      final text = await files.first.xFile.readAsString();
      final j = jsonDecode(text);
      if (j is! Map || j['app'] != 'mirarab_crm') throw 'Bu fayl Mir Arab zaxira nusxasi emas';
      if (!context.mounted) return;
      if (!await confirm(context, "Hozirgi barcha ma'lumotlar zaxira fayldagisi bilan almashtirilsinmi?")) return;
      store.fromJson(j);
      await store.save();
      if (context.mounted) toast(context, "Ma'lumotlar tiklandi");
    } catch (e) {
      if (context.mounted) toast(context, 'Xato: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Sozlamalar',
      child: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          const CloudSyncCard(),
          AppsCard(dbUrl: cloud.dbUrl.isNotEmpty ? cloud.dbUrl : defaultDbUrl),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Administrator PIN-kodi'),
            subtitle: Text(
              store.adminPin.isEmpty
                  ? "O'rnatilmagan: ilovani ochgan har kim admin bo'lib kiradi"
                  : "O'rnatilgan. O'qituvchilar to'lovlarni ko'ra olmaydi.",
            ),
            onTap: () async {
              final c = TextEditingController();
              final ok = await showDialog<bool>(
                context: context,
                builder: (d) => AlertDialog(
                  title: const Text('Yangi admin PIN-kodi'),
                  content: TextField(
                    controller: c,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [_digits],
                    decoration: const InputDecoration(labelText: "PIN (bo'sh qoldirsangiz o'chadi)"),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Bekor qilish')),
                    FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Saqlash')),
                  ],
                ),
              );
              if (ok == true) {
                store.adminPin = c.text.trim();
                await session.login('admin', withPin: store.adminPin.isNotEmpty);
                await store.save();
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Chiqish'),
            subtitle: const Text("Kirish oynasiga qaytish (o'qituvchi sifatida kirish uchun)"),
            onTap: session.logout,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.business),
            title: const Text("O'quv markaz nomi"),
            subtitle: Text(store.centerName),
            onTap: () async {
              final c = TextEditingController(text: store.centerName);
              final ok = await showDialog<bool>(
                context: context,
                builder: (d) => AlertDialog(
                  content: TextField(controller: c, autofocus: true),
                  actions: [FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Saqlash'))],
                ),
              );
              if (ok == true && c.text.trim().isNotEmpty) {
                store.centerName = c.text.trim();
                await store.save();
              }
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.download),
            title: const Text('Zaxira nusxa olish (backup)'),
            subtitle: const Text(
              "Barcha ma'lumotlarni bitta faylga saqlash. Telefon va kompyuter o'rtasida ko'chirish uchun ham.",
            ),
            onTap: () => _export(context),
          ),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text("O'quvchilarni Exceldan import qilish (CSV)"),
            subtitle: const Text(
              "Ustunlar: Ism; Telefon; Qo'shimcha telefon; Guruh; Tug'ilgan sana; Manzil; Izoh. "
              "Bor o'quvchilar takrorlanmaydi, yo'q guruhlar yaratiladi.",
            ),
            onTap: () => importStudentsCsv(context),
          ),
          ListTile(
            leading: const Icon(Icons.upload),
            title: const Text('Zaxiradan tiklash'),
            subtitle: const Text("Zaxira faylni ochib, ma'lumotlarni tiklash"),
            onTap: () => _import(context),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text("Ma'lumotlar joyi"),
            subtitle: SelectableText(store.dataPath),
          ),
          const ListTile(
            leading: Icon(Icons.help_outline),
            title: Text('Qarz qanday hisoblanadi?'),
            subtitle: Text(
              "Har bir o'quvchi uchun: guruhga qo'shilgan oyidan hozirgi oygacha (shu oy ham) har oy guruh narxi "
              "(chegirma ayirilgan holda) hisoblanadi. Balans = to'langan − hisoblangan. Manfiy balans = qarz.",
            ),
          ),
        ],
      ),
    );
  }
}

// ===================================================== leads

class LeadsPage extends StatefulWidget {
  const LeadsPage({super.key});
  @override
  State<LeadsPage> createState() => _LeadsPageState();
}

class _LeadsPageState extends State<LeadsPage> {
  String status = '';
  @override
  Widget build(BuildContext context) {
    final list = store.leads.where((l) => status.isEmpty || l.status == status).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return PageBody(
      title: 'Lidlar (yangi qiziquvchilar)',
      fab: FloatingActionButton.extended(
        onPressed: () => editLead(context, null),
        icon: const Icon(Icons.person_add),
        label: const Text('Yangi lid'),
      ),
      actions: [
        Flexible(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('Hammasi'),
                selected: status.isEmpty,
                onSelected: (_) => setState(() => status = ''),
              ),
              for (final st in leadStatuses)
                ChoiceChip(
                  label: Text('$st (${store.leads.where((l) => l.status == st).length})'),
                  selected: status == st,
                  onSelected: (_) => setState(() => status = st),
                ),
            ],
          ),
        ),
      ],
      child: list.isEmpty
          ? const Empty("Lidlar yo'q. Kursga qiziqib qo'ng'iroq qilganlarni shu yerga yozing.")
          : ListView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 80),
              children: [
                for (final l in list)
                  Card(
                    child: ListTile(
                      title: Text(l.name),
                      subtitle: Text(
                        [
                          l.phone,
                          l.status,
                          if (store.group(l.groupId) != null) store.group(l.groupId)!.name,
                          if (l.source.isNotEmpty) l.source,
                          fmtDate(l.createdAt),
                          if (l.note.isNotEmpty) l.note,
                        ].where((e) => e.isNotEmpty).join('  •  '),
                      ),
                      onTap: () => editLead(context, l),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'convert') {
                            final s = Student(id: newId(), name: l.name, phone: l.phone, note: l.note);
                            if (l.groupId.isNotEmpty) {
                              s.enrollments.add(Enrollment(groupId: l.groupId, start: monthKey(DateTime.now())));
                            }
                            store.students.add(s);
                            store.leads.remove(l);
                            await store.save();
                            if (context.mounted) {
                              toast(context, "${l.name} o'quvchilarga qo'shildi");
                              Navigator.push(context, MaterialPageRoute(builder: (_) => StudentDetailPage(s.id)));
                            }
                          } else if (v == 'delete' && await confirm(context, "${l.name} o'chirilsinmi?")) {
                            store.leads.remove(l);
                            await store.save();
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'convert', child: Text("O'quvchiga aylantirish")),
                          PopupMenuItem(value: 'delete', child: Text("O'chirish")),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

Future<void> editLead(BuildContext context, Lead? l) async {
  final name = TextEditingController(text: l?.name);
  final phone = TextEditingController(text: l?.phone ?? '+998 ');
  final source = TextEditingController(text: l?.source);
  final note = TextEditingController(text: l?.note);
  String status = l?.status ?? 'Yangi';
  String groupId = store.group(l?.groupId ?? '') == null ? '' : l!.groupId;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(l == null ? 'Yangi lid' : 'Lidni tahrirlash'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Ism *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Telefon'),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final st in leadStatuses)
                      ChoiceChip(label: Text(st), selected: status == st, onSelected: (_) => set(() => status = st)),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: groupId,
                  decoration: const InputDecoration(labelText: 'Qaysi guruhga (sinov darsi)'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('—')),
                    for (final g in store.groups.where((g) => !g.archived))
                      DropdownMenuItem(value: g.id, child: Text(g.name)),
                  ],
                  onChanged: (v) => set(() => groupId = v ?? ''),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: source,
                  decoration: const InputDecoration(labelText: 'Qayerdan bildi (Instagram, Telegram, tanish...)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: note,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Izoh'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(c, name.text.trim().isNotEmpty), child: const Text('Saqlash')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final t = l ?? Lead(id: newId(), name: '');
  t
    ..name = name.text.trim()
    ..phone = phone.text.trim() == '+998' ? '' : phone.text.trim()
    ..status = status
    ..groupId = groupId
    ..source = source.text.trim()
    ..note = note.text.trim();
  if (l == null) store.leads.add(t);
  await store.save();
}

// ===================================================== attendance

class AttendancePage extends StatefulWidget {
  final String groupId;
  final DateTime? initialDate;
  const AttendancePage(this.groupId, {super.key, this.initialDate});
  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  late DateTime date = widget.initialDate ?? DateTime.now();
  late Map<String, bool> marks;

  String get key => '${widget.groupId}|${dayKey(date)}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  final topic = TextEditingController(), homework = TextEditingController();
  Map<String, int> grades = {};
  Map<String, String> notes = {};

  void _load() {
    marks = Map.of(store.attendance[key] ?? {});
    final l = store.lessons[key];
    topic.text = l?.topic ?? '';
    homework.text = l?.homework ?? '';
    grades = Map.of(l?.grades ?? {});
    notes = Map.of(l?.notes ?? {});
  }

  @override
  void dispose() {
    topic.dispose();
    homework.dispose();
    super.dispose();
  }

  Future<void> _gradeSheet(Student s) async {
    final note = TextEditingController(text: notes[s.id] ?? '');
    final r = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Bugungi baho', style: TextStyle(color: Theme.of(ctx).hintColor)),
          const SizedBox(height: 14),
          Row(children: [
            for (var g = 1; g <= 5; g++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: gradeColor(g).withValues(alpha: grades[s.id] == g ? 1 : 0.16),
                      foregroundColor: grades[s.id] == g ? Colors.white : gradeColor(g),
                      minimumSize: const Size.fromHeight(56),
                      textStyle: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                    onPressed: () => Navigator.pop(ctx, g),
                    child: Text('$g'),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          TextField(
            controller: note,
            decoration: const InputDecoration(labelText: 'Izoh (ixtiyoriy)', prefixIcon: Icon(Icons.edit_note)),
          ),
          const SizedBox(height: 12),
          Row(children: [
            TextButton.icon(
              onPressed: () => Navigator.pop(ctx, 0),
              icon: const Icon(Icons.clear),
              label: const Text("Bahoni o'chirish"),
            ),
            const Spacer(),
            FilledButton(onPressed: () => Navigator.pop(ctx, -1), child: const Text('Tayyor')),
          ]),
        ]),
      ),
    );
    setState(() {
      if (r == 0) grades.remove(s.id);
      if (r != null && r > 0) grades[s.id] = r;
      if (note.text.trim().isEmpty) {
        notes.remove(s.id);
      } else {
        notes[s.id] = note.text.trim();
      }
    });
  }

  void _setDate(DateTime d) => setState(() {
    date = d;
    _load();
  });

  @override
  Widget build(BuildContext context) {
    final g = store.group(widget.groupId);
    final studs = store.studentsOf(widget.groupId)..sort((a, b) => a.name.compareTo(b.name));
    final saved = store.attendance.containsKey(key);
    final came = studs.where((s) => marks[s.id] ?? true).length;
    final lessonDay = g == null || g.weekdays.isEmpty || g.weekdays.contains(date.weekday);
    return Scaffold(
      appBar: AppBar(
        title: Text(g?.name ?? 'Davomat'),
        actions: [
          IconButton(
            tooltip: 'Haftalik jurnal',
            icon: const Icon(Icons.table_chart_outlined),
            onPressed: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => WeeklyJournalPage(widget.groupId))),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              textStyle: const TextStyle(fontSize: 17),
            ),
            icon: const Icon(Icons.save),
            label: Text('Saqlash  ($came / ${studs.length} keldi)'),
            onPressed: studs.isEmpty
                ? null
                : () async {
                    store.attendance[key] = {for (final s in studs) s.id: marks[s.id] ?? true};
                    final l = Lesson(
                        topic: topic.text.trim(), homework: homework.text.trim(), grades: grades, notes: notes);
                    if (l.isEmpty) {
                      store.lessons.remove(key);
                    } else {
                      store.lessons[key] = l;
                    }
                    await store.save();
                    if (context.mounted) {
                      toast(context, 'Dars saqlandi');
                      setState(() {});
                    }
                  },
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => _setDate(date.subtract(const Duration(days: 1))),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () async {
                        final d = await pickDate(context, date);
                        if (d != null) _setDate(d);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            Text(
                              '${uzWeekdays[date.weekday - 1]}, ${fmtDate(date)}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                            ),
                            Text(
                              saved ? 'Saqlangan' : (lessonDay ? 'Hali belgilanmagan' : "Bu kuni dars yo'q"),
                              style: TextStyle(
                                fontSize: 12,
                                color: saved ? Colors.green.shade700 : Theme.of(context).hintColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _setDate(date.add(const Duration(days: 1))),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Icon(Icons.menu_book, color: brand, size: 20),
                  const SizedBox(width: 8),
                  const Text('Dars', style: TextStyle(fontWeight: FontWeight.w800)),
                  const Spacer(),
                  if (grades.isNotEmpty)
                    Text("Baho qo'yildi: ${grades.length}",
                        style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)),
                ]),
                const SizedBox(height: 10),
                TextField(
                  controller: topic,
                  decoration: const InputDecoration(labelText: 'Mavzu', isDense: true, prefixIcon: Icon(Icons.title)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: homework,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'Uyga vazifa', isDense: true, prefixIcon: Icon(Icons.assignment_outlined)),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _count(context, 'Keldi', came, Colors.green),
              const SizedBox(width: 8),
              _count(context, 'Kelmadi', studs.length - came, Colors.red),
              const Spacer(),
              TextButton.icon(
                onPressed: () => setState(() {
                  for (final s in studs) {
                    marks[s.id] = true;
                  }
                }),
                icon: const Icon(Icons.done_all),
                label: const Text('Hammasi keldi'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (studs.isEmpty) const Empty("Guruhda o'quvchi yo'q"),
          for (var i = 0; i < studs.length; i++) _row(i + 1, studs[i]),
        ],
      ),
    );
  }

  Widget _count(BuildContext context, String label, int n, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
    child: Text(
      '$label: $n',
      style: TextStyle(color: c, fontWeight: FontWeight.w700),
    ),
  );

  Widget _row(int n, Student s) {
    final ok = marks[s.id] ?? true;
    final c = ok ? Colors.green : Colors.red;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      color: ok ? null : Colors.red.withValues(alpha: 0.08),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => marks[s.id] = !ok),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text('$n.', style: TextStyle(color: Theme.of(context).hintColor)),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                  if (notes[s.id] != null)
                    Text(notes[s.id]!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                ]),
              ),
              GradeButton(grades[s.id], onTap: () => _gradeSheet(s)),
              const SizedBox(width: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                constraints: const BoxConstraints(minWidth: 96),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                decoration: BoxDecoration(color: c.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(ok ? Icons.check_circle : Icons.cancel, color: c.shade700, size: 18),
                    const SizedBox(width: 4),
                    Text(
                      ok ? 'Keldi' : 'Kelmadi',
                      style: TextStyle(color: c.shade700, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color gradeColor(int g) => switch (g) {
      5 => const Color(0xFF15803D),
      4 => const Color(0xFF0F7A64),
      3 => const Color(0xFFD97706),
      _ => const Color(0xFFDC2626),
    };

/// Small round grade badge; shows a star outline when there is no grade.
class GradeButton extends StatelessWidget {
  final int? grade;
  final VoidCallback? onTap;
  final double size;
  const GradeButton(this.grade, {super.key, this.onTap, this.size = 38});
  @override
  Widget build(BuildContext context) {
    final g = grade;
    final c = g == null ? Theme.of(context).hintColor : gradeColor(g);
    return Tooltip(
      message: 'Baho',
      child: InkResponse(
        onTap: onTap,
        radius: size * 0.7,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: g == null ? null : c.withValues(alpha: 0.15),
            shape: BoxShape.circle,
            border: Border.all(color: c.withValues(alpha: g == null ? 0.35 : 0.6), width: 1.5),
          ),
          child: g == null
              ? Icon(Icons.star_outline, size: size * 0.5, color: c)
              : Text('$g', style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: size * 0.45)),
        ),
      ),
    );
  }
}

// ===================================================== cloud sync

class CloudSyncCard extends StatelessWidget {
  const CloudSyncCard({super.key});

  Future<void> _connect(BuildContext context) async {
    final key = TextEditingController(text: cloud.apiKey.isEmpty ? defaultApiKey : cloud.apiKey);
    final url = TextEditingController(text: cloud.dbUrl.isEmpty ? defaultDbUrl : cloud.dbUrl);
    final email = TextEditingController(text: cloud.email);
    final pass = TextEditingController();
    String? error;
    bool working = false;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Bulutga ulash (Firebase)'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Bulut email va parolini kiriting. Barcha qurilmalarda bir xil."),
                  const SizedBox(height: 12),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pass,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Parol'),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(error!, style: const TextStyle(color: Colors.red)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: working ? null : () => Navigator.pop(c), child: const Text('Bekor qilish')),
            FilledButton(
              onPressed: working
                  ? null
                  : () async {
                      set(() {
                        working = true;
                        error = null;
                      });
                      try {
                        await cloud.connect(apiKey: key.text, dbUrl: url.text, email: email.text, password: pass.text);
                        if (c.mounted) Navigator.pop(c);
                        if (context.mounted) toast(context, 'Bulutga ulandi');
                      } catch (e) {
                        set(() {
                          working = false;
                          error = '$e';
                        });
                      }
                    },
              child: working
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Ulash'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: cloud,
      builder: (context, _) {
        if (!cloud.configured) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.cloud_off),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text('Bulut sinxronlash: ulanmagan', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text("Telefon va kompyuterdagi ma'lumotlarni avtomatik bir xil qilish uchun ulang"),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _connect(context),
                    icon: const Icon(Icons.cloud),
                    label: const Text('Ulash'),
                  ),
                ),
              ],
            ),
          );
        }
        final status = cloud.busy
            ? 'Sinxronlanmoqda...'
            : cloud.lastError != null
            ? 'Xato: ${cloud.lastError}'
            : cloud.lastSync != null
            ? "Oxirgi sinxronlash: ${cloud.lastSync!.hour.toString().padLeft(2, '0')}:${cloud.lastSync!.minute.toString().padLeft(2, '0')}"
            : 'Kutilmoqda...';
        return ListTile(
          leading: Icon(
            cloud.lastError != null ? Icons.cloud_off : Icons.cloud_done,
            color: cloud.lastError != null ? Colors.red : Colors.green,
          ),
          title: Text('Bulut sinxronlash: ${cloud.email}'),
          subtitle: Text(status),
          trailing: Wrap(
            spacing: 4,
            children: [
              IconButton(
                tooltip: 'Hozir sinxronlash',
                icon: const Icon(Icons.sync),
                onPressed: cloud.busy ? null : cloud.sync,
              ),
              IconButton(
                tooltip: 'Uzish',
                icon: const Icon(Icons.link_off),
                onPressed: () async {
                  if (await confirm(context, "Bulutdan uzilsinmi? Bu qurilmadagi ma'lumotlar o'chmaydi.")) {
                    await cloud.disconnect();
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class SyncIcon extends StatelessWidget {
  final bool light;
  const SyncIcon({super.key, this.light = false});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: cloud,
    builder: (context, _) {
      if (!cloud.configured) return const SizedBox.shrink();
      return IconButton(
        tooltip: cloud.lastError ?? 'Sinxronlash',
        onPressed: cloud.busy ? null : cloud.sync,
        icon: cloud.busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(
                cloud.lastError != null ? Icons.cloud_off : Icons.cloud_done,
                color: cloud.lastError != null
                    ? (light ? Colors.orangeAccent : Colors.red)
                    : (light ? Colors.lightGreenAccent : Colors.green),
              ),
      );
    },
  );
}
