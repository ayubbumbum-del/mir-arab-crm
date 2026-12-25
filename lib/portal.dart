import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'data.dart';

/// Student and teacher apps.
///
/// Each student / teacher can get a personal code. The admin app publishes, after every
/// cloud sync, a small document for each code:
///   /portal/s/<code>        – one student's own data (read-only for the student app)
///   /portal/t/<code>/info   – a teacher's groups, student names and recent attendance
///   /portal/t/<code>/marks  – attendance the teacher app writes; the admin app imports it
/// Database rules let anyone read a code's document only if they know the code, and
/// write only to /marks. Everything else needs the admin's sign-in.

const codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const codeLength = 10;

String newPortalCode() {
  final r = Random.secure();
  return List.generate(codeLength, (_) => codeAlphabet[r.nextInt(codeAlphabet.length)]).join();
}

/// "ABCDE12345" -> "ABCDE-12345"
String prettyCode(String c) => c.length == codeLength ? '${c.substring(0, 5)}-${c.substring(5)}' : c;

/// User input -> code ('' if it does not look like one).
String cleanCode(String s) {
  final c = s.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  return c.length == codeLength ? c : '';
}

/// Rules text to paste in Firebase → Realtime Database → Rules.
const portalRules = '''{
  "rules": {
    "centers": {
      ".read": "auth != null",
      ".write": "auth != null"
    },
    "portal": {
      "s": {
        "\$code": {
          ".read": "\$code.length >= 10",
          ".write": "auth != null"
        }
      },
      "t": {
        "\$code": {
          ".read": "\$code.length >= 10",
          ".write": "auth != null",
          "marks": {
            ".write": "\$code.length >= 10"
          }
        }
      }
    }
  }
}''';

// ===================================================== documents

Map<String, dynamic> studentDoc(Store store, Student s) {
  final now = DateTime.now();
  final month = monthKey(now);
  final groups = <Map<String, dynamic>>[];
  for (final e in s.enrollments.where((e) => e.end == null || e.end!.compareTo(month) >= 0)) {
    final g = store.group(e.groupId);
    if (g == null) continue;
    groups.add({
      'id': g.id,
      'name': g.name,
      'course': g.course,
      'teacher': store.teacher(g.teacherId)?.name ?? '',
      'weekdays': g.weekdays,
      'days': g.days,
      'time': g.time,
      'room': g.room,
      'price': (g.price - e.discount).clamp(0, 1 << 40),
    });
  }
  final marks = <Map<String, dynamic>>[];
  store.attendance.forEach((k, v) {
    if (!v.containsKey(s.id)) return;
    final p = k.split('|');
    marks.add({'date': p.last, 'group': store.group(p.first)?.name ?? '', 'came': v[s.id]});
  });
  marks.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
  // lesson journal: every lesson of the student's groups that has attendance or lesson notes
  final gids = {for (final e in s.enrollments) e.groupId};
  final since = dayKey(now.subtract(const Duration(days: 120)));
  final jkeys = <String>{
    for (final k in store.attendance.keys)
      if (store.attendance[k]!.containsKey(s.id)) k,
    for (final k in store.lessons.keys)
      if (gids.contains(k.split('|').first)) k,
  }.where((k) => k.split('|').last.compareTo(since) >= 0).toList()
    ..sort((a, b) => b.split('|').last.compareTo(a.split('|').last));
  final journal = [
    for (final k in jkeys.take(60))
      {
        'date': k.split('|').last,
        'group': store.group(k.split('|').first)?.name ?? '',
        if (store.attendance[k]?[s.id] != null) 'came': store.attendance[k]![s.id],
        if ((store.lessons[k]?.topic ?? '').isNotEmpty) 'topic': store.lessons[k]!.topic,
        if ((store.lessons[k]?.homework ?? '').isNotEmpty) 'hw': store.lessons[k]!.homework,
        if (store.lessons[k]?.grades[s.id] != null) 'grade': store.lessons[k]!.grades[s.id],
        if ((store.lessons[k]?.notes[s.id] ?? '').isNotEmpty) 'note': store.lessons[k]!.notes[s.id],
      }
  ];
  final m = store.attendanceStat(studentId: s.id, month: month);
  final all = store.attendanceStat(studentId: s.id);
  return {
    'center': store.centerName,
    'name': s.name,
    'phone': s.phone,
    'archived': s.archived,
    'balance': store.balance(s),
    'charged': store.charged(s),
    'paid': store.paid(s),
    'groups': groups,
    'payments': [
      for (final p in store.paymentsOf(s.id).take(30))
        {
          'date': p.date.toIso8601String(),
          'amount': p.amount,
          'method': p.method,
          'group': store.group(p.groupId)?.name ?? '',
        },
    ],
    'att': {'monthCame': m.came, 'monthMissed': m.missed, 'came': all.came, 'missed': all.missed},
    'marks': marks.take(40).toList(),
    'journal': journal,
    'notices': noticesFor(store, to: {'all', 'students', ...gids}),
    'birthDate': s.birthDate,
    'parentPhone': s.parentPhone,
    'since': s.createdAt.toIso8601String(),
  };
}

