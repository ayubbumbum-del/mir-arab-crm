import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data.dart';
import 'extras.dart';
import 'main.dart' show store;
import 'mobile.dart';
import 'portal.dart';
import 'screens.dart';
import 'sync.dart' show defaultDbUrl;
import 'theme.dart';

// ===================================================== local storage for the two apps

class AppBox {
  final String name;
  AppBox(this.name);
  Map<String, dynamic> data = {};
  File? _f;

  Future<void> load() async {
    try {
      final dir = await getApplicationSupportDirectory();
      _f = File('${dir.path}${Platform.pathSeparator}$name.json');
      if (await _f!.exists()) data = Map<String, dynamic>.from(jsonDecode(await _f!.readAsString()));
    } catch (_) {}
  }

  Future<void> save() async {
    try {
      await _f?.writeAsString(jsonEncode(data));
    } catch (_) {}
  }
}

final _dark = ValueNotifier(false);

Widget portalApp({required String title, required Widget home}) => ValueListenableBuilder(
      valueListenable: _dark,
      builder: (_, dark, _) => MaterialApp(
        title: title,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        home: home,
      ),
    );

String _ago(DateTime? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'hozirgina';
  if (d.inHours < 1) return '${d.inMinutes} daqiqa oldin';
  if (d.inDays < 1) return '${d.inHours} soat oldin';
  return fmtDate(t);
}

// ===================================================== code login (shared)

class CodeLoginPage extends StatefulWidget {
  final String title, subtitle;
  final IconData icon;
  final Future<String?> Function(String code) onSubmit; // returns an error or null
  const CodeLoginPage({super.key, required this.title, required this.subtitle, required this.icon, required this.onSubmit});
  @override
  State<CodeLoginPage> createState() => _CodeLoginPageState();
}

class _CodeLoginPageState extends State<CodeLoginPage> {
  final ctl = TextEditingController();
  String? error;
  bool busy = false;

  Future<void> _go() async {
    final code = cleanCode(ctl.text);
    if (code.isEmpty) {
      setState(() => error = "Kod $codeLength ta belgidan iborat bo'lishi kerak");
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final e = await widget.onSubmit(code);
    if (mounted) {
      setState(() {
        busy = false;
        error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: headerGradient),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: brandGold,
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [BoxShadow(color: brandGold.withValues(alpha: 0.4), blurRadius: 24)],
                      ),
                      child: Icon(widget.icon, size: 44, color: brandDark),
                    ),
                    const SizedBox(height: 20),
                    Text(widget.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    Text(widget.subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 28),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          const Text('Shaxsiy kodingiz', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          const SizedBox(height: 4),
                          Text("Kodni markaz administratoridan oling", style: TextStyle(color: Theme.of(context).hintColor)),
                          const SizedBox(height: 14),
                          TextField(
                            controller: ctl,
                            textAlign: TextAlign.center,
                            textCapitalization: TextCapitalization.characters,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 3),
                            decoration: InputDecoration(
                              hintText: 'XXXXX-XXXXX',
                              hintStyle: TextStyle(color: Theme.of(context).hintColor.withValues(alpha: 0.35)),
                              errorText: error,
                            ),
                            onSubmitted: (_) => _go(),
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: busy ? null : _go,
                            icon: busy
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.login),
                            label: const Text('Kirish'),
                          ),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Dark header used by both apps.
class AppHeader extends StatelessWidget {
  final String title, subtitle;
  final Widget? trailing;
  final Widget? bottom;
  const AppHeader({super.key, required this.title, required this.subtitle, this.trailing, this.bottom});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(gradient: headerGradient),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(subtitle, style: const TextStyle(color: brandGold, fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(title,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1.2)),
                  ]),
                ),
                ?trailing,
              ]),
              if (bottom != null) ...[const SizedBox(height: 16), Padding(padding: const EdgeInsets.only(right: 12), child: bottom)],
            ]),
          ),
        ),
      );
}

