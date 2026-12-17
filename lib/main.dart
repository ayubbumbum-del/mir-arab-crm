import 'package:material_ui/material_ui.dart';

import 'auth.dart';
import 'data.dart';
import 'screens.dart';
import 'sync.dart';

final store = Store();
final cloud = CloudSync(store);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  await cloud.init();
  await session.load();
  runApp(const MirArabApp());
}

class MirArabApp extends StatelessWidget {
  const MirArabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mir Arab CRM',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: true),
      ),
      home: const AuthGate(),
    );
  }
}

class _Dest {
  final String label;
  final IconData icon;
  final Widget Function() page;
  const _Dest(this.label, this.icon, this.page);
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;

  late final dests = <_Dest>[
    _Dest('Bosh sahifa', Icons.dashboard_outlined, () => DashboardPage(onOpen: (i) => setState(() => index = i))),
    _Dest('Lidlar', Icons.person_search_outlined, () => const LeadsPage()),
    _Dest("O'quvchilar", Icons.school_outlined, () => const StudentsPage()),
    _Dest('Guruhlar', Icons.groups_outlined, () => const GroupsPage()),
    _Dest("O'qituvchilar", Icons.person_outline, () => const TeachersPage()),
    _Dest("To'lovlar", Icons.payments_outlined, () => const PaymentsPage()),
    _Dest('Qarzdorlar', Icons.warning_amber_outlined, () => const DebtorsPage()),
    _Dest('Xarajatlar', Icons.receipt_long_outlined, () => const ExpensesPage()),
    _Dest('Sozlamalar', Icons.settings_outlined, () => const SettingsPage()),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= 800;
        final page = dests[index].page();
        if (wide) {
          return Scaffold(
            body: Row(children: [
              NavigationRail(
                extended: MediaQuery.sizeOf(context).width >= 1100,
                selectedIndex: index,
                onDestinationSelected: (i) => setState(() => index = i),
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(store.centerName,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                ),
                trailing: const Padding(padding: EdgeInsets.only(top: 8), child: SyncIcon()),
                destinations: [
                  for (final d in dests) NavigationRailDestination(icon: Icon(d.icon), label: Text(d.label)),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: page),
            ]),
          );
        }
        return Scaffold(
          appBar: AppBar(title: Text(dests[index].label), actions: const [SyncIcon()]),
          drawer: Drawer(
            child: SafeArea(
              child: ListView(children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(store.centerName,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                ),
                for (var i = 0; i < dests.length; i++)
                  ListTile(
                    leading: Icon(dests[i].icon),
                    title: Text(dests[i].label),
                    selected: i == index,
                    onTap: () {
                      setState(() => index = i);
                      Navigator.pop(context);
                    },
                  ),
              ]),
            ),
          ),
          body: page,
        );
      },
    );
  }
}
