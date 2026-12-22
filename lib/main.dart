import 'package:material_ui/material_ui.dart';

import 'auth.dart';
import 'data.dart';
import 'extras.dart';
import 'features.dart';
import 'screens.dart';
import 'mobile.dart';
import 'sync.dart';

final store = Store();
final cloud = CloudSync(store);

const brand = Color(0xFF0B6E5F);
const brandGold = Color(0xFFC9A227);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  await cloud.init();
  await session.load();
  runApp(const MirArabApp());
}

ThemeData buildTheme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: brand, brightness: b, secondary: brandGold);
  final dark = b == Brightness.dark;
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: dark ? const Color(0xFF101614) : const Color(0xFFF4F7F6),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF1A2220) : Colors.white,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: dark ? Colors.white10 : const Color(0xFFE3E9E7)),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF101614) : const Color(0xFFF4F7F6),
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontSize: 20, fontWeight: FontWeight.w700, color: dark ? Colors.white : const Color(0xFF16302B)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: dark ? const Color(0xFF1A2220) : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: dark ? Colors.white24 : const Color(0xFFD5DEDB))),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: brand, foregroundColor: Colors.white, elevation: 2),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
    dialogTheme: DialogThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    chipTheme: ChipThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
    listTileTheme: ListTileThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
  );
}

class MirArabApp extends StatelessWidget {
  const MirArabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => MaterialApp(
        title: 'Mir Arab CRM',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: session.dark ? ThemeMode.dark : ThemeMode.light,
        home: const AuthGate(),
      ),
    );
  }
}

class _Dest {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget Function() page;
  const _Dest(this.label, this.icon, this.selectedIcon, this.page);
}

class _Section {
  final String title;
  final int start;
  const _Section(this.title, this.start);
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;

  void open(String label) {
    final i = dests.indexWhere((d) => d.label == label);
    if (i >= 0) setState(() => index = i);
  }

  late final dests = <_Dest>[
    _Dest('Bosh sahifa', Icons.space_dashboard_outlined, Icons.space_dashboard, () => DashboardPage(onOpen: open)),
    _Dest('Lidlar', Icons.person_search_outlined, Icons.person_search, () => const LeadsPage()),
    _Dest("O'quvchilar", Icons.school_outlined, Icons.school, () => const StudentsPage()),
    _Dest('Guruhlar', Icons.groups_outlined, Icons.groups, () => const GroupsPage()),
    _Dest('Davomat', Icons.fact_check_outlined, Icons.fact_check, () => const AttendanceHubPage()),
    _Dest('Dars jadvali', Icons.calendar_view_week_outlined, Icons.calendar_view_week, () => const SchedulePage()),
    _Dest("O'qituvchilar", Icons.person_outline, Icons.person, () => const TeachersPage()),
    _Dest("To'lovlar", Icons.payments_outlined, Icons.payments, () => const PaymentsPage()),
    _Dest('Qarzdorlar', Icons.warning_amber_outlined, Icons.warning_amber, () => const DebtorsPage()),
    _Dest('Xarajatlar', Icons.receipt_long_outlined, Icons.receipt_long, () => const ExpensesPage()),
    _Dest('Hisobot', Icons.insights_outlined, Icons.insights, () => const ReportsPage()),
    _Dest('Sozlamalar', Icons.settings_outlined, Icons.settings, () => const SettingsPage()),
  ];

  static const sections = [
    _Section('ASOSIY', 0),
    _Section("O'QUV JARAYONI", 1),
    _Section('MOLIYA', 7),
    _Section('TIZIM', 11),
  ];

