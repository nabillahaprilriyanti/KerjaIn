import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import 'admin_screen.dart';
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
  bool _isAdminRole = false;

  final _nameController = TextEditingController();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  final _adminPinController = TextEditingController();

  String _selectedAdminRole = 'Foreman';
  String? _nameError;
  String? _pinError;
  bool _obscurePassword = true;
  bool _isSaving = false;

  static const List<String> _adminRoles = [
    'Ass. Manager',
    'Foreman',
    'SPV',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _idController.dispose();
    _passwordController.dispose();
    _adminPinController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final name = _nameController.text.trim();
    final nip = _idController.text.trim();
    final password = _passwordController.text.trim();

    if (name.isEmpty) {
      setState(() {
        _nameError = _isAdminRole
            ? 'Nama wajib diisi'
            : 'Nama Operator wajib diisi';
      });
      return;
    }

    if (nip.isEmpty || password.isEmpty) {
      return;
    }

    if (_isAdminRole) {
      final pin = _adminPinController.text.trim();
      if (pin.length < 4) {
        setState(() {
          _pinError = 'PIN Otorisasi minimal 4 digit';
        });
        return;
      }

      setState(() {
        _nameError = null;
        _pinError = null;
        _isSaving = true;
      });

      final adminProfile = AdminProfile(
        name: name,
        employeeId: nip,
        password: password,
        role: _selectedAdminRole,
        approvalPin: pin,
      );
      await widget.storageService.saveAdminProfile(adminProfile);

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => AdminScreen(storageService: widget.storageService),
        ),
        (route) => false,
      );
      return;
    }

    setState(() {
      _nameError = null;
      _pinError = null;
      _isSaving = true;
    });

    final profile = OperatorProfile(
      name: name,
      employeeId: nip,
      password: password,
      jalur: '',
      defaultShift: AppConstants.shifts.first,
    );

    await widget.storageService.saveProfile(profile);

    final defaultTime =
        AppConstants.defaultReminderTimeForShift(AppConstants.shifts.first);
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
              // Role switcher: Operator | Admin
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderGray, width: 1),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _RegisterTypeButton(
                        label: 'Operator',
                        selected: !_isAdminRole,
                        onTap: () => setState(() {
                          _isAdminRole = false;
                          _nameError = null;
                          _pinError = null;
                        }),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _RegisterTypeButton(
                        label: 'Admin',
                        selected: _isAdminRole,
                        onTap: () => setState(() {
                          _isAdminRole = true;
                          _nameError = null;
                          _pinError = null;
                        }),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              Text(
                _isAdminRole ? 'Nama Lengkap *' : 'Nama Operator *',
                style: const TextStyle(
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
                textInputAction:
                    _isAdminRole ? TextInputAction.next : TextInputAction.done,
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
              if (_isAdminRole) ...[
                const SizedBox(height: 18),
                const Text(
                  'Jabatan *',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: _adminRoles.map((role) {
                    final selected = _selectedAdminRole == role;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: role == _adminRoles.last ? 0 : 6,
                        ),
                        child: InkWell(
                          onTap: () =>
                              setState(() => _selectedAdminRole = role),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            height: 40,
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
                              ),
                            ),
                            child: Text(
                              role,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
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
                const SizedBox(height: 18),
                const Text(
                  'Buat PIN Otorisasi (min. 4 digit) *',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _adminPinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: AppColors.black, fontSize: 16),
                  onChanged: (_) {
                    if (_pinError != null) {
                      setState(() => _pinError = null);
                    }
                  },
                  decoration: const InputDecoration(
                    prefixIcon:
                        Icon(Icons.verified_user_outlined, color: AppColors.black),
                  ),
                ),
                if (_pinError != null) ...[
                  const SizedBox(height: 6),
                  _RegisterErrorBox(message: _pinError!),
                ],
              ],
              const SizedBox(height: 24),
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

class _RegisterTypeButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RegisterTypeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryBlue : AppColors.white,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.white : AppColors.black,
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
