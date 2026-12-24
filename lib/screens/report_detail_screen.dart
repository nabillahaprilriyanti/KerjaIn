import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/app_models.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';
import '../utils/pdf_exporter.dart';
import '../utils/qr_payload_builder.dart';
import '../widgets/approve_dialog.dart';

class ReportDetailScreen extends StatefulWidget {
  final DailyLog log;
  final LocalStorageService storageService;
  final bool canApprove;

  const ReportDetailScreen({
    super.key,
    required this.log,
    required this.storageService,
    this.canApprove = false,
  });

  @override
  State<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends State<ReportDetailScreen> {
  late DailyLog _log;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _log = widget.log;
  }

  Future<void> _handleApprove() async {
    final approved = await showApproveAndSignDialog(
      context: context,
      log: _log,
      storageService: widget.storageService,
    );
    if (approved != null && mounted) {
      setState(() => _log = approved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Laporan disetujui (${approved.approval?.reportCode ?? ''})',
          ),
        ),
      );
    }
  }

  Future<void> _handleExportPdf() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final path = await PdfReportExporter.exportPdf(_log);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            path != null
                ? 'PDF disimpan: $path'
                : 'PDF siap diunduh / dibagikan',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membuat PDF')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _handleSharePdf() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      await PdfReportExporter.sharePdf(_log);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membagikan PDF')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tanggal = IndonesianDateFormatter.formatFullDate(_log.createdAt);
    final jam = IndonesianDateFormatter.formatTime(_log.createdAt);
    final Map<int, ChecklistItemResult> byNumber = {
      for (final item in _log.items) item.number: item,
    };

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        title: const Text('Detail Laporan'),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Status & Metadata Box
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.softBlue,
                      borderRadius: BorderRadius.circular(8),
                      border:
                          Border.all(color: AppColors.borderGray, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _log.isApproved
                                    ? AppColors.primaryBlue
                                    : AppColors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: _log.isApproved
                                      ? AppColors.primaryBlue
                                      : AppColors.black,
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                _log.approvalStatusLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _log.isApproved
                                      ? AppColors.white
                                      : AppColors.black,
                                ),
                              ),
                            ),
                            if (_log.approval != null)
                              Text(
                                _log.approval!.reportCode,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.black,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Unit: ${QrPayloadBuilder.unitLabel(_log)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.black,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Operator: ${_log.operatorName} (${_log.shift})',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.black,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Disubmit: $tanggal, $jam',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // SOP Checklist Table
                  Container(
                    decoration: BoxDecoration(
                      border:
                          Border.all(color: AppColors.borderGray, width: 1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          color: AppColors.softBlue,
                          child: const Row(
                            children: [
                              SizedBox(
                                width: 26,
                                child: Text(
                                  'No',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.black,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  'Item Kegiatan',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.black,
                                  ),
                                ),
                              ),
                              Text(
                                'Status',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.black,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ...List.generate(AppConstants.routineActivities.length,
                            (i) {
                          final num = i + 1;
                          final item = byNumber[num];
                          final statusText = item == null
                              ? 'N/A'
                              : (item.status == CheckStatus.ok
                                  ? 'OK'
                                  : 'Not OK');
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: AppColors.borderGray,
                                  width: 1,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 26,
                                      child: Text(
                                        '$num.',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.black,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        AppConstants.routineActivities[i],
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.black,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      statusText,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.black,
                                      ),
                                    ),
                                  ],
                                ),
                                if (item != null &&
                                    item.keterangan.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 26),
                                    child: Text(
                                      'Ket: ${item.keterangan}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.black,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  if (_log.notes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        border:
                            Border.all(color: AppColors.borderGray, width: 1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Catatan: ${_log.notes}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.black,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // E-Sign QR Code Preview (if Approved) or Approve & Sign Button (if Pending)
                  if (_log.isApproved) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        border: Border.all(
                          color: AppColors.primaryBlue,
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'E-SIGN QR CODE (OFFLINE)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.black,
                            ),
                          ),
                          const SizedBox(height: 10),
                          QrImageView(
                            data: QrPayloadBuilder.buildQrText(_log),
                            version: QrVersions.auto,
                            size: 160,
                            backgroundColor: AppColors.white,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: AppColors.black,
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: AppColors.black,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Ditandatangani secara elektronik oleh:\n${_log.approval!.approverName} (${_log.approval!.approverRole}) | NIP: ${_log.approval!.approverNip}\n${QrPayloadBuilder.formatApproveTimestamp(_log.approval!.approvedAt)}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (widget.canApprove) ...[
                    ElevatedButton.icon(
                      onPressed: _handleApprove,
                      icon: const Icon(Icons.qr_code_2, color: AppColors.white),
                      label: const Text('Approve & Sign'),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Bottom Export PDF & Share PDF Actions
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: const BoxDecoration(
              color: AppColors.white,
              border: Border(
                top: BorderSide(color: AppColors.borderGray, width: 1),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isExporting ? null : _handleExportPdf,
                    icon: const Icon(
                      Icons.picture_as_pdf_outlined,
                      size: 18,
                      color: AppColors.black,
                    ),
                    label: const Text('Export PDF'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isExporting ? null : _handleSharePdf,
                    icon: const Icon(
                      Icons.share_outlined,
                      size: 18,
                      color: AppColors.white,
                    ),
                    label: const Text('Share PDF'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
