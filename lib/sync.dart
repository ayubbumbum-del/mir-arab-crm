import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'data.dart';

/// Cloud sync through Firebase Realtime Database (REST API).
///
/// Every record is stored at `/centers/main/<collection>/<id>` as
/// `{"v": <record json>, "u": <updated ms>, "d": <deleted?>}`. On each sync the
/// local changes since the last sync get a fresh timestamp, the remote copy is
/// downloaded, and for every record the newest version wins.
/// This center's Firebase project (not secret: access needs the email + password account).
const defaultApiKey = 'AIzaSyD3EBlEFijzPnvHhGgK5fqSLRDG5HK_7No';
const defaultDbUrl = 'https://mir-arab-crm-default-rtdb.firebaseio.com';

class CloudSync extends ChangeNotifier {
  final Store store;
  CloudSync(this.store);

  // config
  String apiKey = '';
  String dbUrl = '';
  String email = '';
  String refreshToken = '';

  // runtime
  String? _idToken;
  DateTime? _idTokenExpiry;
  bool busy = false;
  String? lastError;
  DateTime? lastSync;
  Timer? _debounce;
  Timer? _periodic;
  bool _again = false;

  /// Runs after each successful sync (publishes the student / teacher app documents).
  Future<void> Function(String dbUrl, String token)? afterSync;

  /// key "collection/id" -> {"h": hash of json, "u": updated ms}
  Map<String, Map<String, dynamic>> _synced = {};
  File? _cfgFile, _stateFile;

  @visibleForTesting
  void setupForTest(String url, String token) {
    apiKey = 'test';
    dbUrl = url;
    refreshToken = 'test';
    _idToken = token;
    _idTokenExpiry = DateTime.now().add(const Duration(hours: 1));
  }

  bool get configured => apiKey.isNotEmpty && dbUrl.isNotEmpty && refreshToken.isNotEmpty;

