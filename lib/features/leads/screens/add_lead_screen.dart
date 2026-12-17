import 'package:flutter/material.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../data/lead_model.dart';
import '../providers/lead_form_provider.dart';
import '../providers/lead_list_provider.dart';
import '../widgets/location_picker_button.dart';

class AddLeadScreen extends StatefulWidget {
  const AddLeadScreen({super.key, this.defaultBranchId});

  final int? defaultBranchId;

  @override
  State<AddLeadScreen> createState() => _AddLeadScreenState();
}

class _AddLeadScreenState extends State<AddLeadScreen> {
  final _formKey = GlobalKey<FormState>();

  String _phone = '';
  String _countryCode = '+91';
  String _firstName = '';
  String _lastName = '';
  int? _sourceId;
  int? _branchId;
  String? _address;
  String? _notes;
  double? _lat;
  double? _lng;
  bool _addressResolved = false;
  late final TextEditingController _addressCtrl;

  @override
  void initState() {
    super.initState();
    _branchId = widget.defaultBranchId;
    _addressCtrl = TextEditingController(text: _address);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LeadFormProvider>().loadLookups();
    });
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    final formProvider = context.read<LeadFormProvider>();
    final listProvider = context.read<LeadListProvider>();

    final draft = LeadDraft(
      phone: '$_countryCode$_phone',
      firstName: _firstName,
      lastName: _lastName,
      sourceId: _sourceId,
      branchId: _branchId,
      address: _address,
      notes: _notes?.isEmpty == true ? null : _notes,
      latitude: _lat,
      longitude: _lng,
      addressResolved: _addressResolved,
    );

    final result = await formProvider.submit(draft);

    if (!mounted) return;

    switch (result) {
      case LeadFormResult.saved:
        listProvider.addLeadLocally(draft.toLeadModel());
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lead saved')),
        );
      case LeadFormResult.queued:
        listProvider.addLeadLocally(draft.toLeadModel());
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Saved offline — will sync when connected')),
        );
      case LeadFormResult.failed:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  formProvider.error ?? 'Failed to save. Please try again.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bodyBg,
      appBar: AppBar(
        title: const Text('Add Lead'),
        leading: const BackButton(),
      ),
      // Form is always visible immediately — no full-screen spinner.
      // Dropdowns are disabled while lookups are loading so the user
      // can fill in the text fields (phone, name) right away.
      body: Consumer<LeadFormProvider>(
        builder: (context, form, _) {
          final loading = form.lookupsLoading;
          final noCacheYet = !loading &&
              form.sources.isEmpty &&
              form.statuses.isEmpty &&
              form.branches.isEmpty;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Offline warning (only after loading finishes) ──────────
                  if (noCacheYet)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8E1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: const Color(0xFFD97706).withAlpha(60)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.wifi_off_rounded,
                              size: 18, color: Color(0xFFD97706)),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Open the app online once to load dropdown options.',
                              style: TextStyle(
                                  fontSize: 13, color: Color(0xFF92400E)),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // ── Phone ──────────────────────────────────────────────────
                  _SectionLabel('Phone *'),
                  const SizedBox(height: 6),
                  IntlPhoneField(
                    decoration: const InputDecoration(
                      hintText: 'Phone number',
                      counterText: '',
                    ),
                    initialCountryCode: 'IN',
                    disableLengthCheck: true,
                    onChanged: (phone) {
                      _countryCode = phone.countryCode;
                      _phone = phone.number;
                    },
                    validator: (phone) {
                      if (phone == null || phone.number.trim().isEmpty) {
                        return 'Phone is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // ── First name ────────────────────────────────────────────
                  _SectionLabel('First name *'),
                  const SizedBox(height: 6),
                  TextFormField(
                    decoration:
                        const InputDecoration(hintText: 'First name'),
                    textCapitalization: TextCapitalization.words,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                    onSaved: (v) => _firstName = v?.trim() ?? '',
                  ),
                  const SizedBox(height: 14),

                  // ── Last name ─────────────────────────────────────────────
                  _SectionLabel('Last name'),
                  const SizedBox(height: 6),
                  TextFormField(
                    decoration: const InputDecoration(
                        hintText: 'Last name (optional)'),
                    textCapitalization: TextCapitalization.words,
                    onSaved: (v) => _lastName = v?.trim() ?? '',
                  ),
                  const SizedBox(height: 14),

                  // ── Lead source ───────────────────────────────────────────
                  _SectionLabel('Lead source'),
                  const SizedBox(height: 6),
                  if (loading)
                    _LoadingDropdown(hint: 'Loading sources…')
                  else
                    DropdownButtonFormField<int>(
                      value: _sourceId,
                      decoration:
                          const InputDecoration(hintText: 'Select source'),
                      items: form.sources
                          .map((s) => DropdownMenuItem(
                                value: s.id,
                                child: Text(s.name),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _sourceId = v),
                    ),
                  const SizedBox(height: 14),

                  // ── Branch ────────────────────────────────────────────────
                  _SectionLabel('Branch *'),
                  const SizedBox(height: 6),
                  if (loading)
                    _LoadingDropdown(hint: 'Loading branches…')
                  else
                    DropdownButtonFormField<int>(
                      value: _branchId,
                      decoration:
                          const InputDecoration(hintText: 'Select branch'),
                      items: form.branches
                          .map((b) => DropdownMenuItem(
                                value: b.id,
                                child: Text(b.name),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _branchId = v),
                      validator: (v) =>
                          v == null ? 'Branch is required' : null,
                    ),
                  const SizedBox(height: 14),

                  // ── Address ───────────────────────────────────────────────
                  _SectionLabel('Address'),
                  const SizedBox(height: 6),
                  TextFormField(
                    decoration: InputDecoration(
                      hintText: 'Address (or use GPS below)',
                      suffixIcon: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: LocationPickerButton(
                          initialAddress: _address,
                          onAddressResolved: (addr) {
                            setState(() {
                              _address = addr;
                              _addressResolved = true;
                              _addressCtrl.text = addr;
                            });
                          },
                          onCoordsStored: (lat, lng) {
                            setState(() {
                              _lat = lat;
                              _lng = lng;
                              if (_address == null ||
                                  _address!.startsWith('GPS:')) {
                                final gps =
                                    'GPS: ${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
                                _address = gps;
                                _addressCtrl.text = gps;
                              }
                            });
                          },
                        ),
                      ),
                      suffixIconConstraints: const BoxConstraints(),
                    ),
                    controller: _addressCtrl,
                    onChanged: (v) {
                      _address = v.trim().isEmpty ? null : v.trim();
                    },
                    onSaved: (v) => _address =
                        v?.trim().isEmpty == true ? null : v?.trim(),
                  ),
                  const SizedBox(height: 14),

                  // ── Notes ─────────────────────────────────────────────────
                  _SectionLabel('Notes'),
                  const SizedBox(height: 6),
                  TextFormField(
                    decoration:
                        const InputDecoration(hintText: 'Optional notes…'),
                    maxLines: 3,
                    onSaved: (v) => _notes = v,
                  ),
                  const SizedBox(height: 28),

                  // ── Submit ────────────────────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: form.isSubmitting ? null : _submit,
                      child: form.isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation(Colors.white),
                              ),
                            )
                          : const Text('Save lead'),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Small loading placeholder for dropdowns ────────────────────────────────

class _LoadingDropdown extends StatelessWidget {
  const _LoadingDropdown({required this.hint});

  final String hint;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation(AppColors.accentGreen),
            ),
          ),
          const SizedBox(width: 10),
          Text(hint,
              style: const TextStyle(
                  fontSize: 15, color: AppColors.textMuted)),
        ],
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
      ),
    );
  }
}
