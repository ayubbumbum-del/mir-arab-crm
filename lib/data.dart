import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

int _idSeq = 0;
String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36) + (_idSeq++ % 1296).toRadixString(36).padLeft(2, '0');

String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

final _money = NumberFormat('#,##0', 'en_US');
String money(num v) => "${_money.format(v).replaceAll(',', ' ')} so'm";
String fmtDate(DateTime d) => DateFormat('dd.MM.yyyy').format(d);

const uzWeekdays = ['Dushanba', 'Seshanba', 'Chorshanba', 'Payshanba', 'Juma', 'Shanba', 'Yakshanba'];
const uzWeekdaysShort = ['Du', 'Se', 'Chor', 'Pay', 'Ju', 'Sha', 'Yak'];
String weekdaysText(List<int> d) => (List.of(d)..sort()).map((i) => uzWeekdaysShort[i - 1]).join('-');

const uzMonths = [
  'Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'Iyun',
  'Iyul', 'Avgust', 'Sentabr', 'Oktabr', 'Noyabr', 'Dekabr'
];
String monthName(String key) {
  final p = key.split('-');
  return '${uzMonths[int.parse(p[1]) - 1]} ${p[0]}';
}

class Teacher {
  String id, name, phone, note, pin;
  String portalCode; // code for the teacher app ('' = none)
  String salaryType; // 'fixed' or 'percent'
  int salaryValue; // so'm per month, or percent of the teacher's groups' payments
  Teacher({
    required this.id,
    required this.name,
    this.phone = '',
    this.note = '',
    this.pin = '',
    this.salaryType = 'percent',
    this.salaryValue = 0,
    this.portalCode = '',
  });
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'phone': phone, 'note': note, 'pin': pin,
        'salaryType': salaryType, 'salaryValue': salaryValue,
        if (portalCode.isNotEmpty) 'portalCode': portalCode,
      };
  factory Teacher.fromJson(Map j) => Teacher(
        id: j['id'], name: j['name'] ?? '', phone: j['phone'] ?? '', note: j['note'] ?? '', pin: '${j['pin'] ?? ''}',
        salaryType: j['salaryType'] ?? 'percent', salaryValue: (j['salaryValue'] ?? 0) as int,
        portalCode: j['portalCode'] ?? '',
      );
}

class Group {
  String id, name, course, teacherId, days, time, room;
  int price; // monthly price
  bool archived;
  List<int> weekdays; // 1 = Monday ... 7 = Sunday
  Group({
    List<int>? weekdays,
    required this.id,
    required this.name,
    this.course = '',
    this.teacherId = '',
    this.days = '',
    this.time = '',
    this.room = '',
    this.price = 0,
    this.archived = false,
  }) : weekdays = weekdays ?? [];
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'course': course, 'teacherId': teacherId, 'days': days,
        'time': time, 'room': room, 'price': price, 'archived': archived, 'weekdays': weekdays,
      };
  factory Group.fromJson(Map j) => Group(
        id: j['id'], name: j['name'] ?? '', course: j['course'] ?? '', teacherId: j['teacherId'] ?? '',
        days: j['days'] ?? '', time: j['time'] ?? '', room: j['room'] ?? '',
        price: (j['price'] ?? 0) as int, archived: j['archived'] ?? false,
        weekdays: ((j['weekdays'] ?? []) as List).map((e) => (e as num).toInt()).toList(),
      );
}

/// A student's membership in a group: from [start] month to [end] month (inclusive), or ongoing.
class Enrollment {
  String groupId;
  String start; // YYYY-MM
  String? end; // YYYY-MM or null (still studying)
  int discount; // monthly discount in so'm
  Enrollment({required this.groupId, required this.start, this.end, this.discount = 0});
  Map<String, dynamic> toJson() => {'groupId': groupId, 'start': start, 'end': end, 'discount': discount};
  factory Enrollment.fromJson(Map j) => Enrollment(
      groupId: j['groupId'], start: j['start'], end: j['end'], discount: (j['discount'] ?? 0) as int);
}

