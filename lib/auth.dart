import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data.dart';
import 'main.dart' show store, cloud, HomeShell, brandGold;
import 'mobile.dart';
import 'screens.dart';

/// Who is using this device: the admin, or one teacher.
class Session extends ChangeNotifier {
  String role = ''; // '', 'admin', 'teacher'
  String teacherId = '';
  bool withPin = false;
  bool dark = false;
  File? _file;

  Future<void> load() async {
    final dir = await getApplicationSupportDirectory();
    _file = File('${dir.path}${Platform.pathSeparator}session.json');
    try {
      if (await _file!.exists()) {
        final j = jsonDecode(await _file!.readAsString());
        role = j['role'] ?? '';
        teacherId = j['teacherId'] ?? '';
        withPin = j['withPin'] ?? false;
        dark = j['dark'] ?? false;
      }
    } catch (_) {}
    store.addListener(_check);
  }

  /// Log out when the admin PIN or the teacher's PIN changes on another device.
  void _check() {
    if (role == 'admin' && !withPin && store.adminPin.isNotEmpty) logout();
    if (role == 'teacher') {
      final t = store.teacher(teacherId);
      if (t == null || t.pin.isEmpty) logout();
    }
  }

  Future<void> _save() async =>
      _file?.writeAsString(jsonEncode({'role': role, 'teacherId': teacherId, 'withPin': withPin, 'dark': dark}));

  Future<void> login(String role, {String teacherId = '', bool withPin = true}) async {
    this.role = role;
    this.teacherId = teacherId;
    this.withPin = withPin;
    await _save();
    notifyListeners();
  }

  Future<void> toggleDark() async {
    dark = !dark;
    await _save();
    notifyListeners();
  }

  Future<void> logout() async {
    role = '';
    teacherId = '';
    withPin = false;
    await _save();
    notifyListeners();
  }
}

final session = Session();

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          if (session.role == 'admin') return const HomeShell();
          if (session.role == 'teacher') return TeacherShell(session.teacherId);
          return const LoginPage();
        },
      );
}

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  Future<void> _askPin(BuildContext context, String title, String pin, VoidCallback onOk) async {
    final c = TextEditingController();
    String? err;
    await showDialog(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
          void submit() {
            if (c.text == pin) {
              Navigator.pop(d);
              onOk();
            } else {
              set(() => err = "PIN noto'g'ri");
            }
          }

          return AlertDialog(
            title: Text(title),
            content: TextField(
              controller: c,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: 'PIN-kod', errorText: err),
              onSubmitted: (_) => submit(),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d), child: const Text('Bekor qilish')),
              FilledButton(onPressed: submit, child: const Text('Kirish')),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([store, cloud]),
      builder: (context, _) {
        final teachers = store.teachers.where((t) => t.pin.isNotEmpty).toList()..sort((a, b) => a.name.compareTo(b.name));
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0B6E5F), Color(0xFF07473D)]),
            ),
            child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
                Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(color: brandGold, borderRadius: BorderRadius.circular(20)),
                    alignment: Alignment.center,
                    child: const Text('ع', style: TextStyle(fontSize: 40, color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 16),
                Text(store.centerName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 4),
                const Text('Kim kiryapti?', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 20),
                const Card(child: CloudSyncCard()),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.admin_panel_settings)),
                    title: const Text('Administrator'),
                    subtitle: Text(store.adminPin.isEmpty ? "PIN o'rnatilmagan (Sozlamalarda o'rnating)" : 'PIN bilan'),
                    onTap: () {
                      if (store.adminPin.isEmpty) {
                        session.login('admin', withPin: false);
                      } else {
                        _askPin(context, 'Administrator', store.adminPin, () => session.login('admin'));
                      }
                    },
                  ),
                ),
                for (final t in teachers)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text(t.name.isEmpty ? '?' : t.name[0])),
                      title: Text(t.name),
                      subtitle: const Text("O'qituvchi"),
                      onTap: () => _askPin(context, t.name, t.pin, () => session.login('teacher', teacherId: t.id)),
                    ),
                  ),
                if (teachers.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      "O'qituvchi bo'lsangiz: avval yuqoridagi \"Ulash\" orqali bulutga ulaning, shunda ismingiz shu yerda chiqadi.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
              ]),
            ),
          ),
          ),
        );
      },
    );
  }
}

/// Simple app for a teacher: their groups and daily attendance only.
class TeacherShell extends StatelessWidget {
  final String teacherId;
  const TeacherShell(this.teacherId, {super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final t = store.teacher(teacherId);
        final groups = store.groups.where((g) => g.teacherId == teacherId && !g.archived).toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        final today = dayKey(DateTime.now());
        return Scaffold(
          appBar: AppBar(
            title: Text(t?.name ?? "O'qituvchi"),
            actions: [
              const SyncIcon(),
              IconButton(tooltip: 'Chiqish', icon: const Icon(Icons.logout), onPressed: session.logout),
            ],
          ),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Mening guruhlarim', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (groups.isEmpty) const Empty("Sizga hali guruh biriktirilmagan"),
            for (final g in groups)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.groups)),
                  title: Text(g.name),
                  subtitle: Text([
                    if (g.days.isNotEmpty || g.time.isNotEmpty) '${g.days} ${g.time}'.trim(),
                    "${store.studentsOf(g.id).length} o'quvchi",
                    store.attendance.containsKey('${g.id}|$today') ? 'Bugun belgilangan ✓' : 'Bugun belgilanmagan',
                  ].join('  •  ')),
                  trailing: IconButton(
                    tooltip: 'Haftalik jurnal',
                    icon: const Icon(Icons.table_chart_outlined),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WeeklyJournalPage(g.id))),
                  ),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AttendancePage(g.id))),
                ),
              ),
          ]),
        );
      },
    );
  }
}
