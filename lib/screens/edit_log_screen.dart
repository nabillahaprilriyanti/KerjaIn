import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';

class EditLogScreen extends StatefulWidget {
  final DailyLog log;

  const EditLogScreen({super.key, required this.log});

  @override
  State<EditLogScreen> createState() => _EditLogScreenState();
}

class _EditLogScreenState extends State<EditLogScreen> {
  final Map<int, CheckStatus> _itemStatuses = {};
  late final List<TextEditingController> _itemNoteControllers;
  final Set<int> _expandedNoteIndices = {};
  late final TextEditingController _notesController;
  late final TextEditingController _foremanController;

  @override
  void initState() {
    super.initState();
    _itemNoteControllers = List.generate(
      AppConstants.routineActivities.length,
      (_) => TextEditingController(),
    );

    for (final item in widget.log.items) {
      final idx = item.number - 1;
      if (idx >= 0 && idx < AppConstants.routineActivities.length) {
        _itemStatuses[idx] = item.status;
        _itemNoteControllers[idx].text = item.keterangan;
        if (item.keterangan.isNotEmpty || item.status == CheckStatus.notOk) {
          _expandedNoteIndices.add(idx);
        }
      }
    }

    _notesController = TextEditingController(text: widget.log.notes);
    _foremanController = TextEditingController(text: widget.log.foremanName);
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

  void _toggleNoteField(int index) {
    setState(() {
      if (_expandedNoteIndices.contains(index)) {
        _expandedNoteIndices.remove(index);
      } else {
        _expandedNoteIndices.add(index);
      }
    });
  }

  void _saveChanges() {
    if (_itemStatuses.isEmpty) return;

    final updatedItems = <ChecklistItemResult>[];
    for (int i = 0; i < AppConstants.routineActivities.length; i++) {
      final status = _itemStatuses[i];
      if (status != null) {
        updatedItems.add(
          ChecklistItemResult(
            number: i + 1,
            itemName: AppConstants.routineActivities[i],
            status: status,
            keterangan: _itemNoteControllers[i].text.trim(),
          ),
        );
      }
    }

    final updatedLog = DailyLog(
      id: widget.log.id,
      dateKey: widget.log.dateKey,
      createdAt: widget.log.createdAt,
      operatorName: widget.log.operatorName,
      employeeId: widget.log.employeeId,
      jalur: widget.log.jalur,
      shift: widget.log.shift,
      items: updatedItems,
      notes: _notesController.text.trim(),
      foremanName: _foremanController.text.trim(),
    );

    Navigator.of(context).pop(updatedLog);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        title: const Text('Edit Laporan'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppColors.softBlue,
            child: Text(
              '${IndonesianDateFormatter.formatFullDate(widget.log.createdAt)} • Pukul ${IndonesianDateFormatter.formatTime(widget.log.createdAt)}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              children: [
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
                        color:
                            status != null ? AppColors.softBlue : AppColors.white,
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
                            children: [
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
                          Row(
                            children: [
                              Expanded(
                                child: _EditStatusButton(
                                  label: 'OK',
                                  icon: Icons.check,
                                  selected: isOk,
                                  filledBlue: true,
                                  onTap: () =>
                                      _setItemStatus(index, CheckStatus.ok),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _EditStatusButton(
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
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: const BoxDecoration(
              color: AppColors.white,
              border: Border(
                top: BorderSide(color: AppColors.borderGray, width: 1),
              ),
            ),
            child: ElevatedButton(
              onPressed: _itemStatuses.isEmpty ? null : _saveChanges,
              child: const Text('Simpan Perubahan'),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditStatusButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool filledBlue;
  final VoidCallback onTap;

  const _EditStatusButton({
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