class Student {
  String id, name, phone, parentPhone, note, birthDate, address;
  String portalCode; // code for the student app ('' = none)
  DateTime createdAt;
  bool archived;
  List<Enrollment> enrollments;
  Student({
    required this.id,
    required this.name,
    this.phone = '',
    this.parentPhone = '',
    this.note = '',
    this.birthDate = '',
    this.address = '',
    this.portalCode = '',
    DateTime? createdAt,
    this.archived = false,
    List<Enrollment>? enrollments,
  })  : createdAt = createdAt ?? DateTime.now(),
        enrollments = enrollments ?? [];
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'phone': phone, 'parentPhone': parentPhone, 'note': note,
        'birthDate': birthDate, 'address': address,
        if (portalCode.isNotEmpty) 'portalCode': portalCode,
        'createdAt': createdAt.toIso8601String(), 'archived': archived,
        'enrollments': enrollments.map((e) => e.toJson()).toList(),
      };
  factory Student.fromJson(Map j) => Student(
        id: j['id'], name: j['name'] ?? '', phone: j['phone'] ?? '', parentPhone: j['parentPhone'] ?? '',
        note: j['note'] ?? '', birthDate: j['birthDate'] ?? '', address: j['address'] ?? '', createdAt: DateTime.tryParse(j['createdAt'] ?? '') ?? DateTime.now(),
        archived: j['archived'] ?? false,
        portalCode: j['portalCode'] ?? '',
        enrollments: ((j['enrollments'] ?? []) as List).map((e) => Enrollment.fromJson(e)).toList(),
      );
}

const payMethods = ['Naqd', 'Karta', 'Click', 'Payme', "O'tkazma"];

class Payment {
  String id, studentId, groupId, method, note;
  int amount;
  DateTime date;
  Payment({
    required this.id,
    required this.studentId,
    this.groupId = '',
    required this.amount,
    required this.date,
    this.method = 'Naqd',
    this.note = '',
  });
  Map<String, dynamic> toJson() => {
        'id': id, 'studentId': studentId, 'groupId': groupId, 'amount': amount,
        'date': date.toIso8601String(), 'method': method, 'note': note,
      };
  factory Payment.fromJson(Map j) => Payment(
        id: j['id'], studentId: j['studentId'], groupId: j['groupId'] ?? '', amount: (j['amount'] ?? 0) as int,
        date: DateTime.parse(j['date']), method: j['method'] ?? 'Naqd', note: j['note'] ?? '',
      );
}

const expenseCategories = ['Ijara', 'Maosh', 'Kommunal', 'Reklama', 'Kanselyariya', 'Boshqa'];

class Expense {
  String id, title, category, teacherId, forMonth;
  int amount;
  DateTime date;
  Expense({
    required this.id,
    required this.title,
    this.category = 'Boshqa',
    required this.amount,
    required this.date,
    this.teacherId = '',
    this.forMonth = '',
  });
  Map<String, dynamic> toJson() => {
        'id': id, 'title': title, 'category': category, 'amount': amount, 'date': date.toIso8601String(),
        'teacherId': teacherId, 'forMonth': forMonth,
      };
  factory Expense.fromJson(Map j) => Expense(
      id: j['id'], title: j['title'] ?? '', category: j['category'] ?? 'Boshqa',
      amount: (j['amount'] ?? 0) as int, date: DateTime.parse(j['date']),
      teacherId: j['teacherId'] ?? '', forMonth: j['forMonth'] ?? '');
}

const leadStatuses = ['Yangi', 'Sinov darsida', "O'ylab ko'radi", 'Rad etdi'];

class Lead {
  String id, name, phone, source, status, note, groupId;
  DateTime createdAt;
  Lead({required this.id, required this.name, this.phone = '', this.source = '', this.status = 'Yangi',
      this.note = '', this.groupId = '', DateTime? createdAt})
      : createdAt = createdAt ?? DateTime.now();
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'phone': phone, 'source': source, 'status': status,
        'note': note, 'groupId': groupId, 'createdAt': createdAt.toIso8601String()};
  factory Lead.fromJson(Map j) => Lead(id: j['id'], name: j['name'] ?? '', phone: j['phone'] ?? '',
      source: j['source'] ?? '', status: j['status'] ?? 'Yangi', note: j['note'] ?? '', groupId: j['groupId'] ?? '',
      createdAt: DateTime.tryParse(j['createdAt'] ?? ''));
}

