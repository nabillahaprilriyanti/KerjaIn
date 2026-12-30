import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';

Future<DailyLog?> showApproveAndSignDialog({
  required BuildContext context,
  required DailyLog log,
  required LocalStorageService storageService,
}) {
  return showDialog<DailyLog>(
    context: context,
    builder: (_) => _ApproveDialog(log: log, storageService: storageService),
  );
}

class _ApproveDialog extends StatefulWidget {
  final DailyLog log;
  final LocalStorageService storageService;

  const _ApproveDialog({
    required this.log,
    required this.storageService,
  });

  @override
  State<_ApproveDialog> createState() => _ApproveDialogState();
}

class _ApproveDialogState extends State<_ApproveDialog> {
  final _pinController = TextEditingController();

  AdminProfile? _activeAdmin;
  String? _errorText;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadActiveAdmin();
  }

  Future<void> _loadActiveAdmin() async {
    final admin = await widget.storageService.getActiveAdmin();
    if (!mounted) return;
    setState(() {
      _activeAdmin = admin;
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _pinController.text.trim();

    if (pin.isEmpty) {
      setState(() {
        _errorText = 'Masukkan PIN Otorisasi.';
      });
      return;
    }

    setState(() {
      _errorText = null;
      _isSubmitting = true;
    });

    final admin = _activeAdmin ?? await widget.storageService.getActiveAdmin();
    final adminPin = admin?.approvalPin.trim() ?? '';
    final validPin = adminPin.isNotEmpty
        ? pin == adminPin
        : await widget.storageService.verifyApprovalPin(pin);

    if (!validPin) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorText = 'PIN Otorisasi salah.';
      });
      return;
    }

    final approvedLog = await widget.storageService.approveLog(
      log: widget.log,
      approverName: admin?.name ?? 'Admin',
      approverNip: admin?.employeeId ?? LocalStorageService.defaultAdminNip,
      approverRole: admin?.role ?? 'SPV',
    );

    if (!mounted) return;
    Navigator.of(context).pop(approvedLog);
  }

  @override
  Widget build(BuildContext context) {
    final admin = _activeAdmin;
    return AlertDialog(
      title: const Text('Approve & Sign'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (admin != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.softBlue,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderGray),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      admin.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${admin.role} • NIP: ${admin.employeeId}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.black,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            const Text(
              'PIN Otorisasi *',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _pinController,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                if (!_isSubmitting) _submit();
              },
              style: const TextStyle(color: AppColors.black, fontSize: 16),
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(
                  Icons.verified_user_outlined,
                  color: AppColors.black,
                ),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.softBlue,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.primaryBlue),
                ),
                child: Text(
                  _errorText!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(minimumSize: const Size(120, 44)),
          onPressed: _isSubmitting ? null : _submit,
          child: Text(_isSubmitting ? 'Menyimpan...' : 'Approve'),
        ),
      ],
    );
  }
}
