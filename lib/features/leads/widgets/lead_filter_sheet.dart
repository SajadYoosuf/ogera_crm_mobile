import 'package:flutter/material.dart';
import '../../../core/theme.dart';
import '../data/lead_model.dart';
import '../data/lead_remote_api.dart';

class LeadFilterSheet extends StatefulWidget {
  const LeadFilterSheet({
    super.key,
    required this.current,
    required this.sources,
    required this.statuses,
    required this.onApply,
  });

  final LeadFilters current;
  final List<LeadSource> sources;
  final List<LeadStatus> statuses;
  final void Function(LeadFilters) onApply;

  @override
  State<LeadFilterSheet> createState() => _LeadFilterSheetState();
}

class _LeadFilterSheetState extends State<LeadFilterSheet> {
  late List<String> _selectedStatuses;
  late List<int> _selectedSources;
  DateTime? _dateFrom;
  DateTime? _dateTo;

  @override
  void initState() {
    super.initState();
    _selectedStatuses = List.from(widget.current.statusSlugs);
    _selectedSources = List.from(widget.current.sourceIds);
    _dateFrom = widget.current.dateFrom;
    _dateTo = widget.current.dateTo;
  }

  void _apply() {
    widget.onApply(LeadFilters(
      statusSlugs: _selectedStatuses,
      sourceIds: _selectedSources,
      dateFrom: _dateFrom,
      dateTo: _dateTo,
      search: widget.current.search,
    ));
    Navigator.of(context).pop();
  }

  void _clear() {
    setState(() {
      _selectedStatuses = [];
      _selectedSources = [];
      _dateFrom = null;
      _dateTo = null;
    });
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _dateFrom : _dateTo) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx)
              .colorScheme
              .copyWith(primary: AppColors.accentGreen),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _dateFrom = picked;
      } else {
        _dateTo = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasFilters = _selectedStatuses.isNotEmpty ||
        _selectedSources.isNotEmpty ||
        _dateFrom != null ||
        _dateTo != null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('Filters',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading)),
                const Spacer(),
                if (hasFilters)
                  TextButton(
                    onPressed: _clear,
                    child: const Text('Clear all'),
                  ),
              ],
            ),
            if (widget.statuses.isNotEmpty) ...[
              const SizedBox(height: 14),
              const _SectionLabel('Status'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: widget.statuses.map((s) {
                  final selected = _selectedStatuses.contains(s.slug);
                  return FilterChip(
                    label: Text(s.name),
                    selected: selected,
                    onSelected: (v) => setState(() {
                      if (v) {
                        _selectedStatuses.add(s.slug);
                      } else {
                        _selectedStatuses.remove(s.slug);
                      }
                    }),
                    selectedColor: AppColors.accentGreenTint,
                    checkmarkColor: AppColors.accentGreen,
                    labelStyle: TextStyle(
                      color: selected
                          ? AppColors.accentGreen
                          : AppColors.textSecondary,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w400,
                      fontSize: 13,
                    ),
                    side: BorderSide(
                      color: selected
                          ? AppColors.accentGreen
                          : AppColors.borderStrong,
                    ),
                  );
                }).toList(),
              ),
            ],
            if (widget.sources.isNotEmpty) ...[
              const SizedBox(height: 14),
              const _SectionLabel('Source'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: widget.sources.map((s) {
                  final selected = _selectedSources.contains(s.id);
                  return FilterChip(
                    label: Text(s.name),
                    selected: selected,
                    onSelected: (v) => setState(() {
                      if (v) {
                        _selectedSources.add(s.id);
                      } else {
                        _selectedSources.remove(s.id);
                      }
                    }),
                    selectedColor: AppColors.accentGreenTint,
                    checkmarkColor: AppColors.accentGreen,
                    labelStyle: TextStyle(
                      color: selected
                          ? AppColors.accentGreen
                          : AppColors.textSecondary,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w400,
                      fontSize: 13,
                    ),
                    side: BorderSide(
                      color: selected
                          ? AppColors.accentGreen
                          : AppColors.borderStrong,
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 14),
            const _SectionLabel('Date range'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _DateButton(
                    label: _dateFrom == null
                        ? 'From'
                        : '${_dateFrom!.day}/${_dateFrom!.month}/${_dateFrom!.year}',
                    onTap: () => _pickDate(isFrom: true),
                    hasValue: _dateFrom != null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DateButton(
                    label: _dateTo == null
                        ? 'To'
                        : '${_dateTo!.day}/${_dateTo!.month}/${_dateTo!.year}',
                    onTap: () => _pickDate(isFrom: false),
                    hasValue: _dateTo != null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _apply,
                child: const Text('Apply filters'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
        letterSpacing: 0.3,
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.onTap,
    required this.hasValue,
  });

  final String label;
  final VoidCallback onTap;
  final bool hasValue;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: hasValue ? AppColors.accentGreen : AppColors.borderStrong,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today_rounded,
              size: 15,
              color: hasValue ? AppColors.accentGreen : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: hasValue ? AppColors.accentGreen : AppColors.textMuted,
                fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showLeadFilterSheet(
  BuildContext context, {
  required LeadFilters current,
  required List<LeadSource> sources,
  required List<LeadStatus> statuses,
  required void Function(LeadFilters) onApply,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => LeadFilterSheet(
      current: current,
      sources: sources,
      statuses: statuses,
      onApply: onApply,
    ),
  );
}