/// What happened in one lesson: topic, homework, grades (1-5) and notes per student.
class Lesson {
  String topic, homework;
  Map<String, int> grades;
  Map<String, String> notes;
  Lesson({this.topic = '', this.homework = '', Map<String, int>? grades, Map<String, String>? notes})
      : grades = grades ?? {},
        notes = notes ?? {};
  bool get isEmpty => topic.isEmpty && homework.isEmpty && grades.isEmpty && notes.isEmpty;
  Map<String, dynamic> toJson() => {
        if (topic.isNotEmpty) 't': topic,
        if (homework.isNotEmpty) 'hw': homework,
        if (grades.isNotEmpty) 'g': grades,
        if (notes.isNotEmpty) 'n': notes,
      };
  factory Lesson.fromJson(Map j) => Lesson(
        topic: '${j['t'] ?? ''}',
        homework: '${j['hw'] ?? ''}',
        grades: ((j['g'] as Map?) ?? {}).map((k, v) => MapEntry('$k', (v as num).toInt())),
        notes: ((j['n'] as Map?) ?? {}).map((k, v) => MapEntry('$k', '$v')),
      );
}

const noticeAudiences = {'all': 'Hammaga', 'students': "O'quvchilarga", 'teachers': "O'qituvchilarga"};

/// An announcement shown in the student and/or teacher apps.
/// [to] is 'all', 'students', 'teachers' or a group id.
class Notice {
  String id, title, text, to;
  DateTime date;
  bool pinned;
  Notice({required this.id, required this.title, this.text = '', this.to = 'all', DateTime? date, this.pinned = false})
      : date = date ?? DateTime.now();
  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'text': text, 'to': to, 'date': date.toIso8601String(), 'pinned': pinned};
  factory Notice.fromJson(Map j) => Notice(
      id: j['id'], title: j['title'] ?? '', text: j['text'] ?? '', to: j['to'] ?? 'all',
      date: DateTime.tryParse(j['date'] ?? ''), pinned: j['pinned'] == true);
  Map<String, dynamic> toPortal() => {'title': title, 'text': text, 'date': date.toIso8601String(), 'pinned': pinned};
}

String dayKey(DateTime d) => '${monthKey(d)}-${d.day.toString().padLeft(2, '0')}';

class Store extends ChangeNotifier {
  List<Lead> leads = [];
  /// attendance['groupId|yyyy-MM-dd'] = {studentId: present}
  Map<String, Map<String, bool>> attendance = {};
  List<Teacher> teachers = [];
  List<Group> groups = [];
  List<Student> students = [];
  List<Payment> payments = [];
  List<Expense> expenses = [];
  /// lessons['groupId|yyyy-MM-dd'] = topic, homework, grades
  Map<String, Lesson> lessons = {};
  List<Notice> notices = [];
  String centerName = 'Mir Arab';
  String adminPin = '';
  File? _file;

  Future<void> load() async {
    final dir = await getApplicationSupportDirectory();
    _file = File('${dir.path}${Platform.pathSeparator}mirarab_data.json');
    if (await _file!.exists()) {
      try {
        fromJson(jsonDecode(await _file!.readAsString()));
      } catch (_) {
        // keep a copy of an unreadable file instead of overwriting it
        await _file!.copy('${_file!.path}.broken');
      }
    }
    notifyListeners();
  }

  String get dataPath => _file?.path ?? '';