/// Recent announcements for an audience, pinned first.
List<Map<String, dynamic>> noticesFor(Store store, {required Set<String> to}) {
  final since = DateTime.now().subtract(const Duration(days: 60));
  final l = store.notices.where((n) => to.contains(n.to) && (n.pinned || n.date.isAfter(since))).toList()
    ..sort((a, b) => a.pinned != b.pinned ? (a.pinned ? -1 : 1) : b.date.compareTo(a.date));
  return [for (final n in l.take(15)) n.toPortal()];
}

Map<String, dynamic> teacherDoc(Store store, Teacher t) {
  final groups = store.groups.where((g) => g.teacherId == t.id && !g.archived).toList();
  final gids = groups.map((g) => g.id).toSet();
  final since = dayKey(DateTime.now().subtract(const Duration(days: 75)));
  final studs = <String, Map<String, dynamic>>{};
  for (final g in groups) {
    for (final s in store.studentsOf(g.id)) {
      final e = studs.putIfAbsent(s.id, () => {'id': s.id, 'name': s.name, 'groups': <String>[]});
      (e['groups'] as List).add(g.id);
    }
  }
  return {
    'center': store.centerName,
    'id': t.id,
    'name': t.name,
    'groups': [for (final g in groups) g.toJson()],
    'students': studs.values.toList(),
    'attendance': {
      for (final e in store.attendance.entries)
        if (gids.contains(e.key.split('|').first) && e.key.split('|').last.compareTo(since) >= 0) e.key: e.value,
    },
    'lessons': {
      for (final e in store.lessons.entries)
        if (gids.contains(e.key.split('|').first) && e.key.split('|').last.compareTo(since) >= 0 && !e.value.isEmpty)
          e.key: e.value.toJson(),
    },
    'notices': noticesFor(store, to: {'all', 'teachers', ...gids}),
  };
}

// ===================================================== admin side: publish + import marks

class PortalPublisher {
  final Store store;
  PortalPublisher(this.store);