Widget _menu(BuildContext context, {required VoidCallback onRefresh, required VoidCallback onLogout}) =>
    PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, color: Colors.white),
      onSelected: (v) async {
        if (v == 'refresh') onRefresh();
        if (v == 'dark') _dark.value = !_dark.value;
        if (v == 'logout' && await confirm(context, 'Ilovadan chiqilsinmi? Qayta kirish uchun kod kerak bo\'ladi.')) {
          onLogout();
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'refresh', child: ListTile(leading: Icon(Icons.refresh), title: Text('Yangilash'))),
        PopupMenuItem(
            value: 'dark',
            child: ListTile(
                leading: Icon(_dark.value ? Icons.light_mode : Icons.dark_mode),
                title: Text(_dark.value ? "Yorug' rejim" : "Qorong'i rejim"))),
        const PopupMenuItem(value: 'logout', child: ListTile(leading: Icon(Icons.logout), title: Text('Chiqish'))),
      ],
    );

Widget _section(BuildContext context, String t, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(children: [
        Expanded(
            child: Text(t, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
        ?trailing,
      ]),
    );

// ===================================================== STUDENT APP

class StudentApp extends StatefulWidget {
  final PortalClient client;
  final AppBox box;
  const StudentApp({super.key, required this.client, required this.box});
  @override
  State<StudentApp> createState() => _StudentAppState();
}

class _StudentAppState extends State<StudentApp> {
  String get code => widget.box.data['code'] ?? '';
  Map<String, dynamic>? get doc => (widget.box.data['doc'] as Map?)?.cast<String, dynamic>();
  DateTime? get at => DateTime.tryParse(widget.box.data['at'] ?? '');
  bool loading = false;
  String? error;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (code.isNotEmpty) refresh();
    _t = Timer.periodic(const Duration(minutes: 2), (_) {
      if (code.isNotEmpty) refresh();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<String?> login(String c) async {
    try {
      final d = await widget.client.student(c);
      if (d == null) return "Bunday kod topilmadi. Kodni tekshiring.";
      widget.box.data = {'code': c, 'doc': d, 'at': DateTime.now().toIso8601String()};
      await widget.box.save();
      setState(() {});
      return null;
    } catch (e) {
      return e is SocketException ? "Internet yo'q" : '$e';
    }
  }

  Future<void> refresh() async {
    setState(() => loading = true);
    try {
      final d = await widget.client.student(code);
      if (d == null) {
        error = "Kod bekor qilingan. Markazdan yangi kod oling.";
      } else {
        widget.box.data['doc'] = d;
        widget.box.data['at'] = DateTime.now().toIso8601String();
        await widget.box.save();
        error = null;
      }
    } catch (e) {
      error = e is SocketException || e is TimeoutException ? "Internet yo'q, oxirgi ma'lumot ko'rsatilmoqda" : '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> logout() async {
    widget.box.data = {};
    await widget.box.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (code.isEmpty || doc == null) {
      return CodeLoginPage(
        title: "Mir Arab O'quvchi",
        subtitle: "To'lovlaringiz, darslaringiz va davomatingiz bir joyda",
        icon: Icons.school,
        onSubmit: login,
      );
    }
    final d = doc!;
    final bal = (d['balance'] as num? ?? 0).toInt();
    final groups = (d['groups'] as List? ?? []).cast<Map>();
    final pays = (d['payments'] as List? ?? []).cast<Map>();
    final marks = (d['marks'] as List? ?? []).cast<Map>();
    final att = (d['att'] as Map? ?? {});
    final now = DateTime.now();
    final today = groups.where((g) => (g['weekdays'] as List? ?? []).contains(now.weekday)).toList();
    int pct(num came, num missed) => came + missed == 0 ? -1 : (came * 100 / (came + missed)).round();
    final mPct = pct(att['monthCame'] ?? 0, att['monthMissed'] ?? 0);
    final aPct = pct(att['came'] ?? 0, att['missed'] ?? 0);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(padding: EdgeInsets.zero, children: [
          AppHeader(
            subtitle: '${d['center'] ?? ''}',
            title: '${d['name'] ?? ''}',
            trailing: _menu(context, onRefresh: refresh, onLogout: logout),
            bottom: _balanceCard(bal, d),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (loading) const LinearProgressIndicator(),
              if (error != null)
                Card(
                  color: Colors.orange.withValues(alpha: 0.15),
                  child: Padding(padding: const EdgeInsets.all(12), child: Text(error!)),
                ),
              if (today.isNotEmpty) ...[
                _section(context, 'Bugun darsingiz bor'),
                for (final g in today)
                  Card(
                    color: brandGold.withValues(alpha: 0.16),
                    child: ListTile(
                      leading: const CircleAvatar(backgroundColor: brandGold, child: Icon(Icons.alarm, color: brandDark)),
                      title: Text('${g['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text([
                        if ('${g['time']}'.isNotEmpty) 'Soat ${g['time']}',
                        if ('${g['room'] ?? ''}'.isNotEmpty) 'Xona: ${g['room']}',
                        if ('${g['teacher']}'.isNotEmpty) '${g['teacher']}',
                      ].join('  •  ')),
                    ),
                  ),
              ],
              _section(context, 'Davomat'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    Row(children: [
                      Expanded(child: _ring(context, mPct, uzMonths[now.month - 1], att['monthMissed'] ?? 0)),
                      Expanded(child: _ring(context, aPct, 'Jami', att['missed'] ?? 0)),
                    ]),
                    if (marks.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Wrap(spacing: 5, runSpacing: 5, children: [
                        for (final m in marks.take(24))
                          Tooltip(
                            message: '${m['date']} • ${m['group']}',
                            child: Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: (m['came'] == true ? Colors.green : Colors.red).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text('${m['date']}'.split('-').last,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                      color: m['came'] == true ? Colors.green.shade800 : Colors.red.shade800)),
                            ),
                          ),
                      ]),
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text("Hali davomat belgilanmagan", style: TextStyle(color: Theme.of(context).hintColor)),
                      ),
                  ]),
                ),
              ),
              _section(context, 'Guruhlarim'),
              if (groups.isEmpty) const Empty("Guruh yo'q"),
              for (final g in groups)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: courseColor('${g['course']}'.isEmpty ? '${g['name']}' : '${g['course']}'),
                            borderRadius: BorderRadius.circular(14)),
                        child: Text(RegExp(r'\d+').firstMatch('${g['name']}')?.group(0) ?? '•',
                            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${g['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                          if ('${g['teacher']}'.isNotEmpty)
                            Text("O'qituvchi: ${g['teacher']}", style: TextStyle(color: Theme.of(context).hintColor)),
                          Text(
                              [
                                weekdaysText((g['weekdays'] as List? ?? []).map((e) => (e as num).toInt()).toList()),
                                '${g['time']}',
                              ].where((e) => e.isNotEmpty).join('  '),
                              style: TextStyle(color: Theme.of(context).hintColor)),
                        ]),
                      ),
                      if ((g['price'] as num? ?? 0) > 0)
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(money(g['price'] as num), style: const TextStyle(fontWeight: FontWeight.w800)),
                          Text('oyiga', style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
                        ]),
                    ]),
                  ),
                ),
              _section(context, "To'lovlar tarixi"),
              if (pays.isEmpty) const Empty("Hali to'lov yo'q"),
              if (pays.isNotEmpty)
                Card(
                  child: Column(children: [
                    for (final p in pays)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.green.withValues(alpha: 0.12),
                          child: Icon(Icons.check, color: Colors.green.shade700),
                        ),
                        title: Text(money(p['amount'] as num), style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text([
                          fmtDate(DateTime.parse('${p['date']}')),
                          '${p['method']}',
                          '${p['group']}',
                        ].where((e) => e.isNotEmpty).join('  •  ')),
                      ),
                  ]),
                ),
              const SizedBox(height: 14),
              Text('Yangilangan: ${_ago(at)}',
                  textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _balanceCard(int bal, Map d) {
    final debt = bal < 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: debt ? Colors.redAccent : brandGold,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(debt ? Icons.priority_high : Icons.verified, color: debt ? Colors.white : brandDark),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(debt ? "To'lanishi kerak" : (bal > 0 ? 'Oldindan to\'langan' : "Qarzingiz yo'q"),
                style: const TextStyle(color: Colors.white70)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(money(bal.abs()),
                  style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
            ),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          const Text("To'langan", style: TextStyle(color: Colors.white54, fontSize: 11)),
          Text(money(d['paid'] as num? ?? 0),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
      ]),
    );
  }

  Widget _ring(BuildContext context, int pct, String label, num missed) => Column(children: [
        SizedBox(
          width: 86,
          height: 86,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: pct < 0 ? 0 : pct / 100,
                strokeWidth: 9,
                strokeCap: StrokeCap.round,
                backgroundColor: Colors.grey.withValues(alpha: 0.15),
                valueColor: AlwaysStoppedAnimation(pct >= 80 || pct < 0 ? brand : Colors.orange.shade700),
              ),
            ),
            Text(pct < 0 ? '—' : '$pct%', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          ]),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text('Qoldirgan: $missed', style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
      ]);
}

