import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../data/lead_model.dart';
import '../providers/lead_form_provider.dart';
import '../providers/lead_list_provider.dart';
import '../widgets/lead_status_chip.dart';
import '../widgets/location_picker_button.dart';

class LeadDetailScreen extends StatefulWidget {
  const LeadDetailScreen({super.key, required this.lead});

  final LeadModel lead;

  @override
  State<LeadDetailScreen> createState() => _LeadDetailScreenState();
}

class _LeadDetailScreenState extends State<LeadDetailScreen> {
  bool _editing = false;
  late LeadModel _lead;

  // Edit state
  String? _editStatus;
  String? _editNotes;
  String? _editAddress;
  double? _editLat;
  double? _editLng;

  @override
  void initState() {
    super.initState();
    _lead = widget.lead;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LeadFormProvider>().loadLookups();
    });
  }

  void _startEdit() {
    setState(() {
      _editing = true;
      _editStatus = _lead.statusSlug;
      _editNotes = _lead.notes;
      _editAddress = _lead.address;
    });
  }

  Future<void> _saveEdit() async {
    final formProvider = context.read<LeadFormProvider>();
    final listProvider = context.read<LeadListProvider>();

    final fields = <String, dynamic>{
      if (_editStatus != null && _editStatus != _lead.statusSlug)
        'status': _editStatus,
      if (_editNotes != _lead.notes) 'notes': _editNotes,
      if (_editAddress != _lead.address) 'address': _editAddress,
      if (_editLat != null) 'latitude': _editLat,
      if (_editLng != null) 'longitude': _editLng,
    };

    if (fields.isEmpty) {
      setState(() => _editing = false);
      return;
    }

    final updated = await formProvider.updateLead(_lead.id, fields);

    if (!mounted) return;

    if (updated != null) {
      setState(() {
        _lead = updated;
        _editing = false;
      });
      listProvider.replaceLeadLocally(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lead updated')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(formProvider.error ?? 'Update failed.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bodyBg,
      appBar: AppBar(
        title: Text(_lead.fullName.isEmpty ? 'Lead' : _lead.fullName),
        actions: [
          if (_lead.isDraft)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: Text('Offline draft',
                    style: TextStyle(
                        color: Color(0xFFD97706),
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
              ),
            )
          else if (!_editing)
            TextButton(
              onPressed: _startEdit,
              child: const Text('Edit'),
            )
          else
            Consumer<LeadFormProvider>(
              builder: (_, form, _) => TextButton(
                onPressed: form.isSubmitting ? null : _saveEdit,
                child: form.isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save',
                        style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header card ────────────────────────────────────────────────
            _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _Avatar(name: _lead.fullName),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _lead.fullName.isEmpty ? '—' : _lead.fullName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textHeading,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _lead.phone,
                              style: const TextStyle(
                                  fontSize: 15,
                                  color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (!_editing)
                        LeadStatusChip(
                            slug: _lead.statusSlug, name: _lead.statusName)
                      else
                        _StatusDropdown(
                          current: _editStatus ?? _lead.statusSlug,
                          onChanged: (s) => setState(() => _editStatus = s),
                        ),
                      const SizedBox(width: 10),
                      if (_lead.sourceName != null)
                        _Tag(_lead.sourceName!),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // ── Details ────────────────────────────────────────────────────
            _Card(
              child: Column(
                children: [
                  _DetailRow(
                    icon: Icons.business_rounded,
                    label: 'Branch',
                    value: _lead.branchName ?? '—',
                  ),
                  const Divider(height: 20),
                  _DetailRow(
                    icon: Icons.person_rounded,
                    label: 'Assigned to',
                    value: _lead.assignedTo ?? '—',
                  ),
                  const Divider(height: 20),
                  _DetailRow(
                    icon: Icons.calendar_today_rounded,
                    label: 'Created',
                    value: _formatDate(_lead.createdAt),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // ── Address ────────────────────────────────────────────────────
            _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Label('Address'),
                  const SizedBox(height: 6),
                  if (!_editing)
                    Text(
                      _lead.address ?? '—',
                      style: const TextStyle(
                          fontSize: 14, color: AppColors.textBody),
                    )
                  else ...[
                    TextFormField(
                      initialValue: _editAddress,
                      decoration: const InputDecoration(
                          hintText: 'Address'),
                      onChanged: (v) => _editAddress = v.trim().isEmpty ? null : v.trim(),
                    ),
                    const SizedBox(height: 10),
                    LocationPickerButton(
                      initialAddress: _editAddress,
                      onAddressResolved: (addr) =>
                          setState(() => _editAddress = addr),
                      onCoordsStored: (lat, lng) {
                        _editLat = lat;
                        _editLng = lng;
                        if (_editAddress == null ||
                            _editAddress!.startsWith('GPS:')) {
                          setState(() => _editAddress =
                              'GPS: ${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}');
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),

            // ── Notes ──────────────────────────────────────────────────────
            _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Label('Notes'),
                  const SizedBox(height: 6),
                  if (!_editing)
                    Text(
                      _lead.notes?.isEmpty == true || _lead.notes == null
                          ? '—'
                          : _lead.notes!,
                      style: const TextStyle(
                          fontSize: 14, color: AppColors.textBody),
                    )
                  else
                    TextFormField(
                      initialValue: _editNotes,
                      maxLines: 4,
                      decoration: const InputDecoration(
                          hintText: 'Notes…'),
                      onChanged: (v) => _editNotes = v,
                    ),
                ],
              ),
            ),

            // ── Action buttons ─────────────────────────────────────────────
            if (!_lead.isDraft) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.phone_rounded, size: 18),
                      label: const Text('Call'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.chat_rounded,
                          size: 18, color: Color(0xFF25D366)),
                      label: const Text('WhatsApp'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF25D366),
                        side: const BorderSide(color: Color(0xFF25D366)),
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.day}/${local.month}/${local.year}';
  }
}

// ── Status dropdown (edit mode) ────────────────────────────────────────────

class _StatusDropdown extends StatelessWidget {
  const _StatusDropdown({required this.current, required this.onChanged});

  final String current;
  final void Function(String?) onChanged;

  static const _options = [
    ('new', 'New'),
    ('contacted', 'Contacted'),
    ('interested', 'Interested'),
    ('not_interested', 'Not interested'),
    ('follow_up', 'Follow up'),
    ('converted', 'Converted'),
  ];

  @override
  Widget build(BuildContext context) {
    // Use statuses from the form provider if available, else fall back to hardcoded
    return Consumer<LeadFormProvider>(
      builder: (_, form, _) {
        final items = form.statuses.isNotEmpty
            ? form.statuses
                .map((s) => DropdownMenuItem(value: s.slug, child: Text(s.name)))
                .toList()
            : _options
                .map((o) => DropdownMenuItem(value: o.$1, child: Text(o.$2)))
                .toList();

        return DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: current,
            items: items,
            onChanged: onChanged,
            style: const TextStyle(
                fontSize: 13,
                color: AppColors.textBody,
                fontWeight: FontWeight.w500),
          ),
        );
      },
    );
  }
}

// ── Small shared widgets ───────────────────────────────────────────────────

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: child,
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(
      {required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textMuted),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(
                fontSize: 13, color: AppColors.textSecondary)),
        const Spacer(),
        Text(value,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textBody)),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
          letterSpacing: 0.4),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text,
          style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500)),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty
        ? '?'
        : name.trim().split(' ').take(2).map((w) => w[0].toUpperCase()).join();
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.accentGreenTint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Text(
          initials,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.accentGreen,
          ),
        ),
      ),
    );
  }
}