  /// code key ("s/X", "t/X/info") -> hash of the last published document
  Map<String, String> _published = {};
  /// "code|attendanceKey" -> "at" of the last imported teacher mark
  Map<String, int> _imported = {};
  File? _file;
  bool _loaded = false;
  String? lastError;

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final dir = await getApplicationSupportDirectory();
      _file = File('${dir.path}${Platform.pathSeparator}portal_state.json');
      if (await _file!.exists()) {
        final j = jsonDecode(await _file!.readAsString());
        _published = Map<String, String>.from(j['published'] ?? {});
        _imported = (j['imported'] as Map? ?? {}).map((k, v) => MapEntry(k as String, (v as num).toInt()));
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      await _file?.writeAsString(jsonEncode({'published': _published, 'imported': _imported}));
    } catch (_) {}
  }

  /// Runs after each successful cloud sync.
  Future<void> run(String dbUrl, String token) async {
    await _load();
    try {
      await _importMarks(dbUrl, token);
      await _publish(dbUrl, token);
      lastError = null;
    } catch (e) {
      lastError = '$e';
    }
  }

  Future<void> _publish(String dbUrl, String token) async {
    final docs = <String, String>{};
    for (final s in store.students.where((s) => s.portalCode.isNotEmpty)) {
      docs['s/${s.portalCode}'] = jsonEncode(studentDoc(store, s));
    }
    for (final t in store.teachers.where((t) => t.portalCode.isNotEmpty)) {
      docs['t/${t.portalCode}/info'] = jsonEncode(teacherDoc(store, t));
    }
    final patch = <String, dynamic>{};
    docs.forEach((k, v) {
      if (_published[k] != v) patch[k] = jsonDecode(v);
    });
    for (final k in _published.keys.where((k) => !docs.containsKey(k))) {
      // code removed or changed: delete the old document (for teachers the whole node)
      patch[k.startsWith('t/') ? k.substring(0, k.length - 5) : k] = null;
    }
    if (patch.isEmpty) return;
    final r = await http.patch(Uri.parse('$dbUrl/portal.json?auth=$token'), body: jsonEncode(patch));
    if (r.statusCode != 200) throw 'Ilovalar uchun yozib bo\'lmadi (${r.statusCode})';
    _published = docs;
    await _save();
  }

  Future<void> _importMarks(String dbUrl, String token) async {
    var changed = false;
    for (final t in store.teachers.where((t) => t.portalCode.isNotEmpty)) {
      final r = await http.get(Uri.parse('$dbUrl/portal/t/${t.portalCode}/marks.json?auth=$token'));
      if (r.statusCode != 200) continue;
      final j = jsonDecode(r.body);
      if (j is! Map) continue;
      final gids = store.groups.where((g) => g.teacherId == t.id).map((g) => g.id).toSet();
      j.forEach((key, v) {
        if (v is! Map) return;
        final k = '$key';
        if (!gids.contains(k.split('|').first)) return; // only the teacher's own groups
        final at = (v['at'] as num? ?? 0).toInt();
        final id = '${t.portalCode}|$k';
        if ((_imported[id] ?? -1) >= at) return;
        if (v['m'] is Map) {
          final m = (v['m'] as Map).map((a, b) => MapEntry('$a', b == true));
          store.attendance[k] = {...?store.attendance[k], ...m};
        }
        if (v['l'] is Map) {
          final l = Lesson.fromJson(v['l'] as Map);
          if (l.isEmpty) {
            store.lessons.remove(k);
          } else {
            store.lessons[k] = l;
          }
        }
        _imported[id] = at;
        changed = true;
      });
    }
    if (changed) {
      await _save();
      await store.save();
    }
  }
}

// ===================================================== student / teacher apps: client

class PortalClient {
  final String dbUrl;
  PortalClient(this.dbUrl);

  Future<Map<String, dynamic>?> _get(String path) async {
    final r = await http.get(Uri.parse('$dbUrl/portal/$path.json')).timeout(const Duration(seconds: 20));
    if (r.statusCode == 401 || r.statusCode == 403) {
      throw "Bulut hali sozlanmagan. Markaz administratoriga ayting.";
    }
    if (r.statusCode != 200) throw 'Server xatosi ${r.statusCode}';
    final j = jsonDecode(r.body);
    return j is Map ? Map<String, dynamic>.from(j) : null;
  }

  Future<Map<String, dynamic>?> student(String code) => _get('s/$code');
  Future<Map<String, dynamic>?> teacher(String code) => _get('t/$code/info');

  /// Sends attendance marks (key "groupId|yyyy-MM-dd" -> {studentId: came}) and lesson notes.
  Future<void> sendMarks(String code, Map<String, Map<String, bool>> marks, {Map<String, Lesson> lessons = const {}}) async {
    if (marks.isEmpty && lessons.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final body = {
      for (final k in {...marks.keys, ...lessons.keys})
        k: {
          if (marks[k] != null) 'm': marks[k],
          // "x" keeps the lesson entry even when everything in it was cleared
          if (lessons[k] != null) 'l': {'x': 1, ...lessons[k]!.toJson()},
          'at': now,
        }
    };
    final r = await http
        .patch(Uri.parse('$dbUrl/portal/t/$code/marks.json'), body: jsonEncode(body))
        .timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw "Yuborib bo'lmadi (${r.statusCode})";
  }
}