  void fromJson(Map j) {
    centerName = j['centerName'] ?? 'Mir Arab';
    adminPin = '${j['adminPin'] ?? ''}';
    teachers = ((j['teachers'] ?? []) as List).map((e) => Teacher.fromJson(e)).toList();
    groups = ((j['groups'] ?? []) as List).map((e) => Group.fromJson(e)).toList();
    students = ((j['students'] ?? []) as List).map((e) => Student.fromJson(e)).toList();
    payments = ((j['payments'] ?? []) as List).map((e) => Payment.fromJson(e)).toList();
    expenses = ((j['expenses'] ?? []) as List).map((e) => Expense.fromJson(e)).toList();
    leads = ((j['leads'] ?? []) as List).map((e) => Lead.fromJson(e)).toList();
    attendance = ((j['attendance'] ?? {}) as Map).map((k, v) =>
        MapEntry(k as String, (v as Map).map((a, b) => MapEntry(a as String, b as bool))));
    lessons = ((j['lessons'] ?? {}) as Map).map((k, v) => MapEntry(k as String, Lesson.fromJson(v as Map)));
    notices = ((j['notices'] ?? []) as List).map((e) => Notice.fromJson(e)).toList();
  }

  int absences(String studentId, {String? month, String? groupId}) => attendance.entries
      .where((e) =>
          e.value[studentId] == false &&
          (groupId == null || e.key.startsWith('$groupId|')) &&
          (month == null || e.key.contains('|$month-')))
      .length;

  Map<String, dynamic> toJson() => {
        'app': 'mirarab_crm',
        'version': 1,
        'centerName': centerName,
        'adminPin': adminPin,
        'teachers': teachers.map((e) => e.toJson()).toList(),
        'groups': groups.map((e) => e.toJson()).toList(),
        'students': students.map((e) => e.toJson()).toList(),
        'payments': payments.map((e) => e.toJson()).toList(),
        'expenses': expenses.map((e) => e.toJson()).toList(),
        'leads': leads.map((e) => e.toJson()).toList(),
        'attendance': attendance,
        'lessons': lessons.map((k, v) => MapEntry(k, v.toJson())),
        'notices': notices.map((e) => e.toJson()).toList(),
      };

  /// Called after every local change (used by cloud sync).
  void Function()? onChanged;

  Future<void> save({bool fromSync = false}) async {
    notifyListeners();
    if (!fromSync) onChanged?.call();
    if (_file == null) return;
    final tmp = File('${_file!.path}.tmp');
    await tmp.writeAsString(const JsonEncoder.withIndent(' ').convert(toJson()));
    await tmp.rename(_file!.path);
  }

  // ---- lookups ----
  Teacher? teacher(String id) => teachers.where((t) => t.id == id).firstOrNull;
  Group? group(String id) => groups.where((g) => g.id == id).firstOrNull;
  Student? student(String id) => students.where((s) => s.id == id).firstOrNull;

