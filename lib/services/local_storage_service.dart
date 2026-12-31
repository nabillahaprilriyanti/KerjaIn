import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';
import 'supabase_service.dart';

class LocalStorageService {
  static const String _profileKey = 'operator_profile_v1';
  static const String _operatorsListKey = 'registered_operators_v1';
  static const String _adminsListKey = 'registered_admins_v1';
  static const String _activeAdminKey = 'active_admin_v1';
  static const String _sessionRoleKey = 'session_role_v1';
  static const String _logsKey = 'daily_logs_v1';
  static const String _reminderKey = 'reminder_settings_v1';
  static const String _approvalPinKey = 'approval_pin_v1';

  static const String defaultAdminNip = 'admin';
  static const String defaultAdminPassword = '1234';
  static const String defaultApprovalPin = '1234';

  final SupabaseService _supabase;

  LocalStorageService({SupabaseService? supabaseService})
      : _supabase = supabaseService ?? SupabaseService();

  bool isAdminCredentials(String nip, String password) {
    return nip.trim().toLowerCase() == defaultAdminNip &&
        password.trim() == defaultAdminPassword;
  }

  Future<String> getApprovalPin() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_approvalPinKey);
    if (saved == null || saved.trim().isEmpty) return defaultApprovalPin;
    return saved.trim();
  }

  Future<void> setApprovalPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_approvalPinKey, pin.trim());
  }

  Future<bool> verifyApprovalPin(String pin) async {
    final expected = await getApprovalPin();
    return pin.trim() == expected;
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
    await prefs.remove(_activeAdminKey);
    await prefs.remove(_sessionRoleKey);
  }

  Future<List<AdminProfile>> getRegisteredAdmins() async {
    final prefs = await SharedPreferences.getInstance();
    final local = _decodeAdmins(prefs.getString(_adminsListKey));
    final remote = await _supabase.fetchAdmins();
    if (remote == null) return local;

    final remoteIds = remote.map((e) => e.employeeId.toLowerCase()).toSet();
    final merged = List<AdminProfile>.from(remote);
    for (final a in local) {
      if (a.employeeId.isNotEmpty &&
          !remoteIds.contains(a.employeeId.toLowerCase())) {
        await _supabase.upsertAdmin(a);
        merged.add(a);
      }
    }
    await prefs.setString(
      _adminsListKey,
      jsonEncode(merged.map((e) => e.toJson()).toList()),
    );
    return merged;
  }

  List<AdminProfile> _decodeAdmins(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => AdminProfile.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAdminProfile(AdminProfile admin) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_adminsListKey);
    final list = <AdminProfile>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        list.addAll(
          decoded.map((e) => AdminProfile.fromJson(e as Map<String, dynamic>)),
        );
      } catch (_) {}
    }

    final idx = list.indexWhere(
      (a) => a.employeeId.toLowerCase() == admin.employeeId.toLowerCase(),
    );
    if (idx >= 0) {
      list[idx] = admin;
    } else {
      list.insert(0, admin);
    }
    await prefs.setString(
      _adminsListKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(_activeAdminKey, jsonEncode(admin.toJson()));
    if (admin.approvalPin.isNotEmpty) {
      await prefs.setString(_approvalPinKey, admin.approvalPin);
    }
    await prefs.setString(_sessionRoleKey, 'admin');

    await _supabase.upsertAdmin(admin);
  }

  Future<AdminProfile?> getActiveAdmin() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_activeAdminKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return AdminProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<AdminProfile?> authenticateAdmin(String nip, String password) async {
    final admins = await getRegisteredAdmins();
    final targetNip = nip.trim().toLowerCase();
    for (final a in admins) {
      if (a.employeeId.toLowerCase() == targetNip &&
          a.password == password.trim()) {
        return a;
      }
    }
    if (isAdminCredentials(nip, password)) {
      return const AdminProfile(
        name: 'Admin',
        employeeId: defaultAdminNip,
        password: defaultAdminPassword,
        role: 'SPV',
      );
    }
    return null;
  }

  Future<List<OperatorProfile>> getRegisteredOperators() async {
    final prefs = await SharedPreferences.getInstance();
    final local = await _getLocalOperatorsOnly();
    final current = await getProfile();
    if (current != null && current.name.isNotEmpty) {
      final existsLocally = local.any(
        (p) =>
            (current.employeeId.isNotEmpty &&
                p.employeeId.toLowerCase() ==
                    current.employeeId.toLowerCase()) ||
            p.name.toLowerCase() == current.name.toLowerCase(),
      );
      if (!existsLocally) {
        local.insert(0, current);
      }
    }

    final remote = await _supabase.fetchOperators();
    if (remote == null) return local;

    final remoteIds = remote.map((e) => e.employeeId.toLowerCase()).toSet();
    final merged = List<OperatorProfile>.from(remote);
    for (final op in local) {
      if (op.employeeId.isNotEmpty &&
          !remoteIds.contains(op.employeeId.toLowerCase())) {
        await _supabase.upsertOperator(op);
        merged.add(op);
      }
    }
    await prefs.setString(
      _operatorsListKey,
      jsonEncode(merged.map((e) => e.toJson()).toList()),
    );
    return merged;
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

    await _supabase.upsertOperator(profile);
  }

  Future<void> updateRegisteredOperator(
    OperatorProfile oldProfile,
    OperatorProfile updatedProfile,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await _getLocalOperatorsOnly();
    final idx = list.indexWhere(
      (p) =>
          (oldProfile.employeeId.isNotEmpty &&
              p.employeeId.toLowerCase() ==
                  oldProfile.employeeId.toLowerCase()) ||
          (p.name.toLowerCase() == oldProfile.name.toLowerCase() &&
              p.jalur.toLowerCase() == oldProfile.jalur.toLowerCase()),
    );
    if (idx >= 0) {
      list[idx] = updatedProfile;
    } else {
      list.insert(0, updatedProfile);
    }
    await prefs.setString(
      _operatorsListKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );

    final current = await getProfile();
    if (current != null &&
        ((oldProfile.employeeId.isNotEmpty &&
                current.employeeId.toLowerCase() ==
                    oldProfile.employeeId.toLowerCase()) ||
            current.name.toLowerCase() == oldProfile.name.toLowerCase())) {
      await prefs.setString(_profileKey, jsonEncode(updatedProfile.toJson()));
    }

    if (oldProfile.employeeId.isNotEmpty &&
        oldProfile.employeeId != updatedProfile.employeeId) {
      await _supabase.deleteOperator(oldProfile.employeeId);
    }
    await _supabase.upsertOperator(updatedProfile);
  }

  Future<void> deleteRegisteredOperator(OperatorProfile target) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await _getLocalOperatorsOnly();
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

    await _supabase.deleteOperator(target.employeeId);
  }

  Future<List<OperatorProfile>> _getLocalOperatorsOnly() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_operatorsListKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => OperatorProfile.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<DailyLog>> _getLocalLogsOnly() async {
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

  Future<List<DailyLog>> getLogs() async {
    final localLogs = await _getLocalLogsOnly();
    final remoteLogs = await _supabase.fetchLogs();
    if (remoteLogs == null) return localLogs;

    // Push any local-only logs (created while offline) to Supabase
    final remoteIds = remoteLogs.map((e) => e.id).toSet();
    final merged = List<DailyLog>.from(remoteLogs);
    for (final local in localLogs) {
      if (!remoteIds.contains(local.id)) {
        await _supabase.upsertLog(local);
        merged.add(local);
      }
    }
    merged.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    await _saveLogs(merged);
    return merged;
  }

  Future<void> addLog(DailyLog log) async {
    final logs = await _getLocalLogsOnly();
    logs.insert(0, log);
    await _saveLogs(logs);
    await _supabase.upsertLog(log);
  }

  Future<void> updateLog(DailyLog updatedLog) async {
    final logs = await _getLocalLogsOnly();
    final idx = logs.indexWhere((item) => item.id == updatedLog.id);
    if (idx >= 0) {
      logs[idx] = updatedLog;
      await _saveLogs(logs);
    }
    await _supabase.upsertLog(updatedLog);
  }

  Future<String> generateNextReportCode(DateTime date) async {
    const prefix = 'CHK-';
    final logs = await getLogs();
    int maxSeq = 0;
    for (final log in logs) {
      final code = log.approval?.reportCode ?? '';
      if (code.startsWith(prefix)) {
        final tail = code.substring(prefix.length).split('-').last;
        final seq = int.tryParse(tail) ?? 0;
        if (seq > maxSeq) maxSeq = seq;
      }
    }
    final nextSeq = (maxSeq + 1).toString().padLeft(3, '0');
    return '$prefix$nextSeq';
  }

  Future<DailyLog> approveLog({
    required DailyLog log,
    required String approverName,
    required String approverNip,
    required String approverRole,
    DateTime? nowOverride,
  }) async {
    final now = nowOverride ?? DateTime.now();
    final reportCode = await generateNextReportCode(now);
    final updated = log.copyWith(
      approval: ApprovalInfo(
        approverName: approverName.trim(),
        approverNip: approverNip.trim(),
        approverRole: approverRole.trim(),
        approvedAt: now,
        reportCode: reportCode,
      ),
    );
    await updateLog(updated);
    return updated;
  }

  Future<void> deleteLog(String id) async {
    final logs = await _getLocalLogsOnly();
    logs.removeWhere((item) => item.id == id);
    await _saveLogs(logs);
    await _supabase.deleteLog(id);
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
