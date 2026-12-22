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

  Future<void> _pickReminderTime() async {
    final initial = TimeOfDay(hour: _settings.hour, minute: _settings.minute);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'Pilih Waktu Pengingat',
      cancelText: 'Batal',
      confirmText: 'Simpan',
      builder: (context, child) {
        return Theme(
          data: buildAppTheme(),
          child: child!,
        );
      },
    );

    if (picked != null) {
      await _saveAndSyncSettings(
        _settings.copyWith(hour: picked.hour, minute: picked.minute),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pengingat diatur pukul ${_settings.formattedTime}',
          ),
        ),
      );
    }
  }

  Future<void> _sendTestNotification() async {
    await NotificationService.instance.requestPermissions();
    await NotificationService.instance.showTestNotification();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Notifikasi tes dikirim')),
    );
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
                  'Pengaturan Pengingat',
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
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderGray, width: 1.2),
                  ),
                  child: Column(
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
                        value: _settings.enabled,
                        activeColor: AppColors.black,
                        activeTrackColor: AppColors.primaryBlue,
                        inactiveThumbColor: AppColors.black,
                        inactiveTrackColor: AppColors.borderGray,
                        onChanged: (val) => _saveAndSyncSettings(
                          _settings.copyWith(enabled: val),
                        ),
                      ),
                      const Divider(color: AppColors.borderGray),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        enabled: _settings.enabled,
                        onTap: _settings.enabled ? _pickReminderTime : null,
                        title: const Text(
                          'Jam Pengingat',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.black,
                          ),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _settings.enabled
                                ? AppColors.softBlue
                                : AppColors.borderGray,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.primaryBlue,
                              width: 1.2,
                            ),
                          ),
                          child: Text(
                            _settings.formattedTime,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _sendTestNotification,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        icon: const Icon(
                          Icons.notifications_active_outlined,
                          color: AppColors.black,
                        ),
                        label: const Text('Tes Notifikasi'),
                      ),
                    ],
                  ),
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