  Widget _sidebar(BuildContext context, {VoidCallback? afterTap}) {
    final debtors = store.debtors.length;
    return Container(
      width: 250,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B6E5F), Color(0xFF07473D)],
        ),
      ),
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: brandGold, borderRadius: BorderRadius.circular(12)),
                alignment: Alignment.center,
                child: const Text('ع', style: TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(store.centerName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  const Text("O'quv markaz CRM", style: TextStyle(color: Colors.white60, fontSize: 12)),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              for (var i = 0; i < dests.length; i++) ...[
                for (final s in sections.where((s) => s.start == i))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
                    child: Text(s.title,
                        style: const TextStyle(
                            color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                  ),
                _navItem(i, badge: dests[i].label == 'Qarzdorlar' && debtors > 0 ? '$debtors' : null, afterTap: afterTap),
              ],
            ]),
          ),
          const Divider(color: Colors.white12, height: 1),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              const SyncIcon(light: true),
              const Spacer(),
              IconButton(
                tooltip: session.dark ? "Yorug' rejim" : "Qorong'i rejim",
                onPressed: session.toggleDark,
                icon: Icon(session.dark ? Icons.light_mode : Icons.dark_mode, color: Colors.white70),
              ),
              IconButton(
                tooltip: 'Chiqish',
                onPressed: session.logout,
                icon: const Icon(Icons.logout, color: Colors.white70),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _navItem(int i, {String? badge, VoidCallback? afterTap}) {
    final d = dests[i];
    final sel = i == index;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: sel ? Colors.white.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            setState(() => index = i);
            afterTap?.call();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Icon(sel ? d.selectedIcon : d.icon, color: sel ? brandGold : Colors.white70, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Text(d.label,
                    style: TextStyle(
                        color: sel ? Colors.white : Colors.white70, fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(10)),
                  child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= 900;
        final page = dests[index].page();
        if (wide) {
          return Scaffold(body: Row(children: [_sidebar(context), Expanded(child: page)]));
        }
        // phone: bottom bar with the most used pages, the rest in "Ko'proq"
        const main = ['Bosh sahifa', "O'quvchilar", 'Davomat', "To'lovlar"];
        final mainIdx = [for (final l in main) dests.indexWhere((d) => d.label == l)];
        final sel = mainIdx.indexOf(index);
        final debtors = store.debtors.length;
        return Scaffold(
          appBar: AppBar(
            title: Text(dests[index].label),
            actions: [
              IconButton(
                tooltip: "To'lov qabul qilish",
                icon: const Icon(Icons.add_card),
                onPressed: () => addPayment(context),
              ),
              const SyncIcon(),
            ],
          ),
          body: page,
          bottomNavigationBar: NavigationBar(
            selectedIndex: sel < 0 ? 4 : sel,
            height: 68,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (i) async {
              if (i < 4) {
                setState(() => index = mainIdx[i]);
                return;
              }
              final label = await showMoreSheet(
                context,
                [
                  for (var j = 0; j < dests.length; j++)
                    if (!mainIdx.contains(j))
                      MoreItem(dests[j].label, dests[j].icon,
                          badge: dests[j].label == 'Qarzdorlar' && debtors > 0 ? '$debtors' : null),
                ],
                footer: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        session.toggleDark();
                      },
                      icon: Icon(session.dark ? Icons.light_mode : Icons.dark_mode),
                      label: Text(session.dark ? "Yorug' rejim" : "Qorong'i rejim"),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        session.logout();
                      },
                      icon: const Icon(Icons.logout),
                      label: const Text('Chiqish'),
                    ),
                  ),
                ],
              );
              if (label != null) open(label);
            },
            destinations: [
              for (final i in mainIdx)
                NavigationDestination(
                  icon: Icon(dests[i].icon),
                  selectedIcon: Icon(dests[i].selectedIcon),
                  label: dests[i].label == 'Bosh sahifa' ? 'Asosiy' : dests[i].label,
                ),
              NavigationDestination(
                icon: Badge(isLabelVisible: debtors > 0, label: Text('$debtors'), child: const Icon(Icons.apps)),
                label: "Ko'proq",
              ),
            ],
          ),
        );
      },
    );
  }
}