// ===================================================== TEACHER APP

class TeacherApp extends StatefulWidget {
  final PortalClient client;
  final AppBox box;
  const TeacherApp({super.key, required this.client, required this.box});
  @override
  State<TeacherApp> createState() => _TeacherAppState();
}

class _TeacherAppState extends State<TeacherApp> {
  String get code => widget.box.data['code'] ?? '';
  Map<String, dynamic>? get info => (widget.box.data['info'] as Map?)?.cast<String, dynamic>();
  /// marks saved here but not yet sent
  Map<String, Map<String, bool>> get pending =>
      ((widget.box.data['pending'] as Map?) ?? {}).map((k, v) => MapEntry('$k', (v as Map).map((a, b) => MapEntry('$a', b == true))));
  set pending(Map<String, Map<String, bool>> v) => widget.box.data['pending'] = v;
  bool loading = false;
  String? error;
  Timer? _t;
  Map<String, String> _base = {}; // attendance key -> json, as loaded into the store

  @override
  void initState() {
    super.initState();
    store.onChanged = _onLocalChange;
    if (info != null) _fill();
    if (code.isNotEmpty) refresh();
    _t = Timer.periodic(const Duration(minutes: 1), (_) {
      if (code.isNotEmpty) refresh();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  /// Puts the teacher's data into the shared store, so the normal attendance screens work.
  void _fill() {
    final i = info!;
    store.centerName = '${i['center'] ?? store.centerName}';
    store.teachers = [Teacher(id: '${i['id'] ?? 't'}', name: '${i['name'] ?? ''}')];
    store.groups = [for (final g in (i['groups'] as List? ?? [])) Group.fromJson(g as Map)];
    store.students = [
      for (final s in (i['students'] as List? ?? []))
        Student(
          id: '${s['id']}',
          name: '${s['name']}',
          enrollments: [for (final g in (s['groups'] as List? ?? [])) Enrollment(groupId: '$g', start: '2000-01')],
        ),
    ];
    final att = <String, Map<String, bool>>{
      for (final e in ((i['attendance'] as Map?) ?? {}).entries)
        '${e.key}': (e.value as Map).map((a, b) => MapEntry('$a', b == true)),
    };
    pending.forEach((k, v) => att[k] = {...?att[k], ...v});
    store.attendance = att;
    _base = {for (final e in att.entries) e.key: jsonEncode(e.value)};
    store.save(fromSync: true);
  }

  void _onLocalChange() {
    final p = pending;
    for (final e in store.attendance.entries) {
      final j = jsonEncode(e.value);
      if (_base[e.key] != j) {
        p[e.key] = Map.of(e.value);
        _base[e.key] = j;
      }
    }
    pending = p;
    widget.box.save();
    _send();
  }

  Future<void> _send() async {
    final p = pending;
    if (p.isEmpty) return;
    try {
      await widget.client.sendMarks(code, p);
      final now = pending;
      p.forEach((k, v) {
        if (jsonEncode(now[k]) == jsonEncode(v)) now.remove(k);
      });
      pending = now;
      await widget.box.save();
      error = null;
    } catch (e) {
      error = "Internet yo'q: davomat telefonda saqlandi, keyin yuboriladi";
    }
    if (mounted) setState(() {});
  }

  Future<String?> login(String c) async {
    try {
      final d = await widget.client.teacher(c);
      if (d == null) return 'Bunday kod topilmadi. Kodni tekshiring.';
      widget.box.data = {'code': c, 'info': d, 'at': DateTime.now().toIso8601String(), 'pending': {}};
      await widget.box.save();
      _fill();
      setState(() {});
      return null;
    } catch (e) {
      return e is SocketException ? "Internet yo'q" : '$e';
    }
  }

  Future<void> refresh() async {
    if (mounted) setState(() => loading = true);
    await _send();
    try {
      final d = await widget.client.teacher(code);
      if (d == null) {
        error = 'Kod bekor qilingan. Markazdan yangi kod oling.';
      } else {
        widget.box.data['info'] = d;
        widget.box.data['at'] = DateTime.now().toIso8601String();
        await widget.box.save();
        _fill();
        if (pending.isEmpty) error = null;
      }
    } catch (e) {
      error ??= "Internet yo'q, oxirgi ma'lumot ko'rsatilmoqda";
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> logout() async {
    widget.box.data = {};
    await widget.box.save();
    store.groups = [];
    store.students = [];
    store.attendance = {};
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (code.isEmpty || info == null) {
      return CodeLoginPage(
        title: 'Mir Arab Ustoz',
        subtitle: 'Guruhlaringiz va kunlik davomat',
        icon: Icons.co_present,
        onSubmit: login,
      );
    }
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final now = DateTime.now();
        final dk = dayKey(now);
        final groups = [...store.groups]..sort((a, b) => a.time.compareTo(b.time));
        final todays = groups.where((g) => g.weekdays.contains(now.weekday)).toList();
        final done = todays.where((g) => store.attendance.containsKey('${g.id}|$dk')).length;
        final waiting = pending.length;

        Widget tile(Group g) {
          final m = store.attendance['${g.id}|$dk'];
          final absent = m == null ? 0 : m.values.where((v) => !v).length;
          final isToday = g.weekdays.contains(now.weekday);
          return GroupTile(
            g,
            lines: [
              [weekdaysText(g.weekdays), g.time].where((e) => e.isNotEmpty).join(' '),
              "${store.studentsOf(g.id).length} o'quvchi",
            ],
            badge: !isToday
                ? null
                : (m == null ? 'Belgilanmagan' : (absent == 0 ? 'Hammasi keldi ✓' : 'Kelmadi: $absent')),
            badgeColor: m == null ? Colors.orange.shade800 : (absent == 0 ? Colors.green.shade700 : Colors.red.shade700),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AttendancePage(g.id))),
            corner: IconButton(
              tooltip: 'Haftalik jurnal',
              icon: const Icon(Icons.table_chart_outlined, size: 22),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WeeklyJournalPage(g.id))),
            ),
          );
        }

        return Scaffold(
          body: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(padding: EdgeInsets.zero, children: [
              AppHeader(
                subtitle: store.centerName,
                title: 'Assalomu alaykum,\n${info!['name']}',
                trailing: _menu(context, onRefresh: refresh, onLogout: logout),
                bottom: Row(children: [
                  _chip(Icons.today, '${uzWeekdaysShort[now.weekday - 1]}, ${fmtDate(now).substring(0, 5)}'),
                  const SizedBox(width: 8),
                  if (todays.isNotEmpty) _chip(Icons.fact_check, 'Davomat: $done / ${todays.length}'),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (loading) const LinearProgressIndicator(),
                  if (error != null || waiting > 0)
                    Card(
                      color: Colors.orange.withValues(alpha: 0.15),
                      child: ListTile(
                        leading: const Icon(Icons.cloud_upload_outlined),
                        title: Text(error ?? 'Yuborilmoqda...'),
                        subtitle: waiting > 0 ? Text('Yuborilmagan: $waiting ta dars') : null,
                        trailing: IconButton(icon: const Icon(Icons.refresh), onPressed: refresh),
                      ),
                    ),
                  _section(context, 'Bugungi darslar'),
                  if (todays.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Text("Bugun darsingiz yo'q. Dam oling! 🌿",
                            style: TextStyle(color: Theme.of(context).hintColor)),
                      ),
                    )
                  else
                    TileGrid(children: [for (final g in todays) tile(g)]),
                  if (groups.isEmpty) const Empty("Sizga hali guruh biriktirilmagan"),
                  if (groups.length > todays.length) ...[
                    _section(context, todays.isEmpty ? 'Guruhlarim' : 'Boshqa guruhlarim'),
                    TileGrid(children: [for (final g in groups.where((g) => !todays.contains(g))) tile(g)]),
                  ],
                  const SizedBox(height: 14),
                  Text('Yangilangan: ${_ago(DateTime.tryParse(widget.box.data['at'] ?? ''))}',
                      textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _chip(IconData i, String t) => Flexible(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, color: brandGold, size: 18),
            const SizedBox(width: 6),
            Flexible(
                child: Text(t,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))),
          ]),
        ),
      );
}

PortalClient defaultPortalClient() => PortalClient(defaultDbUrl);
