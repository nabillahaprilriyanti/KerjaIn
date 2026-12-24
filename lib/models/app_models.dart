class OperatorProfile {
  final String name;
  final String employeeId;
  final String password;
  final String jalur;
  final String defaultShift;

  const OperatorProfile({
    required this.name,
    required this.employeeId,
    this.password = '',
    required this.jalur,
    required this.defaultShift,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'employeeId': employeeId,
        'password': password,
        'jalur': jalur,
        'defaultShift': defaultShift,
      };

  factory OperatorProfile.fromJson(Map<String, dynamic> json) {
    return OperatorProfile(
      name: (json['name'] as String? ?? '').trim(),
      employeeId: (json['employeeId'] as String? ?? '').trim(),
      password: (json['password'] as String? ?? '').trim(),
      jalur: (json['jalur'] as String? ?? '').trim(),
      defaultShift: json['defaultShift'] as String? ?? 'Shift 1',
    );
  }

  OperatorProfile copyWith({
    String? name,
    String? employeeId,
    String? password,
    String? jalur,
    String? defaultShift,
  }) {
    return OperatorProfile(
      name: name ?? this.name,
      employeeId: employeeId ?? this.employeeId,
      password: password ?? this.password,
      jalur: jalur ?? this.jalur,
      defaultShift: defaultShift ?? this.defaultShift,
    );
  }
}

class AdminProfile {
  final String name;
  final String employeeId;
  final String password;
  final String role; // Ass. Manager, Foreman, SPV
  final String approvalPin;

  const AdminProfile({
    required this.name,
    required this.employeeId,
    required this.password,
    required this.role,
    this.approvalPin = '1234',
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'employeeId': employeeId,
        'password': password,
        'role': role,
        'approvalPin': approvalPin,
      };

  factory AdminProfile.fromJson(Map<String, dynamic> json) {
    return AdminProfile(
      name: (json['name'] as String? ?? '').trim(),
      employeeId: (json['employeeId'] as String? ?? '').trim(),
      password: (json['password'] as String? ?? '').trim(),
      role: (json['role'] as String? ?? 'Foreman').trim(),
      approvalPin: (json['approvalPin'] as String? ?? '1234').trim(),
    );
  }
}

enum CheckStatus { ok, notOk }

class ChecklistItemResult {
  final int number;
  final String itemName;
  final CheckStatus status;
  final String keterangan;

  const ChecklistItemResult({
    required this.number,
    required this.itemName,
    required this.status,
    this.keterangan = '',
  });

  String get statusLabel => status == CheckStatus.ok ? 'OK' : 'N-OK';

  Map<String, dynamic> toJson() => {
        'number': number,
        'itemName': itemName,
        'status': statusLabel,
        'keterangan': keterangan,
      };

  factory ChecklistItemResult.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] as String? ?? 'OK').toUpperCase();
    return ChecklistItemResult(
      number: json['number'] as int? ?? 0,
      itemName: json['itemName'] as String? ?? '',
      status: rawStatus == 'N-OK' ? CheckStatus.notOk : CheckStatus.ok,
      keterangan: json['keterangan'] as String? ?? '',
    );
  }
}

class ApprovalInfo {
  final String approverName;
  final String approverNip;
  final String approverRole;
  final DateTime approvedAt;
  final String reportCode; // CHK-YYYYMMDD-XXX

  const ApprovalInfo({
    required this.approverName,
    required this.approverNip,
    required this.approverRole,
    required this.approvedAt,
    required this.reportCode,
  });

  Map<String, dynamic> toJson() => {
        'approverName': approverName,
        'approverNip': approverNip,
        'approverRole': approverRole,
        'approvedAt': approvedAt.toIso8601String(),
        'reportCode': reportCode,
      };

  factory ApprovalInfo.fromJson(Map<String, dynamic> json) {
    return ApprovalInfo(
      approverName: json['approverName'] as String? ?? '',
      approverNip: json['approverNip'] as String? ?? '',
      approverRole: json['approverRole'] as String? ?? '',
      approvedAt: DateTime.parse(json['approvedAt'] as String),
      reportCode: json['reportCode'] as String? ?? '',
    );
  }
}

