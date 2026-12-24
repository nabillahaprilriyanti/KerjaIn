import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/local_storage_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  final OperatorProfile profile;
  final LocalStorageService storageService;

  const SettingsScreen({
    super.key,
    required this.profile,
    required this.storageService,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late ReminderSettings _settings;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final loaded = await widget.storageService.getReminderSettings(
      fallbackShift: widget.profile.defaultShift,
    );
    if (!mounted) return;
    setState(() {
      _settings = loaded;
      _isLoading = false;
    });
  }

  Future<void> _saveAndSyncSettings(ReminderSettings updated) async {
    setState(() => _settings = updated);
    await widget.storageService.saveReminderSettings(updated);
    final submittedToday = await widget.storageService.hasSubmittedToday();
    await NotificationService.instance.syncDailyReminder(
      settings: updated,
      submittedToday: submittedToday,
    );
  }

  Future<void> _changeApprovalPin() async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    String? errorMsg;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Ubah PIN Otorisasi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'PIN Saat Ini (default: 1234)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: currentController,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(isDense: true),
              ),
              const SizedBox(height: 12),
              const Text(
                'PIN Baru (min. 4 digit)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: newController,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(isDense: true),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorMsg!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () async {
                final valid = await widget.storageService.verifyApprovalPin(
                  currentController.text,
                );
                if (!valid) {
                  setDialogState(() => errorMsg = 'PIN saat ini salah.');
                  return;
                }
                final nextPin = newController.text.trim();
                if (nextPin.length < 4) {
                  setDialogState(
                    () => errorMsg = 'PIN baru minimal 4 karakter.',
                  );
                  return;
                }
                await widget.storageService.setApprovalPin(nextPin);
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    currentController.dispose();
    newController.dispose();

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN Otorisasi berhasil diperbarui')),
      );
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ganti Akun / Keluar'),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari profil operator ini? Riwayat log yang tersimpan tetap aman di perangkat.',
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        title: const Text('Pengaturan & Profil'),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryBlue),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Operator Profile Card
                const Text(
                  'Profil Operator',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.softBlue,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primaryBlue, width: 1.2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ProfileRow(
                        label: 'Nama Operator',
                        value: widget.profile.name,
                      ),
                      const SizedBox(height: 8),
                      _ProfileRow(
                        label: 'ID Karyawan / NIP',
                        value: widget.profile.employeeId.isEmpty
                            ? '-'
                            : widget.profile.employeeId,
                      ),
                      const SizedBox(height: 8),
                      _ProfileRow(
                        label: 'Jalur',
                        value: widget.profile.jalur.isEmpty
                            ? '-'
                            : widget.profile.jalur,
                      ),
                      const SizedBox(height: 8),
                      _ProfileRow(
                        label: 'Shift Default',
                        value: widget.profile.defaultShift,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Reminder Settings Section
                const Text(
                  'Pengingat Otomatis',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderGray, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Pengingat Harian',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.black,
                          ),
                        ),
                        subtitle: const Text(
                          'Shift 1: 15:30 • Shift 2: 23:30',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.black,
                          ),
                        ),
                        value: _settings.enabled,
                        activeColor: AppColors.black,
                        activeTrackColor: AppColors.primaryBlue,
                        inactiveThumbColor: AppColors.black,
                        inactiveTrackColor: AppColors.borderGray,
                        onChanged: (val) => _saveAndSyncSettings(
                          _settings.copyWith(enabled: val),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _changeApprovalPin,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 46),
                  ),
                  icon: const Icon(Icons.pin_outlined, color: AppColors.black),
                  label: const Text('Ubah PIN Otorisasi Approval'),
                ),
                const SizedBox(height: 28),

                // On Android devices, operator logs in once for the lifetime of the installed APK.
                if (kIsWeb)
                  OutlinedButton.icon(
                    onPressed: _confirmLogout,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      side: const BorderSide(color: AppColors.black, width: 1.2),
                    ),
                    icon: const Icon(Icons.logout, color: AppColors.black),
                    label: const Text('Ganti Akun / Keluar'),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.softBlue,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.primaryBlue, width: 1.2),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.lock_outline, color: AppColors.black),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Akun tersimpan permanen di perangkat.',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.black,
                            ),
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

class _ProfileRow extends StatelessWidget {
  final String label;
  final String value;

  const _ProfileRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.black,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.black,
          ),
        ),
      ],
    );
  }
}
