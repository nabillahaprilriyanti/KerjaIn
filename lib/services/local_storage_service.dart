import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';

class LocalStorageService {
  static const String _profileKey = 'operator_profile_v1';
  static const String _operatorsListKey = 'registered_operators_v1';
  static const String _sessionRoleKey = 'session_role_v1';
  static const String _logsKey = 'daily_logs_v1';
  static const String _reminderKey = 'reminder_settings_v1';

  static const String defaultAdminNip = 'admin';
  static const String defaultAdminPassword = '1234';

  bool isAdminCredentials(String nip, String password) {
    return nip.trim().toLowerCase() == defaultAdminNip &&
        password.trim() == defaultAdminPassword;
  }

  Future<String?> getSessionRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_sessionRoleKey);
  }

  Future<void> setSessionRole(String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionRoleKey, role);
  }

  Future<OperatorProfile?> getProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return OperatorProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveProfile(OperatorProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
    await prefs.setString(_sessionRoleKey, 'operator');
    await upsertRegisteredOperator(profile);
  }

  Future<void> clearProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_profileKey);
    await prefs.remove(_sessionRoleKey);
  }

  Future<List<OperatorProfile>> getRegisteredOperators() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_operatorsListKey);
    final list = <OperatorProfile>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        list.addAll(
          decoded.map(
            (e) => OperatorProfile.fromJson(e as Map<String, dynamic>),
          ),
        );
      } catch (_) {}
    }

    // Ensure currently active profile is also included
    final current = await getProfile();
    if (current != null && current.name.isNotEmpty) {
      final exists = list.any(
        (p) =>
            p.name.toLowerCase() == current.name.toLowerCase() &&
            p.jalur.toLowerCase() == current.jalur.toLowerCase(),
      );
      if (!exists) {
        list.insert(0, current);
      }
    }
    return list;
  }

  Future<OperatorProfile?> authenticateOperator(
    String nip,
    String password,
  ) async {
    final operators = await getRegisteredOperators();
    final targetNip = nip.trim().toLowerCase();
    for (final op in operators) {
      if (op.employeeId.toLowerCase() == targetNip &&
          op.password == password.trim()) {
        return op;
      }
    }
    return null;
  }

  Future<void> upsertRegisteredOperator(OperatorProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_operatorsListKey);
    final list = <OperatorProfile>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        list.addAll(
          decoded.map(
            (e) => OperatorProfile.fromJson(e as Map<String, dynamic>),
          ),
        );
      } catch (_) {}
    }

    final idx = list.indexWhere(
      (p) =>
          (profile.employeeId.isNotEmpty &&
              p.employeeId.toLowerCase() == profile.employeeId.toLowerCase()) ||
          (p.name.toLowerCase() == profile.name.toLowerCase() &&
              p.jalur.toLowerCase() == profile.jalur.toLowerCase()),
    );
    if (idx >= 0) {
      list[idx] = profile;
    } else {
      list.insert(0, profile);
    }

    await prefs.setString(
      _operatorsListKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> deleteRegisteredOperator(OperatorProfile target) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getRegisteredOperators();
    list.removeWhere(
      (p) =>
          p.name.toLowerCase() == target.name.toLowerCase() &&
          p.jalur.toLowerCase() == target.jalur.toLowerCase() &&
          p.defaultShift == target.defaultShift,
    );
    await prefs.setString(
      _operatorsListKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<DailyLog>> getLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_logsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final logs = decoded
          .map((e) => DailyLog.fromJson(e as Map<String, dynamic>))
          .toList();
      logs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return logs;
    } catch (_) {
      return [];
    }
  }

  Future<void> addLog(DailyLog log) async {
    final logs = await getLogs();
    logs.insert(0, log);
    await _saveLogs(logs);
  }

  Future<void> updateLog(DailyLog updatedLog) async {
    final logs = await getLogs();
    final idx = logs.indexWhere((item) => item.id == updatedLog.id);
    if (idx >= 0) {
      logs[idx] = updatedLog;
      await _saveLogs(logs);
    }
  }

  Future<void> deleteLog(String id) async {
    final logs = await getLogs();
    logs.removeWhere((item) => item.id == id);
    await _saveLogs(logs);
  }

  Future<bool> hasSubmittedToday({DateTime? now}) async {
    final todayKey = IndonesianDateFormatter.toDateKey(now ?? DateTime.now());
    final logs = await getLogs();
    return logs.any((log) => log.dateKey == todayKey);
  }

  Future<void> _saveLogs(List<DailyLog> logs) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(logs.map((e) => e.toJson()).toList());
    await prefs.setString(_logsKey, encoded);
  }

  Future<ReminderSettings> getReminderSettings({String? fallbackShift}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_reminderKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        return ReminderSettings.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } catch (_) {}
    }
    final defaultTime = AppConstants.defaultReminderTimeForShift(
      fallbackShift ?? 'Shift 1',
    );
    return ReminderSettings(
      enabled: true,
      hour: defaultTime.hour,
      minute: defaultTime.minute,
    );
  }

  Future<void> saveReminderSettings(ReminderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_reminderKey, jsonEncode(settings.toJson()));
  }
}
