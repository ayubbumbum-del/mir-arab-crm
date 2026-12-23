import 'package:material_ui/material_ui.dart';

import 'apps.dart';

/// "Mir Arab Ustoz" app. Build: flutter build apk --flavor teacher -t lib/main_teacher.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final box = AppBox('teacher_app');
  await box.load();
  runApp(portalApp(title: 'Mir Arab Ustoz', home: TeacherApp(client: defaultPortalClient(), box: box)));
}