class DailyLog {
  final String id;
  final String dateKey; // yyyy-MM-dd
  final DateTime createdAt;
  final String operatorName;
  final String employeeId;
  final String jalur;
  final String shift;
  final List<ChecklistItemResult> items;
  final String notes;
  final String foremanName;
  final ApprovalInfo? approval;

  const DailyLog({
    required this.id,
    required this.dateKey,
    required this.createdAt,
    required this.operatorName,
    required this.employeeId,
    required this.jalur,
    required this.shift,
    required this.items,
    required this.notes,
    this.foremanName = '',
    this.approval,
  });

  int get okCount => items.where((e) => e.status == CheckStatus.ok).length;
  int get notOkCount => items.where((e) => e.status == CheckStatus.notOk).length;
  bool get isApproved => approval != null;
  String get approvalStatusLabel =>
      isApproved ? 'Approved' : 'Pending Approval';

  /// Active for 1 hour after submission; locked afterwards.
  bool isEditable({DateTime? now}) {
    if (isApproved) return false;
    final current = now ?? DateTime.now();
    return current.difference(createdAt) <= const Duration(hours: 1);
  }

  DailyLog copyWith({
    ApprovalInfo? approval,
  }) {
    return DailyLog(
      id: id,
      dateKey: dateKey,
      createdAt: createdAt,
      operatorName: operatorName,
      employeeId: employeeId,
      jalur: jalur,
      shift: shift,
      items: items,
      notes: notes,
      foremanName: foremanName,
      approval: approval ?? this.approval,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateKey': dateKey,
        'createdAt': createdAt.toIso8601String(),
        'operatorName': operatorName,
        'employeeId': employeeId,
        'jalur': jalur,
        'shift': shift,
        'items': items.map((e) => e.toJson()).toList(),
        'notes': notes,
        'foremanName': foremanName,
        if (approval != null) 'approval': approval!.toJson(),
      };

  factory DailyLog.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>?;
    List<ChecklistItemResult> parsedItems;
    if (rawItems != null) {
      parsedItems = rawItems
          .map((e) => ChecklistItemResult.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      // Backward compatibility for earlier logs
      final oldActivities =
          (json['completedActivities'] as List<dynamic>? ?? [])
              .map((e) => e.toString())
              .toList();
      parsedItems = [
        for (int i = 0; i < oldActivities.length; i++)
          ChecklistItemResult(
            number: i + 1,
            itemName: oldActivities[i],
            status: CheckStatus.ok,
          ),
      ];
    }

    final rawApproval = json['approval'] as Map<String, dynamic>?;

    return DailyLog(
      id: json['id'] as String,
      dateKey: json['dateKey'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      operatorName: json['operatorName'] as String? ?? '',
      employeeId: json['employeeId'] as String? ?? '',
      jalur: json['jalur'] as String? ?? '',
      shift: json['shift'] as String? ?? 'Shift 1',
      items: parsedItems,
      notes: json['notes'] as String? ?? '',
      foremanName: json['foremanName'] as String? ?? '',
      approval: rawApproval != null ? ApprovalInfo.fromJson(rawApproval) : null,
    );
  }
}

class ReminderSettings {
  final bool enabled;
  final int hour;
  final int minute;

  const ReminderSettings({
    required this.enabled,
    required this.hour,
    required this.minute,
  });

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'hour': hour,
        'minute': minute,
      };

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    return ReminderSettings(
      enabled: json['enabled'] as bool? ?? true,
      hour: json['hour'] as int? ?? 14,
      minute: json['minute'] as int? ?? 30,
    );
  }

  ReminderSettings copyWith({
    bool? enabled,
    int? hour,
    int? minute,
  }) {
    return ReminderSettings(
      enabled: enabled ?? this.enabled,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
    );
  }

  String get formattedTime {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
