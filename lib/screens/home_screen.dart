import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/local_storage_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/csv_exporter.dart';
import '../utils/date_formatter.dart';
import '../widgets/report_filter_bar.dart';
import 'edit_log_screen.dart';
import 'report_detail_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final OperatorProfile profile;
  final LocalStorageService storageService;

  const HomeScreen({
    super.key,
    required this.profile,
    required this.storageService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentTabIndex = 0;

  // Must be selected fresh for each report so operator never forgets after moving
  String? _selectedJalur;
  String? _selectedShift;

  // Map from activity index (0..14) to OK / N-OK status
  final Map<int, CheckStatus> _itemStatuses = {};
  late final List<TextEditingController> _itemNoteControllers;
  final Set<int> _expandedNoteIndices = {};

  final TextEditingController _notesController = TextEditingController();

  List<DailyLog> _logs = [];
  bool _isLoadingLogs = true;
  bool _isSaving = false;
  String? _selectedJalurFilter;
  String? _selectedShiftFilter;

  @override
  void initState() {
    super.initState();
    _itemNoteControllers = List.generate(
      AppConstants.routineActivities.length,
      (_) => TextEditingController(),
    );
    _initScreen();
  }

  Future<void> _initScreen() async {
    await NotificationService.instance.requestPermissions();
    await _loadLogsAndSyncReminder();
  }

  Future<void> _loadLogsAndSyncReminder() async {
    final logs = await widget.storageService.getLogs();
    final settings = await widget.storageService.getReminderSettings(
      fallbackShift: widget.profile.defaultShift,
    );
    final todayKey = IndonesianDateFormatter.toDateKey(DateTime.now());
    final submittedToday = logs.any((log) => log.dateKey == todayKey);

    await NotificationService.instance.syncDailyReminder(
      settings: settings,
      submittedToday: submittedToday,
    );

    if (!mounted) return;
    setState(() {
      _logs = logs;
      _isLoadingLogs = false;
    });
  }

  @override
  void dispose() {
    for (final c in _itemNoteControllers) {
      c.dispose();
    }
    _notesController.dispose();
    super.dispose();
  }

  void _setItemStatus(int index, CheckStatus status) {
    setState(() {
      if (_itemStatuses[index] == status) {
        _itemStatuses.remove(index);
      } else {
        _itemStatuses[index] = status;
        if (status == CheckStatus.notOk) {
          _expandedNoteIndices.add(index);
        }
      }
    });
  }

  void _markAllOk() {
    setState(() {
      for (int i = 0; i < AppConstants.routineActivities.length; i++) {
        _itemStatuses[i] = CheckStatus.ok;
      }
    });
  }

  void _toggleNoteField(int index) {
    setState(() {
      if (_expandedNoteIndices.contains(index)) {
        _expandedNoteIndices.remove(index);
      } else {
        _expandedNoteIndices.add(index);
      }
    });
  }

  bool get _canSubmit =>
      _selectedJalur != null &&
      _selectedShift != null &&
      _itemStatuses.isNotEmpty &&
      !_isSaving;

  Future<void> _selectShift(String shift) async {
    setState(() => _selectedShift = shift);
    final currentSettings = await widget.storageService.getReminderSettings(
      fallbackShift: shift,
    );
    final defaultTime = AppConstants.defaultReminderTimeForShift(shift);
    final updatedSettings = currentSettings.copyWith(
      hour: defaultTime.hour,
      minute: defaultTime.minute,
    );
    await widget.storageService.saveReminderSettings(updatedSettings);
    final submittedToday = await widget.storageService.hasSubmittedToday();
    await NotificationService.instance.syncDailyReminder(
      settings: updatedSettings,
      submittedToday: submittedToday,
    );
  }

  Future<void> _saveReport() async {
    if (!_canSubmit) return;

    setState(() => _isSaving = true);

    final now = DateTime.now();
    final items = <ChecklistItemResult>[];
    for (int i = 0; i < AppConstants.routineActivities.length; i++) {
      final status = _itemStatuses[i];
      if (status != null) {
        items.add(
          ChecklistItemResult(
            number: i + 1,
            itemName: AppConstants.routineActivities[i],
            status: status,
            keterangan: _itemNoteControllers[i].text.trim(),
          ),
        );
      }
    }

    final newLog = DailyLog(
      id: now.microsecondsSinceEpoch.toString(),
      dateKey: IndonesianDateFormatter.toDateKey(now),
      createdAt: now,
      operatorName: widget.profile.name,
      employeeId: widget.profile.employeeId,
      jalur: _selectedJalur!,
      shift: _selectedShift!,
      items: items,
      notes: _notesController.text.trim(),
    );

    await widget.storageService.addLog(newLog);

    if (!mounted) return;
    setState(() {
      _selectedJalur = null;
      _selectedShift = null;
      _itemStatuses.clear();
      _expandedNoteIndices.clear();
      for (final c in _itemNoteControllers) {
        c.clear();
      }
      _notesController.clear();
      _isSaving = false;
    });

    await _loadLogsAndSyncReminder();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Laporan hari ini berhasil disimpan'),
        duration: Duration(seconds: 3),
      ),
    );
  }

  Future<void> _editLog(DailyLog log) async {
    if (!log.isEditable()) return;
    final updated = await Navigator.of(context).push<DailyLog>(
      MaterialPageRoute(
        builder: (_) => EditLogScreen(log: log),
      ),
    );

    if (updated != null) {
      await widget.storageService.updateLog(updated);
      await _loadLogsAndSyncReminder();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Laporan berhasil diperbarui')),
      );
    }
  }

  Future<void> _confirmAndDeleteLog(DailyLog log) async {
    if (!log.isEditable()) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Laporan'),
        content: Text(
          'Hapus laporan tanggal ${IndonesianDateFormatter.formatFullDate(log.createdAt)}?',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(96, 44),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.storageService.deleteLog(log.id);
      await _loadLogsAndSyncReminder();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Laporan berhasil dihapus')),
      );
    }
  }

  Future<void> _exportCsv(
    List<DailyLog> sourceLogs, {
    bool currentMonthOnly = false,
  }) async {
    final now = DateTime.now();
    final targetLogs = currentMonthOnly
        ? sourceLogs
            .where(
              (l) => l.createdAt.year == now.year && l.createdAt.month == now.month,
            )
            .toList()
        : sourceLogs;

    if (targetLogs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada data untuk diekspor')),
      );
      return;
    }
    try {
      await CsvExporter.exportAndShare(
        targetLogs,
        currentMonthOnly: currentMonthOnly,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mengekspor CSV')),
      );
    }
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          profile: widget.profile,
          storageService: widget.storageService,
        ),
      ),
    );
  }

  Future<void> _openReportDetail(DailyLog log) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReportDetailScreen(
          log: log,
          storageService: widget.storageService,
          canApprove: false,
        ),
      ),
    );
    await _loadLogsAndSyncReminder();
  }

  @override
  Widget build(BuildContext context) {
    final formattedDate = IndonesianDateFormatter.formatFullDate(DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.white,
      body: Column(
        children: [
          // Sticky Light Blue Header
          Container(
            width: double.infinity,
            color: AppColors.primaryBlue,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            AppConstants.appTitle,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppColors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.profile.employeeId.isEmpty
                                ? widget.profile.name
                                : '${widget.profile.name} • ${widget.profile.employeeId}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formattedDate,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _openSettings,
                      tooltip: 'Pengaturan & Profil',
                      icon: const Icon(
                        Icons.settings_outlined,
                        color: AppColors.white,
                        size: 24,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Main Content Area
          Expanded(
            child: _currentTabIndex == 0
                ? _buildChecklistTab()
                : _buildHistoryTab(),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.white,
          border: Border(
            top: BorderSide(color: AppColors.borderGray, width: 1),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentTabIndex,
          onTap: (index) => setState(() => _currentTabIndex = index),
          backgroundColor: AppColors.white,
          elevation: 0,
          selectedItemColor: AppColors.black,
          unselectedItemColor: AppColors.black,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: AppColors.black,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 13,
            color: AppColors.black,
          ),
          items: [
            BottomNavigationBarItem(
              icon: _NavIcon(
                icon: Icons.check_box_outlined,
                active: _currentTabIndex == 0,
              ),
              label: 'Input Hari Ini',
            ),
            BottomNavigationBarItem(
              icon: _NavIcon(
                icon: Icons.history,
                active: _currentTabIndex == 1,
              ),
              label: 'Riwayat',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChecklistTab() {
    final total = AppConstants.routineActivities.length;
    final checkedCount = _itemStatuses.length;
    final okCount =
        _itemStatuses.values.where((s) => s == CheckStatus.ok).length;
    final notOkCount =
        _itemStatuses.values.where((s) => s == CheckStatus.notOk).length;
    final progress = total == 0 ? 0.0 : checkedCount / total;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // Compact Flat Jalur & Shift Bar
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: const BoxDecoration(
                  color: AppColors.white,
                  border: Border(
                    bottom: BorderSide(color: AppColors.borderGray, width: 1),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jalur *',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (int i = 0; i < AppConstants.jalurs.length; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          Expanded(
                            child: InkWell(
                              onTap: () => setState(
                                () => _selectedJalur = AppConstants.jalurs[i],
                              ),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _selectedJalur == AppConstants.jalurs[i]
                                      ? AppColors.primaryBlue
                                      : AppColors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: _selectedJalur ==
                                            AppConstants.jalurs[i]
                                        ? AppColors.primaryBlue
                                        : AppColors.borderGray,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  AppConstants.jalurs[i],
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: _selectedJalur ==
                                            AppConstants.jalurs[i]
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: _selectedJalur ==
                                            AppConstants.jalurs[i]
                                        ? AppColors.white
                                        : AppColors.black,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Shift *',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: AppConstants.shifts.map((shift) {
                        final selected = _selectedShift == shift;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: shift == AppConstants.shifts.first ? 6 : 0,
                            ),
                            child: InkWell(
                              onTap: () => _selectShift(shift),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.primaryBlue
                                      : AppColors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.primaryBlue
                                        : AppColors.borderGray,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  shift,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: selected
                                        ? AppColors.white
                                        : AppColors.black,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

              // Table Summary & Quick Action Strip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: const BoxDecoration(
                  color: AppColors.softBlue,
                  border: Border(
                    bottom: BorderSide(color: AppColors.borderGray, width: 1),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$checkedCount dari $total item diperiksa  (OK: $okCount • N-OK: $notOkCount)',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: _markAllOk,
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: AppColors.borderGray,
                                width: 1,
                              ),
                            ),
                            child: const Text(
                              'Semua OK',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.black,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        backgroundColor: AppColors.white,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Flat Spreadsheet-style Checklist Rows
              ...List.generate(AppConstants.routineActivities.length, (index) {
                final activity = AppConstants.routineActivities[index];
                final status = _itemStatuses[index];
                final isOk = status == CheckStatus.ok;
                final isNotOk = status == CheckStatus.notOk;
                final showNote =
                    _expandedNoteIndices.contains(index) || isNotOk;

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: status != null
                        ? AppColors.softBlue.withValues(alpha: 0.45)
                        : AppColors.white,
                    border: const Border(
                      bottom: BorderSide(color: AppColors.borderGray, width: 1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 24,
                            child: Text(
                              '${index + 1}.',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.black,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              activity,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.black,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _StatusButton(
                            label: 'OK',
                            selected: isOk,
                            filledBlue: true,
                            onTap: () => _setItemStatus(index, CheckStatus.ok),
                          ),
                          const SizedBox(width: 4),
                          _StatusButton(
                            label: 'N-OK',
                            selected: isNotOk,
                            filledBlue: false,
                            onTap: () =>
                                _setItemStatus(index, CheckStatus.notOk),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () => _toggleNoteField(index),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              height: 32,
                              alignment: Alignment.center,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: showNote
                                    ? AppColors.primaryBlue
                                    : AppColors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: showNote
                                      ? AppColors.primaryBlue
                                      : AppColors.borderGray,
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                'Ket',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: showNote
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: showNote
                                      ? AppColors.white
                                      : AppColors.black,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (showNote) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: _itemNoteControllers[index],
                          style: const TextStyle(
                            color: AppColors.black,
                            fontSize: 14,
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),

              // Notes & Foreman Section
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Catatan :',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _notesController,
                      maxLines: 3,
                      style:
                          const TextStyle(color: AppColors.black, fontSize: 14),
                      decoration: const InputDecoration(),
                    ),
                  ],
                ),
              ),
            ],
            ),
          ),
        ),

        // Sticky Bottom Submit Bar
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: AppColors.white,
            border: Border(
              top: BorderSide(color: AppColors.borderGray, width: 1),
            ),
          ),
          child: ElevatedButton(
            onPressed: _canSubmit ? _saveReport : null,
            child: Text(_isSaving ? 'Menyimpan...' : 'Simpan Laporan'),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab() {
    if (_isLoadingLogs) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryBlue),
      );
    }

    final availableJalurs = <String>{
      if (widget.profile.jalur.isNotEmpty) widget.profile.jalur,
      ..._logs.map((l) => l.jalur).where((j) => j.isNotEmpty),
    }.toList();

    final filteredLogs = _logs.where((log) {
      final matchJalur =
          _selectedJalurFilter == null || log.jalur == _selectedJalurFilter;
      final matchShift =
          _selectedShiftFilter == null || log.shift == _selectedShiftFilter;
      return matchJalur && matchShift;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ReportFilterBar(
                availableJalurs: availableJalurs,
                selectedJalur: _selectedJalurFilter,
                selectedShift: _selectedShiftFilter,
                onJalurChanged: (val) =>
                    setState(() => _selectedJalurFilter = val),
                onShiftChanged: (val) =>
                    setState(() => _selectedShiftFilter = val),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total: ${filteredLogs.length} laporan',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: filteredLogs.isEmpty
                        ? null
                        : () => _exportCsv(filteredLogs, currentMonthOnly: true),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    icon: const Icon(
                      Icons.calendar_month,
                      size: 16,
                      color: AppColors.black,
                    ),
                    label: const Text('CSV 1 Bulan'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: filteredLogs.isEmpty
                        ? null
                        : () => _exportCsv(filteredLogs),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    icon: const Icon(
                      Icons.ios_share,
                      size: 16,
                      color: AppColors.black,
                    ),
                    label: const Text('Semua'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredLogs.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Belum ada laporan.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                  itemCount: filteredLogs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final log = filteredLogs[index];
                    final notOkItems = log.items
                        .where((item) => item.status == CheckStatus.notOk)
                        .toList();
                    final canEdit = log.isEditable();

                    return InkWell(
                      onTap: () => _openReportDetail(log),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.borderGray,
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: log.isApproved
                                        ? AppColors.primaryBlue
                                        : AppColors.softBlue,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    log.isApproved
                                        ? 'Approved • ${log.approval!.reportCode}'
                                        : 'Pending Approval',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: log.isApproved
                                          ? AppColors.white
                                          : AppColors.black,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                const Text(
                                  'Detail & PDF >',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.black,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        IndonesianDateFormatter.formatFullDate(
                                          log.createdAt,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.black,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        log.jalur.isEmpty
                                            ? '${log.operatorName} • ${log.shift} • Pukul ${IndonesianDateFormatter.formatTime(log.createdAt)}'
                                            : '${log.operatorName} • Jalur ${log.jalur} • ${log.shift} • Pukul ${IndonesianDateFormatter.formatTime(log.createdAt)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      onPressed:
                                          canEdit ? () => _editLog(log) : null,
                                      tooltip: canEdit
                                          ? 'Edit'
                                          : 'Terkunci (>1 jam)',
                                      style: IconButton.styleFrom(
                                        minimumSize: const Size(38, 38),
                                        padding: const EdgeInsets.all(6),
                                        side: BorderSide(
                                          color: canEdit
                                              ? AppColors.borderGray
                                              : AppColors.borderGray
                                                  .withValues(alpha: 0.5),
                                          width: 1.2,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: canEdit
                                            ? AppColors.black
                                            : AppColors.black
                                                .withValues(alpha: 0.35),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    OutlinedButton.icon(
                                      onPressed: canEdit
                                          ? () => _confirmAndDeleteLog(log)
                                          : null,
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 38),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                      ),
                                      icon: Icon(
                                        canEdit
                                            ? Icons.delete_outline
                                            : Icons.lock_outline,
                                        size: 18,
                                        color: canEdit
                                            ? AppColors.black
                                            : AppColors.black
                                                .withValues(alpha: 0.35),
                                      ),
                                      label: Text(
                                        'Hapus',
                                        style: TextStyle(
                                          color: canEdit
                                              ? AppColors.black
                                              : AppColors.black
                                                  .withValues(alpha: 0.35),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.softBlue,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Ringkasan: ${log.items.length} item diperiksa (OK: ${log.okCount} • N-OK: ${log.notOkCount})',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.black,
                                    ),
                                  ),
                                  if (notOkItems.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Temuan N-OK:',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.black,
                                      ),
                                    ),
                                    ...notOkItems.map(
                                      (item) => Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          item.keterangan.isEmpty
                                              ? '• ${item.number}. ${item.itemName} [N-OK]'
                                              : '• ${item.number}. ${item.itemName} [N-OK] — ${item.keterangan}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: AppColors.black,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (log.notes.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Catatan: ${log.notes}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.black,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _StatusButton extends StatelessWidget {
  final String label;
  final bool selected;
  final bool filledBlue;
  final VoidCallback onTap;

  const _StatusButton({
    required this.label,
    required this.selected,
    required this.filledBlue,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = selected
        ? (filledBlue ? AppColors.primaryBlue : AppColors.softBlue)
        : AppColors.white;
    final fgColor =
        (selected && filledBlue) ? AppColors.white : AppColors.black;
    final borderColor = selected
        ? (filledBlue ? AppColors.primaryBlue : AppColors.black)
        : AppColors.borderGray;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: fgColor,
          ),
        ),
      ),
    );
  }
}

class _NavIcon extends StatelessWidget {
  final IconData icon;
  final bool active;

  const _NavIcon({required this.icon, required this.active});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: active ? AppColors.softBlue : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(icon, color: AppColors.black),
    );
  }
}
