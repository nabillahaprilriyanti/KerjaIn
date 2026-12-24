import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import 'date_formatter.dart';
import 'qr_payload_builder.dart';

class PdfReportExporter {
  PdfReportExporter._();

  static final PdfColor _primaryBlue = PdfColor.fromInt(0xFF38BDF8);
  static final PdfColor _softBlue = PdfColor.fromInt(0xFFE0F2FE);
  static final PdfColor _white = PdfColor.fromInt(0xFFFFFFFF);
  static final PdfColor _black = PdfColor.fromInt(0xFF000000);
  static final PdfColor _borderGray = PdfColor.fromInt(0xFFE2E8F0);

  static String buildPdfFileName(DailyLog log) {
    final code = log.approval?.reportCode ?? log.dateKey;
    return 'Daily_Checklist_Crane_$code.pdf';
  }

  static Future<Uint8List> buildPdfBytes(DailyLog log) async {
    final doc = pw.Document();
    final tanggal = IndonesianDateFormatter.formatFullDate(log.createdAt);
    final waktuSubmit = IndonesianDateFormatter.formatTime(log.createdAt);
    final unit = QrPayloadBuilder.unitLabel(log);
    final reportId = log.approval?.reportCode ?? 'Pending Approval';

    // Map checked items by number (1..15) so SOP table always lists all 15 items
    final Map<int, ChecklistItemResult> byNumber = {
      for (final item in log.items) item.number: item,
    };

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          // Header Banner
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _primaryBlue,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'DAILY CHECKLIST OPERATOR CRANE (SOP)',
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: _white,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Status: ${log.approvalStatusLabel}',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _white,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Metadata Grid
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: _softBlue,
              border: pw.Border.all(color: _borderGray, width: 1),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              children: [
                _metaRow('ID Laporan', reportId, 'Tanggal', tanggal),
                pw.SizedBox(height: 4),
                _metaRow('Nomor Unit Crane', unit, 'Shift', log.shift),
                pw.SizedBox(height: 4),
                _metaRow(
                  'Nama Operator',
                  log.operatorName,
                  'NIP Operator',
                  log.employeeId.isEmpty ? '-' : log.employeeId,
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // SOP Checklist Table
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: _borderGray, width: 0.8),
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _black,
            ),
            headerDecoration: pw.BoxDecoration(color: _softBlue),
            cellStyle: pw.TextStyle(fontSize: 9, color: _black),
            cellDecoration: (index, data, rowNum) =>
                pw.BoxDecoration(color: _white),
            columnWidths: {
              0: const pw.FixedColumnWidth(28),
              1: const pw.FlexColumnWidth(3),
              2: const pw.FixedColumnWidth(58),
              3: const pw.FlexColumnWidth(2.5),
            },
            cellAlignments: {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              3: pw.Alignment.centerLeft,
            },
            headers: ['No', 'Item Kegiatan', 'Status', 'Catatan'],
            data: List.generate(AppConstants.routineActivities.length, (i) {
              final num = i + 1;
              final item = byNumber[num];
              final statusText = item == null
                  ? 'N/A'
                  : (item.status == CheckStatus.ok ? 'OK' : 'Not OK');
              final noteText = item?.keterangan ?? '';
              return [
                '$num',
                AppConstants.routineActivities[i],
                statusText,
                noteText.isEmpty ? '-' : noteText,
              ];
            }),
          ),

          if (log.notes.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: _white,
                border: pw.Border.all(color: _borderGray, width: 0.8),
              ),
              child: pw.Text(
                'Catatan Tambahan: ${log.notes}',
                style: pw.TextStyle(fontSize: 9, color: _black),
              ),
            ),
          ],

          pw.SizedBox(height: 20),

          // Footer: Area Pengesahan
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _white,
              border: pw.Border.all(color: _borderGray, width: 1),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Left: Operator & Submit Timestamp
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Diperiksa Oleh (Operator):',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: _black,
                        ),
                      ),
                      pw.SizedBox(height: 12),
                      pw.Text(
                        log.operatorName,
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          color: _black,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Disubmit: $tanggal, $waktuSubmit',
                        style: pw.TextStyle(fontSize: 8, color: _black),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 16),
                // Right: E-Sign QR Code or Pending Approval
                pw.Expanded(
                  child: log.isApproved
                      ? pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.BarcodeWidget(
                              barcode: pw.Barcode.qrCode(),
                              data: QrPayloadBuilder.buildQrText(log),
                              width: 64,
                              height: 64,
                              color: _black,
                              backgroundColor: _white,
                            ),
                            pw.SizedBox(height: 6),
                            pw.Text(
                              'Ditandatangani secara elektronik oleh: ${log.approval!.approverName} (${log.approval!.approverRole}) | NIP: ${log.approval!.approverNip} | ${QrPayloadBuilder.formatApproveTimestamp(log.approval!.approvedAt)}',
                              textAlign: pw.TextAlign.right,
                              style: pw.TextStyle(fontSize: 7.5, color: _black),
                            ),
                          ],
                        )
                      : pw.Container(
                          alignment: pw.Alignment.centerRight,
                          padding: const pw.EdgeInsets.symmetric(vertical: 18),
                          child: pw.Text(
                            'Menunggu Persetujuan',
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: _black,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _metaRow(
    String label1,
    String val1,
    String label2,
    String val2,
  ) {
    return pw.Row(
      children: [
        pw.Expanded(
          child: pw.Text(
            '$label1: $val1',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _black,
            ),
          ),
        ),
        pw.Expanded(
          child: pw.Text(
            '$label2: $val2',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _black,
            ),
          ),
        ),
      ],
    );
  }

  /// Saves PDF locally on mobile/desktop (or shares on Web) and returns the file path if saved locally.
  static Future<String?> exportPdf(DailyLog log) async {
    final bytes = await buildPdfBytes(log);
    final fileName = buildPdfFileName(log);

    if (kIsWeb) {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, mimeType: 'application/pdf', name: fileName),
          ],
          subject: fileName,
        ),
      );
      return null;
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// Opens native Share sheet (WhatsApp, Email, etc.) with the generated PDF.
  static Future<void> sharePdf(DailyLog log) async {
    final bytes = await buildPdfBytes(log);
    final fileName = buildPdfFileName(log);

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, mimeType: 'application/pdf', name: fileName),
        ],
        subject: 'Daily Checklist Operator Crane - $fileName',
      ),
    );
  }
}
