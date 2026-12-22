import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ReportFilterBar extends StatelessWidget {
  final List<String> availableJalurs;
  final String? selectedJalur;
  final String? selectedShift;
  final ValueChanged<String?> onJalurChanged;
  final ValueChanged<String?> onShiftChanged;

  const ReportFilterBar({
    super.key,
    required this.availableJalurs,
    required this.selectedJalur,
    required this.selectedShift,
    required this.onJalurChanged,
    required this.onShiftChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Shift Shortcuts
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              const Text(
                'Shift:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(width: 8),
              _ShortcutChip(
                label: 'Semua',
                selected: selectedShift == null,
                onTap: () => onShiftChanged(null),
              ),
              ...AppConstants.shifts.map(
                (shift) => Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: _ShortcutChip(
                    label: shift,
                    selected: selectedShift == shift,
                    onTap: () => onShiftChanged(
                      selectedShift == shift ? null : shift,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Jalur Shortcuts
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              const Text(
                'Jalur:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(width: 8),
              _ShortcutChip(
                label: 'Semua',
                selected: selectedJalur == null,
                onTap: () => onJalurChanged(null),
              ),
              ...availableJalurs.map(
                (jalur) => Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: _ShortcutChip(
                    label: jalur.toLowerCase().startsWith('jalur')
                        ? jalur
                        : 'Jalur $jalur',
                    selected: selectedJalur == jalur,
                    onTap: () => onJalurChanged(
                      selectedJalur == jalur ? null : jalur,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ShortcutChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ShortcutChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryBlue : AppColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.black : AppColors.borderGray,
            width: selected ? 1.4 : 1.1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.white : AppColors.black,
          ),
        ),
      ),
    );
  }
}