  List<Student> studentsOf(String groupId, {bool activeOnly = true}) {
    final now = monthKey(DateTime.now());
    return students.where((s) {
      if (activeOnly && s.archived) return false;
      return s.enrollments.any((e) => e.groupId == groupId && (!activeOnly || e.end == null || e.end!.compareTo(now) >= 0));
    }).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  List<Payment> paymentsOf(String studentId) =>
      payments.where((p) => p.studentId == studentId).toList()..sort((a, b) => b.date.compareTo(a.date));

  // ---- money ----
  static List<String> monthsBetween(String start, String end) {
    final out = <String>[];
    var y = int.parse(start.substring(0, 4)), m = int.parse(start.substring(5, 7));
    final ey = int.parse(end.substring(0, 4)), em = int.parse(end.substring(5, 7));
    while (y < ey || (y == ey && m <= em)) {
      out.add('$y-${m.toString().padLeft(2, '0')}');
      m++;
      if (m > 12) {
        m = 1;
        y++;
      }
    }
    return out;
  }

  /// Total that the student should have paid up to and including [uptoMonth].
  int charged(Student s, {String? uptoMonth}) {
    final upto = uptoMonth ?? monthKey(DateTime.now());
    var total = 0;
    for (final e in s.enrollments) {
      final g = group(e.groupId);
      if (g == null) continue;
      final end = (e.end != null && e.end!.compareTo(upto) < 0) ? e.end! : upto;
      if (e.start.compareTo(end) > 0) continue;
      final months = monthsBetween(e.start, end).length;
      final fee = (g.price - e.discount).clamp(0, 1 << 40);
      total += months * fee;
    }
    return total;
  }

  int paid(Student s) => payments.where((p) => p.studentId == s.id).fold(0, (a, p) => a + p.amount);

  /// Positive = student has credit, negative = student owes.
  int balance(Student s) => paid(s) - charged(s);

  List<Student> get debtors =>
      students.where((s) => !s.archived && balance(s) < 0).toList()..sort((a, b) => balance(a).compareTo(balance(b)));

  /// Payments received in [month] for the groups this teacher leads.
  int teacherIncome(String teacherId, String month) {
    final gids = groups.where((g) => g.teacherId == teacherId).map((g) => g.id).toSet();
    return payments
        .where((p) => gids.contains(p.groupId) && monthKey(p.date) == month)
        .fold(0, (a, p) => a + p.amount);
  }

  int salaryFor(Teacher t, String month) =>
      t.salaryType == 'fixed' ? t.salaryValue : (teacherIncome(t.id, month) * t.salaryValue / 100).round();

  /// Salary expenses already recorded for the teacher in [month].
  int salaryPaid(Teacher t, String month) => expenses
      .where((e) => e.category == 'Maosh' && e.teacherId == t.id && e.forMonth == month)
      .fold(0, (a, e) => a + e.amount);

  int incomeIn(String month) =>
      payments.where((p) => monthKey(p.date) == month).fold(0, (a, p) => a + p.amount);
  int expenseIn(String month) =>
      expenses.where((p) => monthKey(p.date) == month).fold(0, (a, p) => a + p.amount);
}

/// Attendance numbers for one student (or a whole group) in a month (or all time).
class AttendanceStat {
  int came = 0, missed = 0;
  int get total => came + missed;
  /// Percent present, or -1 when nothing was marked.
  int get percent => total == 0 ? -1 : (came * 100 / total).round();
}

extension StoreStats on Store {
  AttendanceStat attendanceStat({String? studentId, String? groupId, String? month}) {
    final st = AttendanceStat();
    for (final e in attendance.entries) {
      if (groupId != null && !e.key.startsWith('$groupId|')) continue;
      if (month != null && !e.key.contains('|$month-')) continue;
      e.value.forEach((sid, v) {
        if (studentId != null && sid != studentId) return;
        v ? st.came++ : st.missed++;
      });
    }
    return st;
  }

  /// Money expected from a group's active students in [month] (price minus discounts).
  int expectedFor(Group g, String month) {
    var t = 0;
    for (final s in students) {
      if (s.archived) continue;
      for (final e in s.enrollments) {
        if (e.groupId != g.id || e.start.compareTo(month) > 0) continue;
        if (e.end != null && e.end!.compareTo(month) < 0) continue;
        t += (g.price - e.discount).clamp(0, 1 << 40);
      }
    }
    return t;
  }

  /// Students whose birthday (dd.MM.yyyy) falls within [days] days from today. Value = days left.
  List<(Student, int)> birthdays({int days = 7}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final out = <(Student, int)>[];
    for (final s in students.where((s) => !s.archived)) {
      final m = RegExp(r'^(\d{1,2})[./-](\d{1,2})').firstMatch(s.birthDate.trim());
      if (m == null) continue;
      final d = int.parse(m[1]!), mo = int.parse(m[2]!);
      if (mo < 1 || mo > 12 || d < 1 || d > 31) continue;
      var b = DateTime(today.year, mo, d);
      if (b.isBefore(today)) b = DateTime(today.year + 1, mo, d);
      final left = b.difference(today).inDays;
      if (left <= days) out.add((s, left));
    }
    out.sort((a, b) => a.$2.compareTo(b.$2));
    return out;
  }

  /// Age in years from dd.MM.yyyy, or null.
  int? ageOf(Student s) {
    final m = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-]?(\d{4})').firstMatch(s.birthDate.trim());
    if (m == null) return null;
    final b = DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
    final n = DateTime.now();
    var a = n.year - b.year;
    if (n.month < b.month || (n.month == b.month && n.day < b.day)) a--;
    return a;
  }
}
