import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';

class RegisterScreen extends StatefulWidget {
  final LocalStorageService storageService;

  const RegisterScreen({
    super.key,
    required this.storageService,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();

  String _selectedJalur = AppConstants.jalurs.first;
  String _selectedShift = AppConstants.shifts.first;
  String? _nameError;
  bool _obscurePassword = true;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final name = _nameController.text.trim();
    final nip = _idController.text.trim();
    final password = _passwordController.text.trim();

    if (name.isEmpty) {
      setState(() {
        _nameError = 'Nama Operator wajib diisi';
      });
      return;
    }

    if (nip.isEmpty || password.isEmpty) {
      return;
    }

    setState(() {
      _nameError = null;
      _isSaving = true;
    });

    final profile = OperatorProfile(
      name: name,
      employeeId: nip,
      password: password,
      jalur: _selectedJalur,
      defaultShift: _selectedShift,
    );

    await widget.storageService.saveProfile(profile);

    final defaultTime = AppConstants.defaultReminderTimeForShift(_selectedShift);
    await widget.storageService.saveReminderSettings(
      ReminderSettings(
        enabled: true,
        hour: defaultTime.hour,
        minute: defaultTime.minute,
      ),
    );

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          profile: profile,
          storageService: widget.storageService,
        ),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        title: const Text('Daftar Akun'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Nama Operator *',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                style: const TextStyle(color: AppColors.black, fontSize: 16),
                onChanged: (_) {
                  if (_nameError != null) {
                    setState(() => _nameError = null);
                  }
                },
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.person_outline, color: AppColors.black),
                ),
              ),
              if (_nameError != null) ...[
                const SizedBox(height: 6),
                _RegisterErrorBox(message: _nameError!),
              ],
              const SizedBox(height: 18),
              const Text(
                'ID Karyawan / NIP *',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _idController,
                textInputAction: TextInputAction.next,
                style: const TextStyle(color: AppColors.black, fontSize: 16),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.badge_outlined, color: AppColors.black),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Password *',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                style: const TextStyle(color: AppColors.black, fontSize: 16),
                decoration: InputDecoration(
                  prefixIcon:
                      const Icon(Icons.lock_outline, color: AppColors.black),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppColors.black,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Jalur',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AppConstants.jalurs.map((jalur) {
                  final isSelected = _selectedJalur == jalur;
                  return InkWell(
                    onTap: () => setState(() => _selectedJalur = jalur),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      constraints:
                          const BoxConstraints(minWidth: 84, minHeight: 46),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isSelected ? AppColors.primaryBlue : AppColors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.black
                              : AppColors.borderGray,
                          width: isSelected ? 1.6 : 1.2,
                        ),
                      ),
                      child: Text(
                        'Jalur $jalur',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color:
                              isSelected ? AppColors.white : AppColors.black,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              const Text(
                'Shift Default',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: 8),
              ...AppConstants.shifts.map((shift) {
                final isSelected = _selectedShift == shift;
                final defaultTime =
                    AppConstants.defaultReminderTimeForShift(shift);
                final timeLabel =
                    '${defaultTime.hour.toString().padLeft(2, '0')}:${defaultTime.minute.toString().padLeft(2, '0')}';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () => setState(() => _selectedShift = shift),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 54),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isSelected ? AppColors.softBlue : AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primaryBlue
                              : AppColors.borderGray,
                          width: isSelected ? 1.8 : 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: isSelected
                                ? AppColors.primaryBlue
                                : AppColors.black,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              shift,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.black,
                              ),
                            ),
                          ),
                          Text(
                            timeLabel,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _isSaving ? null : _handleRegister,
                child: Text(_isSaving ? 'Menyimpan...' : 'Daftar & Masuk'),
              ),
              const SizedBox(height: 16),
              Center(
                child: InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text(
                      'Sudah punya akun? Masuk',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RegisterErrorBox extends StatelessWidget {
  final String message;

  const _RegisterErrorBox({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.softBlue,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.primaryBlue),
      ),
      child: Text(
        message,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.black,
        ),
      ),
    );
  }
}
