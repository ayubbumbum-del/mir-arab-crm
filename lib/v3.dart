import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data.dart';
import 'main.dart' show store;
import 'mobile.dart';
import 'screens.dart';
import 'theme.dart';

// ===================================================== crash log

File? _crashFile;

/// Writes uncaught errors to crash.log next to the data file, so a closed program leaves a trace.
Future<void> initCrashLog() async {
  try {
    final dir = await getApplicationSupportDirectory();
    _crashFile = File('${dir.path}${Platform.pathSeparator}crash.log');
    // keep the log small
    if (await _crashFile!.exists() && await _crashFile!.length() > 512 * 1024) {
      await _crashFile!.rename('${_crashFile!.path}.old');
    }
    logEvent('start ${Platform.operatingSystem}');
  } catch (_) {}
  final prev = FlutterError.onError;
  FlutterError.onError = (d) {
    logEvent('FlutterError: ${d.exceptionAsString()}\n${d.stack}');
    prev?.call(d);
  };
  PlatformDispatcher.instance.onError = (e, st) {
    logEvent('Uncaught: $e\n$st');
    return true; // handled: keep the program running
  };
}

void logEvent(String text) {
  try {
    _crashFile?.writeAsStringSync('${DateTime.now().toIso8601String()}  $text\n', mode: FileMode.append, flush: true);
  } catch (_) {}
}

String get crashLogPath => _crashFile?.path ?? '';

// ===================================================== announcements

class NoticesPage extends StatelessWidget {
  const NoticesPage({super.key});

  String _audience(String to) => noticeAudiences[to] ?? (store.group(to)?.name ?? 'Guruh');

