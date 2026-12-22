import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import 'admin_screen.dart';
import 'home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final LocalStorageService storageService;

  const LoginScreen({
    super.key,
    required this.storageService,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();

  String? _loginError;
  bool _obscurePassword = true;
  bool _isSaving = false;

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final nip = _idController.text.trim();
    final password = _passwordController.text.trim();

    if (nip.isEmpty || password.isEmpty) {
      return;
    }

    setState(() {
      _loginError = null;
      _isSaving = true;
    });

    // Check Admin credentials first (NIP: admin, Password: 1234)
    if (widget.storageService.isAdminCredentials(nip, password)) {
      await widget.storageService.setSessionRole('admin');
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => AdminScreen(storageService: widget.storageService),
        ),
      );
      return;
    }

    // Check registered Operator credentials
    final matched =
        await widget.storageService.authenticateOperator(nip, password);
    if (matched == null) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _loginError = 'NIP atau Password salah / belum terdaftar.';
      });
      return;
    }

    await widget.storageService.saveProfile(matched);
    final defaultTime =
        AppConstants.defaultReminderTimeForShift(matched.defaultShift);
    await widget.storageService.saveReminderSettings(
      ReminderSettings(
        enabled: true,
        hour: defaultTime.hour,
        minute: defaultTime.minute,
      ),
    );

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          profile: matched,
          storageService: widget.storageService,
        ),
      ),
    );
  }

  void _openRegisterScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RegisterScreen(storageService: widget.storageService),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.black,
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.fact_check_outlined,
                        size: 28,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      AppConstants.appTitle,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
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
              if (_loginError != null) ...[
                const SizedBox(height: 12),
                _LoginErrorBox(message: _loginError!),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isSaving ? null : _handleLogin,
                child: Text(_isSaving ? 'Memeriksa...' : 'Masuk'),
              ),
              const SizedBox(height: 16),
              Center(
                child: InkWell(
                  onTap: _openRegisterScreen,
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text(
                      'Belum punya akun? Daftar',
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

class _LoginErrorBox extends StatelessWidget {
  final String message;

  const _LoginErrorBox({required this.message});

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
