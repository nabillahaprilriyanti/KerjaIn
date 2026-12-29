import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/supabase_config.dart';
import '../models/app_models.dart';

class SupabaseService {
  final http.Client _client;
  final String _baseUrl;
  final String _anonKey;

  SupabaseService({
    http.Client? client,
    String? baseUrl,
    String? anonKey,
  })  : _client = client ?? http.Client(),
        _baseUrl = (baseUrl ?? SupabaseConfig.supabaseUrl).trim(),
        _anonKey = (anonKey ?? SupabaseConfig.supabaseAnonKey).trim();

  bool get isConfigured => _baseUrl.isNotEmpty && _anonKey.isNotEmpty;

  Map<String, String> _headers({bool upsert = false}) {
    return {
      'apikey': _anonKey,
      'Authorization': 'Bearer $_anonKey',
      'Content-Type': 'application/json',
      if (upsert) 'Prefer': 'resolution=merge-duplicates,return=minimal',
    };
  }

  Uri _restUri(String table, [Map<String, String>? query]) {
    final cleanBase = _baseUrl.endsWith('/')
        ? _baseUrl.substring(0, _baseUrl.length - 1)
        : _baseUrl;
    return Uri.parse('$cleanBase/rest/v1/$table').replace(
      queryParameters: query,
    );
  }

  static const Duration _timeout = Duration(seconds: 8);

  // ---------------- Operators ----------------

  Future<List<OperatorProfile>?> fetchOperators() async {
    if (!isConfigured) return null;
    try {
      final res = await _client
          .get(
            _restUri('operators', {'select': '*', 'order': 'updated_at.desc'}),
            headers: _headers(),
          )
          .timeout(_timeout);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final rows = jsonDecode(res.body) as List<dynamic>;
        return rows.map((r) => _operatorFromRow(r as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    return null;
  }

  Future<bool> upsertOperator(OperatorProfile profile) async {
    if (!isConfigured) return false;
    try {
      final res = await _client
          .post(
            _restUri('operators'),
            headers: _headers(upsert: true),
            body: jsonEncode({
              'employee_id': profile.employeeId,
              'name': profile.name,
              'password': profile.password,
              'jalur': profile.jalur,
              'default_shift': profile.defaultShift,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            }),
          )
          .timeout(_timeout);
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteOperator(String employeeId) async {
    if (!isConfigured || employeeId.trim().isEmpty) return false;
    try {
      final res = await _client
          .delete(
            _restUri('operators', {'employee_id': 'eq.${employeeId.trim()}'}),
            headers: _headers(),
          )
          .timeout(_timeout);
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  // ---------------- Admins ----------------

  Future<List<AdminProfile>?> fetchAdmins() async {
    if (!isConfigured) return null;
    try {
      final res = await _client
          .get(
            _restUri('admins', {'select': '*', 'order': 'updated_at.desc'}),
            headers: _headers(),
          )
          .timeout(_timeout);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final rows = jsonDecode(res.body) as List<dynamic>;
        return rows.map((r) => _adminFromRow(r as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    return null;
  }

  Future<bool> upsertAdmin(AdminProfile admin) async {
    if (!isConfigured) return false;
    try {
      final res = await _client
          .post(
            _restUri('admins'),
            headers: _headers(upsert: true),
            body: jsonEncode({
              'employee_id': admin.employeeId,
              'name': admin.name,
              'password': admin.password,
              'role': admin.role,
              'approval_pin': admin.approvalPin,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            }),
          )
          .timeout(_timeout);
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  // ---------------- Daily Logs ----------------

  Future<List<DailyLog>?> fetchLogs() async {
    if (!isConfigured) return null;
    try {
      final res = await _client
          .get(
            _restUri('daily_logs', {'select': '*', 'order': 'created_at.desc'}),
            headers: _headers(),
          )
          .timeout(_timeout);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final rows = jsonDecode(res.body) as List<dynamic>;
        return rows.map((r) => _logFromRow(r as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    return null;
  }

  Future<bool> upsertLog(DailyLog log) async {
    if (!isConfigured) return false;
    try {
      final res = await _client
          .post(
            _restUri('daily_logs'),
            headers: _headers(upsert: true),
            body: jsonEncode({
              'id': log.id,
              'date_key': log.dateKey,
              'created_at': log.createdAt.toUtc().toIso8601String(),
              'operator_name': log.operatorName,
              'employee_id': log.employeeId,
              'jalur': log.jalur,
              'shift': log.shift,
              'items': log.items.map((e) => e.toJson()).toList(),
              'notes': log.notes,
              'foreman_name': log.foremanName,
              'approval': log.approval?.toJson(),
            }),
          )
          .timeout(_timeout);
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteLog(String id) async {
    if (!isConfigured) return false;
    try {
      final res = await _client
          .delete(
            _restUri('daily_logs', {'id': 'eq.$id'}),
            headers: _headers(),
          )
          .timeout(_timeout);
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  OperatorProfile _operatorFromRow(Map<String, dynamic> row) {
    return OperatorProfile(
      name: (row['name'] as String? ?? '').trim(),
      employeeId: (row['employee_id'] as String? ?? '').trim(),
      password: (row['password'] as String? ?? '').trim(),
      jalur: (row['jalur'] as String? ?? '').trim(),
      defaultShift: row['default_shift'] as String? ?? 'Shift 1',
    );
  }

  AdminProfile _adminFromRow(Map<String, dynamic> row) {
    return AdminProfile(
      name: (row['name'] as String? ?? '').trim(),
      employeeId: (row['employee_id'] as String? ?? '').trim(),
      password: (row['password'] as String? ?? '').trim(),
      role: (row['role'] as String? ?? 'Foreman').trim(),
      approvalPin: (row['approval_pin'] as String? ?? '1234').trim(),
    );
  }

  DailyLog _logFromRow(Map<String, dynamic> row) {
    final rawItems = row['items'] as List<dynamic>? ?? [];
    final rawApproval = row['approval'] as Map<String, dynamic>?;
    return DailyLog(
      id: row['id'] as String,
      dateKey: row['date_key'] as String? ?? '',
      createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
      operatorName: row['operator_name'] as String? ?? '',
      employeeId: row['employee_id'] as String? ?? '',
      jalur: row['jalur'] as String? ?? '',
      shift: row['shift'] as String? ?? 'Shift 1',
      items: rawItems
          .map((e) => ChecklistItemResult.fromJson(e as Map<String, dynamic>))
          .toList(),
      notes: row['notes'] as String? ?? '',
      foremanName: row['foreman_name'] as String? ?? '',
      approval: rawApproval != null ? ApprovalInfo.fromJson(rawApproval) : null,
    );
  }
}
