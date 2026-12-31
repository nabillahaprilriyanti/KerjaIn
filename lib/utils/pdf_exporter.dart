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

  static final PdfColor _navy = PdfColor.fromInt(0xFF0F1E3A);
  static final PdfColor _softBg = PdfColor.fromInt(0xFFF1F5F9);
  static final PdfColor _white = PdfColor.fromInt(0xFFFFFFFF);
  static final PdfColor _black = PdfColor.fromInt(0xFF000000);

  static String buildPdfFileName(DailyLog log) {
    final code = log.approval?.reportCode ?? log.dateKey;
    return 'Daily_Check_List_$code.pdf';
  }

  static pw.Widget _checkMark() {
    return pw.Center(
      child: pw.CustomPaint(
        size: const PdfPoint(10, 10),
        painter: (canvas, size) {
          canvas
            ..setStrokeColor(_black)
            ..setLineWidth(1.3)
            ..moveTo(1.5, 5.0)
            ..lineTo(4.0, 2.2)
            ..lineTo(8.8, 8.2)
            ..strokePath();
        },
      ),
    );
  }

  static Future<Uint8List> buildPdfBytes(DailyLog log) async {
    final doc = pw.Document();
    final tanggal = IndonesianDateFormatter.formatFullDate(log.createdAt);
    final waktuSubmit = IndonesianDateFormatter.formatTime(log.createdAt);
    final reportCode = log.approval?.reportCode;

    final Map<int, ChecklistItemResult> byNumber = {
      for (final item in log.items) item.number: item,
    };

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Container(
          decoration: pw.BoxDecoration(
            color: _white,
            border: pw.Border.all(color: _black, width: 1),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Top Title Row: DAILY CHECK LIST
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: pw.BoxDecoration(
                  color: _softBg,
                  border: pw.Border(
                    bottom: pw.BorderSide(color: _black, width: 1),
                  ),
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Center(
                        child: pw.Text(
                          'DAILY CHECK LIST',
                          style: pw.TextStyle(
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold,
                            color: _navy,
                          ),
                        ),
                      ),
                    ),
                    if (reportCode != null)
                      pw.Text(
                        reportCode,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                  ],
                ),
              ),

              // Second Box: GANTRY CRANE OPEN STORAGE | Jalur, Shift, Operator/Nama, Hari & Tanggal
              pw.Table(
                border: pw.TableBorder(
                  verticalInside: pw.BorderSide(color: _black, width: 1),
                  bottom: pw.BorderSide(color: _black, width: 1),
                ),
                columnWidths: {
                  0: const pw.FlexColumnWidth(4),
                  1: const pw.FlexColumnWidth(6),
                },
                children: [
                  pw.TableRow(
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 16,
                        ),
                        child: pw.Center(
                          child: pw.Column(
                            mainAxisAlignment: pw.MainAxisAlignment.center,
                            children: [
                              pw.Text(
                                'GANTRY CRANE',
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                  color: _black,
                                ),
                              ),
                              pw.SizedBox(height: 2),
                              pw.Text(
                                'OPEN STORAGE',
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                  color: _black,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          mainAxisAlignment: pw.MainAxisAlignment.center,
                          children: [
                            _infoLine(
                              'Jalur',
                              log.jalur.isEmpty ? '-' : log.jalur,
                            ),
                            _infoLine('Shift', log.shift),
                            _infoLine('Operator/ Nama', log.operatorName),
                            _infoLine('Hari & Tanggal', tanggal),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              // 5-Column Checklist Table: NO | LIST ITEM | OK | N-OK | KETERANGAN
              pw.Table(
                border: pw.TableBorder(
                  horizontalInside: pw.BorderSide(color: _black, width: 0.7),
                  verticalInside: pw.BorderSide(color: _black, width: 0.7),
                  bottom: pw.BorderSide(color: _black, width: 1),
                ),
                columnWidths: {
                  0: const pw.FixedColumnWidth(28),
                  1: const pw.FlexColumnWidth(2.6),
                  2: const pw.FixedColumnWidth(36),
                  3: const pw.FixedColumnWidth(38),
                  4: const pw.FlexColumnWidth(2.2),
                },
                children: [
                  // Header Row
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: _softBg),
                    children: [
                      _headerCell('NO'),
                      _headerCell('LIST ITEM'),
                      _headerCell('OK'),
                      _headerCell('N-OK'),
                      _headerCell('KETERANGAN'),
                    ],
                  ),
                  // 15 Item Rows
                  ...List.generate(AppConstants.routineActivities.length, (i) {
                    final num = i + 1;
                    final item = byNumber[num];
                    final isOk = item?.status == CheckStatus.ok;
                    final isNotOk = item?.status == CheckStatus.notOk;
                    final ket = item?.keterangan ?? '';

                    return pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: pw.Center(
                            child: pw.Text(
                              '$num',
                              style: pw.TextStyle(fontSize: 9, color: _black),
                            ),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: pw.Text(
                            AppConstants.routineActivities[i],
                            style: pw.TextStyle(fontSize: 9, color: _black),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 4),
                          child: isOk ? _checkMark() : pw.SizedBox(height: 10),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 4),
                          child:
                              isNotOk ? _checkMark() : pw.SizedBox(height: 10),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: pw.Text(
                            ket,
                            style: pw.TextStyle(fontSize: 8.5, color: _black),
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),

              // Catatan Box
              pw.Container(
                padding: const pw.EdgeInsets.fromLTRB(8, 6, 8, 10),
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: _black, width: 1),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Catatan :',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: _black,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Container(
                      width: double.infinity,
                      constraints: const pw.BoxConstraints(minHeight: 28),
                      child: pw.Text(
                        log.notes.isEmpty ? '-' : log.notes,
                        style: pw.TextStyle(fontSize: 9, color: _black),
                      ),
                    ),
                  ],
                ),
              ),

              // Footer Signature & E-Sign QR Area
              pw.Expanded(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'BPI, $tanggal',
                        style: pw.TextStyle(fontSize: 9.5, color: _black),
                      ),
                      pw.SizedBox(height: 10),
                      pw.Expanded(
                        child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            // Left: Di Check Oleh (Operator)
                            pw.Expanded(
                              child: pw.Column(
                                crossAxisAlignment:
                                    pw.CrossAxisAlignment.center,
                                mainAxisAlignment:
                                    pw.MainAxisAlignment.spaceBetween,
                                children: [
                                  pw.Text(
                                    'Di Check Oleh,',
                                    style: pw.TextStyle(
                                      fontSize: 9.5,
                                      color: _black,
                                    ),
                                  ),
                                  pw.Column(
                                    children: [
                                      pw.Text(
                                        log.operatorName,
                                        style: pw.TextStyle(
                                          fontSize: 10,
                                          fontWeight: pw.FontWeight.bold,
                                          color: _black,
                                        ),
                                      ),
                                      pw.Text(
                                        'Submit: $waktuSubmit',
                                        style: pw.TextStyle(
                                          fontSize: 8,
                                          color: _black,
                                        ),
                                      ),
                                      pw.SizedBox(height: 3),
                                      pw.Container(
                                        width: 150,
                                        height: 0.8,
                                        color: _black,
                                      ),
                                      pw.SizedBox(height: 3),
                                      pw.Text(
                                        'Operator Gantry Crane',
                                        style: pw.TextStyle(
                                          fontSize: 9,
                                          color: _black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            pw.SizedBox(width: 24),
                            // Right: Mengetahui (QR Code E-Sign or Pending)
                            pw.Expanded(
                              child: pw.Column(
                                crossAxisAlignment:
                                    pw.CrossAxisAlignment.center,
                                mainAxisAlignment:
                                    pw.MainAxisAlignment.spaceBetween,
                                children: [
                                  pw.Text(
                                    'Mengetahui,',
                                    style: pw.TextStyle(
                                      fontSize: 9.5,
                                      color: _black,
                                    ),
                                  ),
                                  pw.Column(
                                    children: [
                                      if (log.isApproved) ...[
                                        pw.Container(
                                          padding: const pw.EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: pw.BoxDecoration(
                                            border: pw.Border.all(
                                              color: _black,
                                              width: 1.2,
                                            ),
                                          ),
                                          child: pw.Column(
                                            children: [
                                              pw.Text(
                                                'APPROVED',
                                                style: pw.TextStyle(
                                                  fontSize: 10,
                                                  fontWeight:
                                                      pw.FontWeight.bold,
                                                  letterSpacing: 1.2,
                                                  color: _black,
                                                ),
                                              ),
                                              pw.SizedBox(height: 2),
                                              pw.Text(
                                                '${log.approval!.approverName} (${log.approval!.approverRole})',
                                                textAlign: pw.TextAlign.center,
                                                style: pw.TextStyle(
                                                  fontSize: 7.5,
                                                  fontWeight:
                                                      pw.FontWeight.bold,
                                                  color: _black,
                                                ),
                                              ),
                                              pw.Text(
                                                'NIP: ${log.approval!.approverNip} | ${QrPayloadBuilder.formatApproveTimestamp(log.approval!.approvedAt)}',
                                                textAlign: pw.TextAlign.center,
                                                style: pw.TextStyle(
                                                  fontSize: 6.8,
                                                  color: _black,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        pw.SizedBox(height: 4),
                                      ] else ...[
                                        pw.Padding(
                                          padding:
                                              const pw.EdgeInsets.symmetric(
                                            vertical: 16,
                                          ),
                                          child: pw.Text(
                                            'Menunggu Persetujuan',
                                            style: pw.TextStyle(
                                              fontSize: 9,
                                              fontWeight: pw.FontWeight.bold,
                                              color: _black,
                                            ),
                                          ),
                                        ),
                                      ],
                                      pw.SizedBox(height: 3),
                                      pw.Container(
                                        width: 170,
                                        height: 0.8,
                                        color: _black,
                                      ),
                                      pw.SizedBox(height: 3),
                                      pw.Text(
                                        'Foreman OS & Finish Good, Svp',
                                        style: pw.TextStyle(
                                          fontSize: 9,
                                          color: _black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return doc.save();
  }

  static pw.Widget _headerCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: pw.Center(
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: _black,
          ),
        ),
      ),
    );
  }

  static pw.Widget _infoLine(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 78,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: 9, color: _black),
            ),
          ),
          pw.Text(': ', style: pw.TextStyle(fontSize: 9, color: _black)),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: _black,
              ),
            ),
          ),
        ],
      ),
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
        subject: 'Daily Check List - $fileName',
      ),
    );
  }
}