  Future<void> init() async {
    final dir = await getApplicationSupportDirectory();
    _cfgFile = File('${dir.path}${Platform.pathSeparator}sync_config.json');
    _stateFile = File('${dir.path}${Platform.pathSeparator}sync_state.json');
    try {
      if (await _cfgFile!.exists()) {
        final j = jsonDecode(await _cfgFile!.readAsString());
        apiKey = j['apiKey'] ?? '';
        dbUrl = j['dbUrl'] ?? '';
        email = j['email'] ?? '';
        refreshToken = j['refreshToken'] ?? '';
      }
      if (await _stateFile!.exists()) {
        final j = jsonDecode(await _stateFile!.readAsString()) as Map;
        _synced = j.map((k, v) => MapEntry(k as String, Map<String, dynamic>.from(v as Map)));
      }
    } catch (_) {}
    store.onChanged = () {
      if (!configured) return;
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 2), sync);
    };
    _periodic = Timer.periodic(const Duration(seconds: 20), (_) {
      if (configured) sync();
    });
    if (configured) unawaited(sync());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _periodic?.cancel();
    super.dispose();
  }

  Future<void> _saveCfg() async {
    await _cfgFile?.writeAsString(jsonEncode(
        {'apiKey': apiKey, 'dbUrl': dbUrl, 'email': email, 'refreshToken': refreshToken}));
  }

  Future<void> _saveState() async {
    await _stateFile?.writeAsString(jsonEncode(_synced));
  }

  /// Sign in with the Firebase email/password account and remember the session.
  Future<void> connect({required String apiKey, required String dbUrl, required String email, required String password}) async {
    var url = dbUrl.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (!url.startsWith('http')) url = 'https://$url';
    final r = await http.post(
      Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${apiKey.trim()}'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim(), 'password': password, 'returnSecureToken': true}),
    );
    final j = jsonDecode(r.body);
    if (r.statusCode != 200) throw _authError(j);
    this.apiKey = apiKey.trim();
    this.dbUrl = url;
    this.email = email.trim();
    refreshToken = j['refreshToken'];
    _idToken = j['idToken'];
    _idTokenExpiry = DateTime.now().add(Duration(seconds: int.parse('${j['expiresIn']}') - 60));
    // A fresh connection: treat everything local as not yet synced, so it merges with the cloud.
    _synced = {};
    await _saveCfg();
    await _saveState();
    await sync();
    if (lastError != null) throw lastError!;
  }

  Future<void> disconnect() async {
    apiKey = dbUrl = email = refreshToken = '';
    _idToken = null;
    _synced = {};
    lastSync = null;
    lastError = null;
    await _saveCfg();
    await _saveState();
    notifyListeners();
  }

  String _authError(dynamic j) {
    final m = (j is Map && j['error'] is Map) ? '${j['error']['message']}' : '$j';
    if (m.contains('INVALID_LOGIN_CREDENTIALS') || m.contains('INVALID_PASSWORD') || m.contains('EMAIL_NOT_FOUND')) {
      return "Email yoki parol noto'g'ri";
    }
    if (m.contains('API_KEY') || m.contains('API key')) return "Web API key noto'g'ri";
    if (m.contains('OPERATION_NOT_ALLOWED')) return "Firebase'da Email/Password kirish yoqilmagan";
    return m;
  }

  Future<String> _token() async {
    if (_idToken != null && _idTokenExpiry != null && DateTime.now().isBefore(_idTokenExpiry!)) return _idToken!;
    final r = await http.post(
      Uri.parse('https://securetoken.googleapis.com/v1/token?key=$apiKey'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: 'grant_type=refresh_token&refresh_token=${Uri.encodeQueryComponent(refreshToken)}',
    );
    final j = jsonDecode(r.body);
    if (r.statusCode != 200) throw _authError(j);
    _idToken = j['id_token'];
    refreshToken = j['refresh_token'] ?? refreshToken;
    _idTokenExpiry = DateTime.now().add(Duration(seconds: int.parse('${j['expires_in']}') - 60));
    await _saveCfg();
    return _idToken!;
  }

  /// All local records as key -> json.
  Map<String, dynamic> _localRecords() {
    final out = <String, dynamic>{};
    void add(String col, Iterable<dynamic> items) {
      for (final e in items) {
        final j = e.toJson() as Map<String, dynamic>;
        out['$col/${j['id']}'] = j;
      }
    }

    add('teachers', store.teachers);
    add('groups', store.groups);
    add('students', store.students);
    add('payments', store.payments);
    add('expenses', store.expenses);
    add('leads', store.leads);
    store.attendance.forEach((k, v) => out['attendance/${_attKey(k)}'] = {'k': k, 'm': v});
    // newer data lives in the "extra" node, so older app versions (which read only "main") leave it alone
    store.lessons.forEach((k, v) {
      if (!v.isEmpty) out['lessons/${_attKey(k)}'] = {'k': k, ...v.toJson()};
    });
    add('notices', store.notices);
    out['meta/center'] = {'centerName': store.centerName, 'adminPin': store.adminPin};
    return out;
  }

  /// Collections stored under /centers/extra instead of /centers/main.
  static const extraCols = {'lessons', 'notices'};

  // Firebase keys cannot contain . $ # [ ] /
  String _attKey(String k) => k.replaceAll(RegExp(r'[.$#\[\]/]'), '_');

  void _applyRecords(Map<String, dynamic> recs) {
    List<Map> of(String col) =>
        recs.entries.where((e) => e.key.startsWith('$col/')).map((e) => e.value as Map).toList();
    store.teachers = of('teachers').map(Teacher.fromJson).toList();
    store.groups = of('groups').map(Group.fromJson).toList();
    store.students = of('students').map(Student.fromJson).toList();
    store.payments = of('payments').map(Payment.fromJson).toList();
    store.expenses = of('expenses').map(Expense.fromJson).toList();
    store.leads = of('leads').map(Lead.fromJson).toList();
    store.attendance = {
      for (final a in of('attendance'))
        a['k'] as String: (a['m'] as Map).map((x, y) => MapEntry(x as String, y as bool)),
    };
    store.lessons = {
      for (final a in of('lessons')) a['k'] as String: Lesson.fromJson(a),
    };
    store.notices = of('notices').map(Notice.fromJson).toList();
    final meta = recs['meta/center'];
    if (meta is Map && meta['centerName'] != null) store.centerName = meta['centerName'];
    if (meta is Map) store.adminPin = '${meta['adminPin'] ?? ''}';
  }

  Future<void> sync() async {
    if (!configured) return;
    if (busy) {
      _again = true;
      return;
    }
    busy = true;
    notifyListeners();
    try {
      final token = await _token();
      final base = '$dbUrl/centers/main';
      final extraBase = '$dbUrl/centers/extra';
      final now = DateTime.now().millisecondsSinceEpoch;

      // 1. local state with timestamps
      final local = _localRecords();
      final localU = <String, int>{}; // key -> updated
      final localDeleted = <String, int>{};
      final changed = <String>{};
      for (final e in local.entries) {
        final h = jsonEncode(e.value);
        final prev = _synced[e.key];
        if (prev == null || prev['h'] != h) {
          changed.add(e.key);
          localU[e.key] = now;
        } else {
          localU[e.key] = (prev['u'] as num).toInt();
        }
      }
      for (final e in _synced.entries) {
        if (!local.containsKey(e.key) && e.value['h'] != null) {
          localDeleted[e.key] = now;
          changed.add(e.key);
        }
      }

      // 2. remote state
      final remote = <String, Map>{};
      for (final node in [base, extraBase]) {
        final r = await http.get(Uri.parse('$node.json?auth=$token'));
        if (r.statusCode != 200) throw _dbError(r);
        final remoteRaw = jsonDecode(r.body);
        if (remoteRaw is Map) {
          remoteRaw.forEach((col, items) {
            if (items is Map && (node == base) != extraCols.contains(col)) {
              items.forEach((id, rec) {
                if (rec is Map) remote['$col/$id'] = rec;
              });
            }
          });
        }
      }

      // 3. merge, newest wins
      final merged = Map<String, dynamic>.from(local);
      final push = <String, dynamic>{};
      final newSynced = <String, Map<String, dynamic>>{};
      final keys = {...local.keys, ...remote.keys, ...localDeleted.keys};
      var remoteApplied = false;
      for (final k in keys) {
        final rem = remote[k];
        final remU = rem == null ? -1 : (rem['u'] as num? ?? 0).toInt();
        final locU = localU[k] ?? localDeleted[k] ?? -1;
        final locDel = localDeleted.containsKey(k);
        if (rem != null && remU > locU) {
          // remote wins
          if (rem['d'] == true) {
            if (merged.remove(k) != null) remoteApplied = true;
            newSynced[k] = {'u': remU};
          } else {
            final v = rem['v'];
            if (jsonEncode(v) != jsonEncode(merged[k])) remoteApplied = true;
            merged[k] = v;
            newSynced[k] = {'h': jsonEncode(v), 'u': remU};
          }
        } else if (locDel) {
          push[k] = {'d': true, 'u': locU};
          newSynced[k] = {'u': locU};
        } else if (local.containsKey(k)) {
          if (changed.contains(k) || rem == null || rem['d'] == true) {
            push[k] = {'v': local[k], 'u': locU};
          }
          newSynced[k] = {'h': jsonEncode(local[k]), 'u': locU};
        } else {
          // only a remote tombstone that we never had
          newSynced[k] = {'u': remU};
        }
      }

      // 4. upload
      final pushMain = <String, dynamic>{}, pushExtra = <String, dynamic>{};
      push.forEach((k, v) => (extraCols.contains(k.split('/').first) ? pushExtra : pushMain)[k] = v);
      for (final (node, body) in [(base, pushMain), (extraBase, pushExtra)]) {
        if (body.isEmpty) continue;
        final p = await http.patch(Uri.parse('$node.json?auth=$token'), body: jsonEncode(body));
        if (p.statusCode != 200) throw _dbError(p);
      }

      // 5. apply
      if (remoteApplied) {
        _applyRecords(merged);
        await store.save(fromSync: true);
        // Re-hash with the app's own encoding so unchanged records are not re-sent.
        final norm = _localRecords();
        for (final e in newSynced.entries) {
          if (e.value['h'] != null && norm.containsKey(e.key)) e.value['h'] = jsonEncode(norm[e.key]);
        }
      }
      _synced = newSynced;
      await _saveState();
      lastSync = DateTime.now();
      lastError = null;
      if (afterSync != null) await afterSync!(dbUrl, token);
    } on SocketException {
      lastError = "Internet yo'q";
    } catch (e) {
      lastError = '$e';
    } finally {
      busy = false;
      notifyListeners();
    }
    if (_again) {
      _again = false;
      unawaited(sync());
    }
  }

  String _dbError(http.Response r) {
    if (r.statusCode == 401 || r.statusCode == 403) return "Bazaga ruxsat yo'q (Rules sozlamasini tekshiring)";
    if (r.statusCode == 404) return "Database URL noto'g'ri";
    return 'Server xatosi ${r.statusCode}: ${r.body}';
  }
}
