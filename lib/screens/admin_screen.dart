import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/csv_exporter.dart';
import '../utils/date_formatter.dart';
import '../widgets/report_filter_bar.dart';
import 'login_screen.dart';

class AdminScreen extends StatefulWidget {
  final LocalStorageService storageService;

  const AdminScreen({
    super.key,
    required this.storageService,
  });

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _currentTabIndex = 0;
  List<DailyLog> _logs = [];
  List<OperatorProfile> _operators = [];
  bool _isLoading = true;

  String _logSearchQuery = '';
  String _operatorSearchQuery = '';
  String? _selectedJalurFilter;
  String? _selectedShiftFilter;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final logs = await widget.storageService.getLogs();
    final operators = await widget.storageService.getRegisteredOperators();
    if (!mounted) return;
    setState(() {
      _logs = logs;
      _operators = operators;
      _isLoading = false;
    });
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar Panel Admin'),
        content: const Text('Apakah Anda yakin ingin keluar dari mode Admin?'),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.storageService.clearProfile();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => LoginScreen(storageService: widget.storageService),
        ),
        (route) => false,
      );
    }
  }

  Future<void> _confirmAndDeleteLog(DailyLog log) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Laporan'),
        content: Text(
          'Hapus laporan ${log.operatorName} tanggal ${IndonesianDateFormatter.formatFullDate(log.createdAt)}?',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.storageService.deleteLog(log.id);
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Laporan berhasil dihapus')),
      );
    }
  }

  Future<void> _confirmAndDeleteOperator(OperatorProfile op) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Profil Operator'),
        content: Text(
          'Hapus profil ${op.name} (Jalur ${op.jalur}) dari daftar?',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.storageService.deleteRegisteredOperator(op);
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil operator dihapus')),
      );
    }
  }

  Future<void> _exportCsv(
    List<DailyLog> sourceLogs, {
    bool currentMonthOnly = false,
  }) async {
    final now = DateTime.now();
    final target = currentMonthOnly
        ? sourceLogs
            .where(
              (l) => l.createdAt.year == now.year && l.createdAt.month == now.month,
            )
            .toList()
        : sourceLogs;

    if (target.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada data untuk diekspor')),
      );
      return;
    }

    try {
      await CsvExporter.exportAndShare(
        target,
        currentMonthOnly: currentMonthOnly,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mengekspor CSV')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Column(
        children: [
          // Sticky Light Blue Admin Header
          Container(
            width: double.infinity,
            color: AppColors.primaryBlue,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${AppConstants.appTitle} • Admin',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppColors.white,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Panel Admin',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _confirmLogout,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.softBlue,
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        side: const BorderSide(color: AppColors.black, width: 1),
                      ),
                      icon: const Icon(
                        Icons.logout,
                        size: 18,
                        color: AppColors.black,
                      ),
                      label: const Text(
                        'Keluar',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primaryBlue,
                    ),
                  )
                : _currentTabIndex == 0
                    ? _buildReportsTab()
                    : _buildOperatorsTab(),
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
              icon: _AdminNavIcon(
                icon: Icons.history,
                active: _currentTabIndex == 0,
              ),
              label: 'Riwayat Laporan',
            ),
            BottomNavigationBarItem(
              icon: _AdminNavIcon(
                icon: Icons.people_outline,
                active: _currentTabIndex == 1,
              ),
              label: 'Profil Operator',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportsTab() {
    final availableJalurs = <String>{
      ..._operators.map((o) => o.jalur).where((j) => j.isNotEmpty),
      ..._logs.map((l) => l.jalur).where((j) => j.isNotEmpty),
    }.toList();

    final query = _logSearchQuery.trim().toLowerCase();
    final filteredLogs = _logs.where((log) {
      final matchJalur =
          _selectedJalurFilter == null || log.jalur == _selectedJalurFilter;
      final matchShift =
          _selectedShiftFilter == null || log.shift == _selectedShiftFilter;
      final matchQuery = query.isEmpty ||
          log.operatorName.toLowerCase().contains(query) ||
          log.jalur.toLowerCase().contains(query) ||
          log.shift.toLowerCase().contains(query);
      return matchJalur && matchShift && matchQuery;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                onChanged: (v) => setState(() => _logSearchQuery = v),
                style: const TextStyle(color: AppColors.black, fontSize: 14),
                decoration: const InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(Icons.search, color: AppColors.black),
                ),
              ),
              const SizedBox(height: 10),
              ReportFilterBar(
                availableJalurs: availableJalurs,
                selectedJalur: _selectedJalurFilter,
                selectedShift: _selectedShiftFilter,
                onJalurChanged: (val) =>
                    setState(() => _selectedJalurFilter = val),
                onShiftChanged: (val) =>
                    setState(() => _selectedShiftFilter = val),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total: ${filteredLogs.length} laporan',
                      style: const TextStyle(
                        fontSize: 14,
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
                      minimumSize: const Size(0, 38),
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
                      minimumSize: const Size(0, 38),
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
                      'Belum ada laporan operator yang sesuai.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: AppColors.black),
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
                        .where((i) => i.status == CheckStatus.notOk)
                        .toList();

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
                              OutlinedButton.icon(
                                onPressed: () => _confirmAndDeleteLog(log),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 36),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                  color: AppColors.black,
                                ),
                                label: const Text('Hapus'),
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
                                  'Ringkasan: ${log.items.length} item (OK: ${log.okCount} • N-OK: ${log.notOkCount})',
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

  Widget _buildOperatorsTab() {
    final query = _operatorSearchQuery.trim().toLowerCase();
    final filteredOps = query.isEmpty
        ? _operators
        : _operators.where((op) {
            return op.name.toLowerCase().contains(query) ||
                op.jalur.toLowerCase().contains(query) ||
                op.employeeId.toLowerCase().contains(query);
          }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                onChanged: (v) => setState(() => _operatorSearchQuery = v),
                style: const TextStyle(color: AppColors.black, fontSize: 14),
                decoration: const InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(Icons.search, color: AppColors.black),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Total Operator Terdaftar: ${filteredOps.length}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredOps.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Belum ada profil operator.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: AppColors.black),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                  itemCount: filteredOps.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final op = filteredOps[index];
                    final reportCount = _logs
                        .where(
                          (l) =>
                              l.operatorName.toLowerCase() ==
                              op.name.toLowerCase(),
                        )
                        .length;

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.softBlue,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.primaryBlue,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.black,
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.person_outline,
                              color: AppColors.black,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  op.name,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.black,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'NIP: ${op.employeeId.isEmpty ? "-" : op.employeeId} • Jalur: ${op.jalur.isEmpty ? "-" : op.jalur}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.black,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${op.defaultShift} • $reportCount laporan tersimpan',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _confirmAndDeleteOperator(op),
                            tooltip: 'Hapus Profil',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.black,
                            ),
                          ),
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

class _AdminNavIcon extends StatelessWidget {
  final IconData icon;
  final bool active;

  const _AdminNavIcon({required this.icon, required this.active});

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
