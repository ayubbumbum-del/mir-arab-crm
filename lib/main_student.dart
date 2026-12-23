import 'package:material_ui/material_ui.dart';

import 'apps.dart';

/// "Mir Arab O'quvchi" app. Build: flutter build apk --flavor student -t lib/main_student.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final box = AppBox('student_app');
  await box.load();
  runApp(portalApp(title: "Mir Arab O'quvchi", home: StudentApp(client: defaultPortalClient(), box: box)));
}
