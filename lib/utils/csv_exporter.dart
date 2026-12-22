import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import '../models/app_models.dart';
import '../utils/date_formatter.dart';

class CsvExporter {
  CsvExporter._();

  static String buildFileName(
    List<DailyLog> logs, {
    bool currentMonthOnly = false,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    if (currentMonthOnly) {
      final period = IndonesianDateFormatter.formatMonthYear(now);
      return 'daily operation check list ($period).csv';
    }

    if (logs.isEmpty) {
      final period = IndonesianDateFormatter.formatDateOnly(now);
      return 'daily operation check list ($period).csv';
    }

    DateTime minDate = logs.first.createdAt;
    DateTime maxDate = logs.first.createdAt;
    for (final log in logs) {
      if (log.createdAt.isBefore(minDate)) minDate = log.createdAt;
      if (log.createdAt.isAfter(maxDate)) maxDate = log.createdAt;
    }

    final startKey = IndonesianDateFormatter.toDateKey(minDate);
    final endKey = IndonesianDateFormatter.toDateKey(maxDate);
    final period = startKey == endKey
        ? IndonesianDateFormatter.formatDateOnly(minDate)
        : '${IndonesianDateFormatter.formatDateOnly(minDate)} - ${IndonesianDateFormatter.formatDateOnly(maxDate)}';

    return 'daily operation check list ($period).csv';
  }

  static String buildCsvContent(List<DailyLog> logs) {
    final buffer = StringBuffer();
    buffer.writeln(
      'Hari & Tanggal,Waktu Simpan,Operator / Nama,ID Karyawan,Jalur,Shift,No,List Item,Status (OK/N-OK),Keterangan Item,Catatan,Mengetahui (Foreman)',
    );

    for (final log in logs) {
      final dateStr =
          _escapeCsv(IndonesianDateFormatter.formatFullDate(log.createdAt));
      final timeStr =
          _escapeCsv(IndonesianDateFormatter.formatTime(log.createdAt));
      final nameStr = _escapeCsv(log.operatorName);
      final idStr = _escapeCsv(log.employeeId);
      final jalurStr = _escapeCsv(log.jalur);
      final shiftStr = _escapeCsv(log.shift);
      final notesStr = _escapeCsv(log.notes);
      final foremanStr = _escapeCsv(log.foremanName);

      if (log.items.isEmpty) {
        buffer.writeln(
          '$dateStr,$timeStr,$nameStr,$idStr,$jalurStr,$shiftStr,-,-,-,-,$notesStr,$foremanStr',
        );
      } else {
        for (final item in log.items) {
          final itemNameStr = _escapeCsv(item.itemName);
          final statusStr = _escapeCsv(item.statusLabel);
          final itemKetStr = _escapeCsv(item.keterangan);
          buffer.writeln(
            '$dateStr,$timeStr,$nameStr,$idStr,$jalurStr,$shiftStr,${item.number},$itemNameStr,$statusStr,$itemKetStr,$notesStr,$foremanStr',
          );
        }
      }
    }
    return buffer.toString();
  }

  static String _escapeCsv(String value) {
    final sanitized = value.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
    if (sanitized.contains(',') ||
        sanitized.contains('"') ||
        sanitized.contains('\n')) {
      return '"${sanitized.replaceAll('"', '""')}"';
    }
    return sanitized;
  }

  static Future<void> exportAndShare(
    List<DailyLog> logs, {
    bool currentMonthOnly = false,
  }) async {
    final csv = buildCsvContent(logs);
    final bytes = utf8.encode(csv);
    final fileName = buildFileName(logs, currentMonthOnly: currentMonthOnly);

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            mimeType: 'text/csv',
            name: fileName,
          ),
        ],
        subject: fileName,
      ),
    );
  }
}
