import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/local_storage_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/csv_exporter.dart';
import '../utils/date_formatter.dart';
import '../widgets/report_filter_bar.dart';
import 'edit_log_screen.dart';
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

  // Map from activity index (0..14) to OK / N-OK status
  final Map<int, CheckStatus> _itemStatuses = {};
  late final List<TextEditingController> _itemNoteControllers;
  final Set<int> _expandedNoteIndices = {};

  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _foremanController = TextEditingController();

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
    _foremanController.dispose();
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

  Future<void> _saveReport() async {
    if (_itemStatuses.isEmpty || _isSaving) return;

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
      jalur: widget.profile.jalur,
      shift: widget.profile.defaultShift,
      items: items,
      notes: _notesController.text.trim(),
      foremanName: _foremanController.text.trim(),
    );

    await widget.storageService.addLog(newLog);

    if (!mounted) return;
    setState(() {
      _itemStatuses.clear();
      _expandedNoteIndices.clear();
      for (final c in _itemNoteControllers) {
        c.clear();
      }
      _notesController.clear();
      _foremanController.clear();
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
                            widget.profile.jalur.isEmpty
                                ? '${widget.profile.name} • ${widget.profile.defaultShift}'
                                : '${widget.profile.name} • Jalur ${widget.profile.jalur} • ${widget.profile.defaultShift}',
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
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.softBlue,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.black, width: 1),
                        ),
                        child: const Icon(
                          Icons.settings_outlined,
                          color: AppColors.black,
                          size: 22,
                        ),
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
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            children: [
              // Progress & Quick Action Bar
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.softBlue,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primaryBlue, width: 1.2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$checkedCount dari $total item diperiksa',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.black,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'OK: $okCount  •  N-OK: $notOkCount',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.black,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: _markAllOk,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: AppColors.white,
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            side: const BorderSide(
                              color: AppColors.black,
                              width: 1,
                            ),
                          ),
                          child: const Text(
                            'Semua OK',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: AppColors.white,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Checklist Items (NO | LIST ITEM | OK | N-OK | KETERANGAN)
              ...List.generate(AppConstants.routineActivities.length, (index) {
                final activity = AppConstants.routineActivities[index];
                final status = _itemStatuses[index];
                final isOk = status == CheckStatus.ok;
                final isNotOk = status == CheckStatus.notOk;
                final showNote =
                    _expandedNoteIndices.contains(index) || isNotOk;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: status != null ? AppColors.softBlue : AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: status != null
                            ? AppColors.primaryBlue
                            : AppColors.borderGray,
                        width: status != null ? 1.6 : 1.2,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Number Badge
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: AppColors.borderGray,
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.black,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Item Name
                            Expanded(
                              child: Text(
                                activity,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.black,
                                ),
                              ),
                            ),
                            // Toggle keterangan button
                            InkWell(
                              onTap: () => _toggleNoteField(index),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: showNote
                                      ? AppColors.primaryBlue
                                      : AppColors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: showNote
                                        ? AppColors.black
                                        : AppColors.borderGray,
                                    width: 1.2,
                                  ),
                                ),
                                child: Text(
                                  'Ket',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: showNote
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: showNote
                                        ? AppColors.white
                                        : AppColors.black,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // OK / N-OK Buttons
                        Row(
                          children: [
                            Expanded(
                              child: _StatusButton(
                                label: 'OK',
                                icon: Icons.check,
                                selected: isOk,
                                filledBlue: true,
                                onTap: () => _setItemStatus(index, CheckStatus.ok),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _StatusButton(
                                label: 'N-OK',
                                icon: Icons.close,
                                selected: isNotOk,
                                filledBlue: false,
                                onTap: () =>
                                    _setItemStatus(index, CheckStatus.notOk),
                              ),
                            ),
                          ],
                        ),
                        if (showNote) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _itemNoteControllers[index],
                            style: const TextStyle(
                              color: AppColors.black,
                              fontSize: 14,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 8),
              const Text(
                'Catatan :',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notesController,
                maxLines: 3,
                style: const TextStyle(color: AppColors.black, fontSize: 15),
                decoration: const InputDecoration(),
              ),
              const SizedBox(height: 14),
              const Text(
                'Mengetahui (Foreman / Svp)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _foremanController,
                style: const TextStyle(color: AppColors.black, fontSize: 15),
                decoration: const InputDecoration(
                  prefixIcon: Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.black,
                  ),
                ),
              ),
            ],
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
            onPressed: _itemStatuses.isEmpty || _isSaving ? null : _saveReport,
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

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.borderGray,
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                    tooltip: canEdit ? 'Edit' : 'Terkunci (>1 jam)',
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
                                        borderRadius: BorderRadius.circular(10),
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
                              borderRadius: BorderRadius.circular(8),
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
                          if (log.foremanName.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Mengetahui: ${log.foremanName}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.black,
                              ),
                            ),
                          ],
                        ],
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
  final IconData icon;
  final bool selected;
  final bool filledBlue;
  final VoidCallback onTap;

  const _StatusButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.filledBlue,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = selected
        ? (filledBlue ? AppColors.primaryBlue : AppColors.white)
        : AppColors.white;
    final fgColor =
        (selected && filledBlue) ? AppColors.white : AppColors.black;
    final borderColor = selected ? AppColors.black : AppColors.borderGray;
    final borderWidth = selected ? 1.8 : 1.2;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor, width: borderWidth),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: fgColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: fgColor,
              ),
            ),
          ],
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
