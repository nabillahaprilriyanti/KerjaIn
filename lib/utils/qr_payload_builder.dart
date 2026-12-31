import '../models/app_models.dart';
import 'date_formatter.dart';

class QrPayloadBuilder {
  QrPayloadBuilder._();

  static const String verifyBaseUrl =
      'https://nabillahaprilriyanti.github.io/KerjaIn/verify.html';

  static String unitLabel(DailyLog log) {
    if (log.jalur.isEmpty) return 'Gantry Crane Open Storage';
    return 'Gantry Crane Jalur ${log.jalur}';
  }

  static String formatApproveTimestamp(DateTime dt) {
    return '${IndonesianDateFormatter.formatFullDate(dt)}, ${IndonesianDateFormatter.formatTime(dt)}';
  }

  /// URL that opens the verified printout page with "STATUS: VALID" when scanned.
  static String buildQrText(DailyLog log) {
    if (log.approval == null) return '';
    return '$verifyBaseUrl?id=${Uri.encodeComponent(log.id)}';
  }
}
