import '../models/app_models.dart';
import 'date_formatter.dart';

class QrPayloadBuilder {
  QrPayloadBuilder._();

  static String unitLabel(DailyLog log) {
    if (log.jalur.isEmpty) return 'Gantry Crane Open Storage';
    return 'Gantry Crane Jalur ${log.jalur}';
  }

  static String formatApproveTimestamp(DateTime dt) {
    return '${IndonesianDateFormatter.formatFullDate(dt)}, ${IndonesianDateFormatter.formatTime(dt)}';
  }

  static String buildQrText(DailyLog log) {
    final approval = log.approval;
    if (approval == null) return '';

    final tanggal = IndonesianDateFormatter.formatFullDate(log.createdAt);
    final unit = unitLabel(log);
    final waktuApprove = formatApproveTimestamp(approval.approvedAt);

    return 'APPROVED - DAILY CHECKLIST CRANE\n'
        'ID Laporan : ${approval.reportCode}\n'
        'Tanggal    : $tanggal\n'
        'Unit       : $unit\n'
        'Operator   : ${log.operatorName}\n'
        'Disetujui  : ${approval.approverName} (${approval.approverRole} - NIP: ${approval.approverNip})\n'
        'Waktu      : $waktuApprove\n'
        'Status     : VALID';
  }
}
