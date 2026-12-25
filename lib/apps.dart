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

  int tab = 0;

  @override
  Widget build(BuildContext context) {
    if (code.isEmpty || doc == null) {
      return CodeLoginPage(
        title: "Mir Arab O'quvchi",
        subtitle: "To'lovlaringiz, darslaringiz, baholaringiz va davomatingiz bir joyda",
        icon: Icons.school,
        onSubmit: login,
      );
    }
    final d = doc!;
    final pages = [_home, _lessons, _payments, _profile];
    final journal = (d['journal'] as List? ?? []).cast<Map>();
    final yesterday = dayKey(DateTime.now().subtract(const Duration(days: 1)));
    final newHw = journal.where((j) => '${j['hw'] ?? ''}'.isNotEmpty && '${j['date']}'.compareTo(yesterday) >= 0).length;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(key: ValueKey(tab), padding: EdgeInsets.zero, children: [
          ...pages[tab](context, d),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 0, 24),
            child: Text('Yangilangan: ${_ago(at)}',
                textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)),
          ),
        ]),
      ),
      bottomNavigationBar: PillNavBar(
        selected: tab,
        onTap: (i) => setState(() => tab = i),
        items: [
          const PillNavItem(Icons.home_outlined, Icons.home, 'Asosiy'),
          PillNavItem(Icons.menu_book_outlined, Icons.menu_book, 'Darslar', badge: newHw > 0 && tab != 1 ? '!' : null),
          const PillNavItem(Icons.account_balance_wallet_outlined, Icons.account_balance_wallet, "To'lov"),
          const PillNavItem(Icons.person_outline, Icons.person, 'Profil'),
        ],
      ),
    );
  }

  Widget _status() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (loading) const LinearProgressIndicator(),
        if (error != null)
          Card(
            color: Colors.orange.withValues(alpha: 0.15),
            child: Padding(padding: const EdgeInsets.all(12), child: Text(error!)),
          ),
      ]);

  Widget _body(List<Widget> children) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_status(), ...children]),
      );

  static int _pct(num came, num missed) => came + missed == 0 ? -1 : (came * 100 / (came + missed)).round();

  static String _avgGrade(List<Map> journal) {
    final g = [for (final j in journal) if (j['grade'] is num) (j['grade'] as num).toInt()];
    if (g.isEmpty) return '—';
    return (g.reduce((a, b) => a + b) / g.length).toStringAsFixed(1);
  }

  // ---------------------------------------------------------------- tab: home
  List<Widget> _home(BuildContext context, Map<String, dynamic> d) {
    final bal = (d['balance'] as num? ?? 0).toInt();
    final groups = (d['groups'] as List? ?? []).cast<Map>();
    final journal = (d['journal'] as List? ?? []).cast<Map>();
    final notices = (d['notices'] as List? ?? []).cast<Map>();
    final att = (d['att'] as Map? ?? {});
    final now = DateTime.now();
    final today = groups.where((g) => (g['weekdays'] as List? ?? []).contains(now.weekday)).toList()
      ..sort((a, b) => '${a['time']}'.compareTo('${b['time']}'));
    final hw = journal.where((j) => '${j['hw'] ?? ''}'.isNotEmpty).firstOrNull;
    final mPct = _pct(att['monthCame'] ?? 0, att['monthMissed'] ?? 0);
    // names are written "Surname Name": greet by the given name
    final parts = '${d['name'] ?? ''}'.trim().split(RegExp(r'\s+'));
    final first = parts.length >= 2 ? parts[1] : parts.first;
    return [
      AppHeader(
        subtitle: '${d['center'] ?? ''}',
        title: 'Assalomu alaykum,\n$first!',
        trailing: _menu(context, onRefresh: refresh, onLogout: logout),
        bottom: _balanceCard(bal, d),
      ),
      _body([
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: _stat(context, Icons.fact_check, mPct < 0 ? '—' : '$mPct%', 'Davomat', brand)),
          const SizedBox(width: 8),
          Expanded(child: _stat(context, Icons.star, _avgGrade(journal), "O'rtacha baho", const Color(0xFFB7791F))),
          const SizedBox(width: 8),
          Expanded(child: _stat(context, Icons.groups, '${groups.length}', 'Guruh', const Color(0xFF3949AB))),
        ]),
        if (notices.isNotEmpty) ...[
          _section(context, "E'lonlar"),
          for (final n in notices.take(3)) _noticeCard(context, n),
        ],
        _section(context, today.isEmpty ? 'Bugun dars yo\'q' : 'Bugungi darslar'),
        if (today.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_nextLesson(groups), style: TextStyle(color: Theme.of(context).hintColor)),
            ),
          ),
        for (final g in today) _todayCard(context, g),
        if (hw != null) ...[
          _section(context, 'Oxirgi uyga vazifa',
              trailing: TextButton(onPressed: () => setState(() => tab = 1), child: const Text('Hammasi'))),
          _lessonCard(context, hw, highlight: true),
        ],
      ]),
    ];
  }

  String _nextLesson(List<Map> groups) {
    final now = DateTime.now();
    for (var i = 1; i <= 7; i++) {
      final day = now.add(Duration(days: i));
      final g = groups.where((g) => (g['weekdays'] as List? ?? []).contains(day.weekday)).toList()
        ..sort((a, b) => '${a['time']}'.compareTo('${b['time']}'));
      if (g.isNotEmpty) {
        final when = i == 1 ? 'Ertaga' : uzWeekdays[day.weekday - 1];
        return 'Keyingi dars: $when${'${g.first['time']}'.isEmpty ? '' : ', soat ${g.first['time']}'} — ${g.first['name']}';
      }
    }
    return 'Dam oling! 🌿';
  }

  Widget _stat(BuildContext context, IconData i, String v, String label, Color c) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          child: Column(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(i, color: c, size: 20),
            ),
            const SizedBox(height: 8),
            FittedBox(child: Text(v, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor)),
          ]),
        ),
      );

  Widget _noticeCard(BuildContext context, Map n) => Card(
        color: brandGold.withValues(alpha: 0.13),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(n['pinned'] == true ? Icons.push_pin : Icons.campaign, color: const Color(0xFF8A6A12)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${n['title']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                if ('${n['text'] ?? ''}'.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 3), child: Text('${n['text']}')),
                const SizedBox(height: 4),
                Text(_ago(DateTime.tryParse('${n['date']}')),
                    style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor)),
              ]),
            ),
          ]),
        ),
      );

  Widget _todayCard(BuildContext context, Map g) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 58,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(color: brandGold, borderRadius: BorderRadius.circular(16)),
              child: Column(children: [
                const Icon(Icons.alarm, color: brandDark, size: 20),
                Text('${g['time']}'.isEmpty ? '—' : '${g['time']}',
                    style: const TextStyle(color: brandDark, fontWeight: FontWeight.w900)),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${g['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                if ('${g['teacher']}'.isNotEmpty)
                  Text('${g['teacher']}', style: TextStyle(color: Theme.of(context).hintColor)),
                if ('${g['room'] ?? ''}'.isNotEmpty)
                  Text('Xona: ${g['room']}', style: TextStyle(color: Theme.of(context).hintColor)),
              ]),
            ),
          ]),
        ),
      );

  Widget _lessonCard(BuildContext context, Map j, {bool highlight = false}) {
    final date = DateTime.tryParse('${j['date']}');
    final came = j['came'];
    final grade = j['grade'] is num ? (j['grade'] as num).toInt() : null;
    final hint = Theme.of(context).hintColor;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (date != null)
              Container(
                width: 46,
                padding: const EdgeInsets.symmetric(vertical: 5),
                decoration: BoxDecoration(color: brand.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                child: Column(children: [
                  Text('${date.day}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: brand)),
                  Text(uzMonths[date.month - 1].substring(0, 3), style: const TextStyle(fontSize: 11, color: brand)),
                ]),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${j['topic'] ?? j['group']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                Text(
                    [if (date != null) uzWeekdays[date.weekday - 1], if (j['topic'] != null) '${j['group']}']
                        .join('  •  '),
                    style: TextStyle(color: hint, fontSize: 12.5)),
              ]),
            ),
            if (came != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (came == true ? Colors.green : Colors.red).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(came == true ? 'Keldi' : 'Kelmadi',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: came == true ? Colors.green.shade800 : Colors.red.shade800)),
              ),
            if (grade != null) ...[const SizedBox(width: 6), GradeButton(grade, size: 34)],
          ]),
          if ('${j['hw'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (highlight ? brandGold : brand).withValues(alpha: highlight ? 0.16 : 0.07),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.assignment_outlined, size: 18, color: brand),
                const SizedBox(width: 8),
                Expanded(child: Text('${j['hw']}', style: const TextStyle(height: 1.35))),
              ]),
            ),
          ],
          if ('${j['note'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.chat_bubble_outline, size: 15, color: hint),
              const SizedBox(width: 6),
              Expanded(child: Text('${j['note']}', style: TextStyle(color: hint, fontStyle: FontStyle.italic))),
            ]),
          ],
        ]),
      ),
    );
  }

  // ---------------------------------------------------------------- tab: lessons
  List<Widget> _lessons(BuildContext context, Map<String, dynamic> d) {
    final journal = (d['journal'] as List? ?? []).cast<Map>();
    final grades = [for (final j in journal) if (j['grade'] is num) (j['grade'] as num).toInt()];
    return [
      AppHeader(
        subtitle: 'Darslar jurnali',
        title: 'Mavzular, vazifalar\nva baholar',
        trailing: _menu(context, onRefresh: refresh, onLogout: logout),
        bottom: Row(children: [
          _headChip(Icons.star, "O'rtacha: ${_avgGrade(journal)}"),
          const SizedBox(width: 8),
          _headChip(Icons.grade, 'Baholar: ${grades.length}'),
        ]),
      ),
      _body([
        const SizedBox(height: 8),
        if (journal.isEmpty) const Empty("Hali darslar yozilmagan"),
        for (final j in journal) _lessonCard(context, j),
      ]),
    ];
  }

  Widget _headChip(IconData i, String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, color: brandGold, size: 18),
          const SizedBox(width: 6),
          Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
      );

  // ---------------------------------------------------------------- tab: payments
  List<Widget> _payments(BuildContext context, Map<String, dynamic> d) {
    final bal = (d['balance'] as num? ?? 0).toInt();
    final pays = (d['payments'] as List? ?? []).cast<Map>();
    final groups = (d['groups'] as List? ?? []).cast<Map>();
    final monthly = groups.fold<num>(0, (a, g) => a + (g['price'] as num? ?? 0));
    return [
      AppHeader(
        subtitle: "To'lovlar",
        title: 'Hisobingiz',
        trailing: _menu(context, onRefresh: refresh, onLogout: logout),
        bottom: _balanceCard(bal, d),
      ),
      _body([
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
              child: _stat(context, Icons.calendar_month, money(monthly), "Oylik to'lov", const Color(0xFF3949AB))),
          const SizedBox(width: 8),
          Expanded(child: _stat(context, Icons.payments, money(d['paid'] as num? ?? 0), "Jami to'langan", brand)),
        ]),
        if (bal < 0)
          Card(
            color: Colors.red.withValues(alpha: 0.08),
            margin: const EdgeInsets.only(top: 12),
            child: ListTile(
              leading: Icon(Icons.info_outline, color: Colors.red.shade700),
              title: Text("${money(-bal)} to'lashingiz kerak"),
              subtitle: const Text("To'lovni markazda naqd, karta, Click yoki Payme orqali qilishingiz mumkin."),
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
      ]),
    ];
  }

  // ---------------------------------------------------------------- tab: profile
  List<Widget> _profile(BuildContext context, Map<String, dynamic> d) {
    final groups = (d['groups'] as List? ?? []).cast<Map>();
    final marks = (d['marks'] as List? ?? []).cast<Map>();
    final att = (d['att'] as Map? ?? {});
    final now = DateTime.now();
    final mPct = _pct(att['monthCame'] ?? 0, att['monthMissed'] ?? 0);
    final aPct = _pct(att['came'] ?? 0, att['missed'] ?? 0);
    final name = '${d['name'] ?? ''}';
    final ini = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).take(2).map((e) => e[0]).join();
    return [
      AppHeader(
        subtitle: '${d['center'] ?? ''}',
        title: name,
        trailing: _menu(context, onRefresh: refresh, onLogout: logout),
        bottom: Row(children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: brandGold,
            child: Text(ini.toUpperCase(),
                style: const TextStyle(color: brandDark, fontSize: 22, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if ('${d['phone'] ?? ''}'.isNotEmpty)
                Text('${d['phone']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              Text('Kod: ${prettyCode(code).substring(0, 3)}••-•••••',
                  style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
            ]),
          ),
        ]),
      ),
      _body([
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
              ],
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
              ]),
            ),
          ),
        _section(context, 'Sozlamalar'),
        Card(
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined),
              title: const Text("Qorong'i rejim"),
              value: _dark.value,
              onChanged: (v) => setState(() => _dark.value = v),
            ),
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('Yangilash'),
              onTap: refresh,
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Chiqish'),
              onTap: () async {
                if (await confirm(context, "Ilovadan chiqilsinmi? Qayta kirish uchun kod kerak bo'ladi.")) logout();
              },
            ),
          ]),
        ),
      ]),
    ];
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
  Map<String, String> _baseL = {}; // lesson key -> json
  /// lesson keys changed here but not yet sent
  Set<String> get pendingL => {...((widget.box.data['pendingL'] as List?) ?? []).map((e) => '$e')};
  set pendingL(Set<String> v) => widget.box.data['pendingL'] = v.toList();
  Map<String, Lesson> get _savedL => ((widget.box.data['lessonsL'] as Map?) ?? {})
      .map((k, v) => MapEntry('$k', Lesson.fromJson(v as Map)));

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
    final ls = <String, Lesson>{
      for (final e in ((i['lessons'] as Map?) ?? {}).entries) '${e.key}': Lesson.fromJson(e.value as Map),
    };
    final saved = _savedL;
    for (final k in pendingL) {
      if (saved[k] == null || saved[k]!.isEmpty) {
        ls.remove(k);
      } else {
        ls[k] = saved[k]!;
      }
    }
    store.lessons = ls;
    _baseL = {for (final e in ls.entries) e.key: jsonEncode(e.value.toJson())};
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
    final pl = pendingL;
    final saved = _savedL;
    for (final k in {...store.lessons.keys, ..._baseL.keys}) {
      final j = jsonEncode(store.lessons[k]?.toJson() ?? {});
      if ((_baseL[k] ?? '{}') != j) {
        pl.add(k);
        saved[k] = store.lessons[k] ?? Lesson();
        _baseL[k] = j;
      }
    }
    pendingL = pl;
    widget.box.data['lessonsL'] = saved.map((k, v) => MapEntry(k, v.toJson()));
    widget.box.save();
    _send();
  }

  Future<void> _send() async {
    final p = pending;
    final pl = pendingL;
    if (p.isEmpty && pl.isEmpty) return;
    // send whole entries: the current attendance and lesson of every changed day
    final keys = {...p.keys, ...pl};
    final marks = {for (final k in keys) if ((store.attendance[k] ?? p[k]) != null) k: (store.attendance[k] ?? p[k])!};
    final saved = _savedL;
    final lessons = {
      for (final k in keys)
        if (pl.contains(k) || store.lessons[k] != null) k: (pl.contains(k) ? saved[k] : store.lessons[k]) ?? Lesson(),
    };
    try {
      await widget.client.sendMarks(code, marks, lessons: lessons);
      final now = pending;
      p.forEach((k, v) {
        if (jsonEncode(now[k]) == jsonEncode(v)) now.remove(k);
      });
      pending = now;
      final nowL = pendingL;
      final savedNow = _savedL;
      for (final k in pl) {
        if (jsonEncode(savedNow[k]?.toJson()) == jsonEncode(saved[k]?.toJson())) {
          nowL.remove(k);
          savedNow.remove(k);
        }
      }
      pendingL = nowL;
      widget.box.data['lessonsL'] = savedNow.map((k, v) => MapEntry(k, v.toJson()));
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
      widget.box.data = {'code': c, 'info': d, 'at': DateTime.now().toIso8601String(), 'pending': {}, 'pendingL': []};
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
    store.lessons = {};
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
        final waiting = {...pending.keys, ...pendingL}.length;
        final notices = ((info!['notices'] as List?) ?? []).cast<Map>();

        Widget tile(Group g) {
          final m = store.attendance['${g.id}|$dk'];
          final absent = m == null ? 0 : m.values.where((v) => !v).length;
          final isToday = g.weekdays.contains(now.weekday);
          final topic = store.lessons['${g.id}|$dk']?.topic ?? '';
          return GroupTile(
            g,
            lines: [
              [weekdaysText(g.weekdays), g.time].where((e) => e.isNotEmpty).join(' '),
              if (isToday && topic.isNotEmpty) topic else "${store.studentsOf(g.id).length} o'quvchi",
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
                  if (notices.isNotEmpty) ...[
                    _section(context, "E'lonlar"),
                    for (final n in notices.take(3)) _noticeTile(context, n),
                  ],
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

  Widget _noticeTile(BuildContext context, Map n) => Card(
        color: brandGold.withValues(alpha: 0.13),
        child: ListTile(
          leading: Icon(n['pinned'] == true ? Icons.push_pin : Icons.campaign, color: const Color(0xFF8A6A12)),
          title: Text('${n['title']}', style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: '${n['text'] ?? ''}'.isEmpty ? null : Text('${n['text']}'),
        ),
      );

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
