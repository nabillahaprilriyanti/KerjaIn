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
  final _nameController = TextEditingController();
  final _nipController = TextEditingController();
  final _roleController = TextEditingController(text: 'Foreman');
  final _pinController = TextEditingController();

  String? _errorText;
  bool _isSubmitting = false;

  static const List<String> _quickRoles = [
    'Ass. Manager',
    'Foreman',
    'SPV',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _nipController.dispose();
    _roleController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final nip = _nipController.text.trim();
    final role = _roleController.text.trim();
    final pin = _pinController.text.trim();

    if (name.isEmpty || nip.isEmpty || role.isEmpty || pin.isEmpty) {
      setState(() {
        _errorText = 'Lengkapi Nama, NIP, Jabatan, dan PIN Otorisasi.';
      });
      return;
    }

    setState(() {
      _errorText = null;
      _isSubmitting = true;
    });

    final validPin = await widget.storageService.verifyApprovalPin(pin);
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
      approverName: name,
      approverNip: nip,
      approverRole: role,
    );

    if (!mounted) return;
    Navigator.of(context).pop(approvedLog);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Approve & Sign'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Nama Pemeriksa / Penanggung Jawab *',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              style: const TextStyle(color: AppColors.black, fontSize: 14),
              decoration: const InputDecoration(isDense: true),
            ),
            const SizedBox(height: 12),
            const Text(
              'NIP *',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nipController,
              style: const TextStyle(color: AppColors.black, fontSize: 14),
              decoration: const InputDecoration(isDense: true),
            ),
            const SizedBox(height: 12),
            const Text(
              'Jabatan *',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _quickRoles.map((role) {
                final selected = _roleController.text.trim() == role;
                return InkWell(
                  onTap: () => setState(() => _roleController.text = role),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color:
                          selected ? AppColors.primaryBlue : AppColors.white,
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
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected ? AppColors.white : AppColors.black,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _roleController,
              style: const TextStyle(color: AppColors.black, fontSize: 14),
              decoration: const InputDecoration(isDense: true),
            ),
            const SizedBox(height: 12),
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
              obscureText: true,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: AppColors.black, fontSize: 14),
              decoration: const InputDecoration(isDense: true),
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