  @override
  Widget build(BuildContext context) {
    final list = [...store.notices]
      ..sort((a, b) => a.pinned != b.pinned ? (a.pinned ? -1 : 1) : b.date.compareTo(a.date));
    return PageBody(
      title: "E'lonlar",
      fab: FloatingActionButton.extended(
        onPressed: () => editNotice(context, null),
        icon: const Icon(Icons.campaign),
        label: const Text("Yangi e'lon"),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
        children: [
          Card(
            color: brand.withValues(alpha: 0.08),
            child: const ListTile(
              leading: Icon(Icons.info_outline, color: brand),
              title: Text("E'lonlar o'quvchi va ustoz ilovalarida ko'rinadi"),
              subtitle: Text(
                "Masalan: dars vaqti o'zgardi, imtihon, bayram dam olishi. 60 kundan keyin yashiriladi "
                "(qadalganlari doim turadi).",
              ),
            ),
          ),
          if (list.isEmpty) const Empty("Hali e'lon yo'q"),
          for (final n in list)
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => editNotice(context, n),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        backgroundColor: brandGold.withValues(alpha: 0.2),
                        child: Icon(n.pinned ? Icons.push_pin : Icons.campaign, color: const Color(0xFF8A6A12)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(n.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                            if (n.text.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(n.text, maxLines: 3, overflow: TextOverflow.ellipsis),
                              ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _tag(context, Icons.people_outline, _audience(n.to)),
                                _tag(context, Icons.schedule, fmtDate(n.date)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: "O'chirish",
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (await confirm(context, "\"${n.title}\" e'loni o'chirilsinmi?")) {
                            store.notices.remove(n);
                            await store.save();
                          }
                        },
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

  Widget _tag(BuildContext context, IconData i, String t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: Theme.of(context).hintColor.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: 13, color: Theme.of(context).hintColor),
        const SizedBox(width: 4),
        Text(t, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
      ],
    ),
  );
}

Future<void> editNotice(BuildContext context, Notice? n) async {
  final title = TextEditingController(text: n?.title);
  final text = TextEditingController(text: n?.text);
  var to = n?.to ?? 'all';
  var pinned = n?.pinned ?? false;
  final groups = store.groups.where((g) => !g.archived).toList()..sort((a, b) => a.name.compareTo(b.name));
  if (!noticeAudiences.containsKey(to) && store.group(to) == null) to = 'all';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(n == null ? "Yangi e'lon" : "E'lonni tahrirlash"),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  autofocus: n == null,
                  decoration: const InputDecoration(labelText: 'Sarlavha'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: text,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(labelText: 'Matn'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: to,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kimga'),
                  items: [
                    for (final e in noticeAudiences.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                    for (final g in groups) DropdownMenuItem(value: g.id, child: Text('Guruh: ${g.name}')),
                  ],
                  onChanged: (v) => set(() => to = v ?? 'all'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: pinned,
                  onChanged: (v) => set(() => pinned = v),
                  title: const Text('Qadab qo\'yish (doim tepada)'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor')),
          FilledButton(
            onPressed: () => title.text.trim().isEmpty ? null : Navigator.pop(ctx, true),
            child: const Text('Saqlash'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || title.text.trim().isEmpty) return;
  final x = n ?? Notice(id: newId(), title: '');
  x
    ..title = title.text.trim()
    ..text = text.text.trim()
    ..to = to
    ..pinned = pinned;
  if (n == null) store.notices.add(x);
  await store.save();
  if (context.mounted) toast(context, "E'lon saqlandi. Ilovalarda bir necha daqiqada ko'rinadi.");
}

// ===================================================== global search

class GlobalSearch extends SearchDelegate<void> {
  GlobalSearch() : super(searchFieldLabel: "O'quvchi, telefon, guruh...");

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty) IconButton(icon: const Icon(Icons.clear), onPressed: () => query = ''),
  ];

  @override
  Widget buildLeading(BuildContext context) =>
      IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => close(context, null));

  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);

  @override
  Widget buildSuggestions(BuildContext context) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return const Empty("Ism, telefon raqam yoki guruh nomini yozing");
    }
    final digits = q.replaceAll(RegExp(r'\D'), '');
    bool phone(String p) => digits.length >= 3 && p.replaceAll(RegExp(r'\D'), '').contains(digits);
    final studs =
        store.students
            .where((s) => s.name.toLowerCase().contains(q) || phone(s.phone) || phone(s.parentPhone))
            .take(40)
            .toList()
          ..sort((a, b) => a.archived == b.archived ? a.name.compareTo(b.name) : (a.archived ? 1 : -1));
    final groups = store.groups.where((g) => g.name.toLowerCase().contains(q)).take(10).toList();
    final teachers = store.teachers.where((t) => t.name.toLowerCase().contains(q) || phone(t.phone)).toList();
    final leads = store.leads.where((l) => l.name.toLowerCase().contains(q) || phone(l.phone)).take(10).toList();
    if (studs.isEmpty && groups.isEmpty && teachers.isEmpty && leads.isEmpty) {
      return const Empty('Hech narsa topilmadi');
    }
    Widget head(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        t,
        style: const TextStyle(fontWeight: FontWeight.w800, color: brand),
      ),
    );
    void go(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    return ListView(
      children: [
        if (studs.isNotEmpty) head("O'quvchilar (${studs.length})"),
        for (final s in studs)
          ListTile(
            leading: StudentAvatar(s),
            title: Text(s.name),
            subtitle: Text(
              [
                if (s.archived) 'Arxiv',
                s.phone,
                s.enrollments.where((e) => e.end == null).map((e) => store.group(e.groupId)?.name ?? '').join(', '),
              ].where((e) => e.isNotEmpty).join('  •  '),
            ),
            trailing: BalanceChip(store.balance(s)),
            onTap: () => go(StudentDetailPage(s.id)),
          ),
        if (groups.isNotEmpty) head('Guruhlar'),
        for (final g in groups)
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.groups)),
            title: Text(g.name),
            subtitle: Text("${store.studentsOf(g.id).length} o'quvchi  •  ${store.teacher(g.teacherId)?.name ?? ''}"),
            onTap: () => go(GroupDetailPage(g.id)),
          ),
        if (teachers.isNotEmpty) head("O'qituvchilar"),
        for (final t in teachers)
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(t.name),
            subtitle: Text(t.phone),
            trailing: t.phone.isEmpty
                ? null
                : IconButton(icon: const Icon(Icons.call), onPressed: () => callPhone(context, t.phone)),
          ),
        if (leads.isNotEmpty) head('Lidlar'),
        for (final l in leads)
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person_search)),
            title: Text(l.name),
            subtitle: Text([l.phone, l.status].where((e) => e.isNotEmpty).join('  •  ')),
            onTap: () => editLead(context, l),
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

void openSearch(BuildContext context) => showSearch(context: context, delegate: GlobalSearch());

// ===================================================== debt reminder to everyone

/// Opens the SMS app with all debtors' numbers (phones), or copies the list on Windows.
Future<void> remindAllDebtors(BuildContext context) async {
  final list = store.debtors.where((s) => (s.phone.isNotEmpty ? s.phone : s.parentPhone).isNotEmpty).toList();
  if (list.isEmpty) {
    toast(context, "Telefon raqami bor qarzdor yo'q");
    return;
  }
  final text =
      "Assalomu alaykum! ${store.centerName} o'quv markazi: oylik to'lov muddati o'tdi. "
      "Iltimos, to'lovni amalga oshiring. Rahmat!";
  if (!await confirm(context, "${list.length} ta qarzdorga eslatma SMS tayyorlansinmi?\n\n\"$text\"")) return;
  if (!context.mounted) return;
  final nums = list.map((s) => intlPhone(s.phone.isNotEmpty ? s.phone : s.parentPhone)).join(',');
  await smsMany(context, nums, text);
}
