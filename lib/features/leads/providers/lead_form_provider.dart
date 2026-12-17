import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import '../data/lead_model.dart';
import '../data/lead_repository.dart';

enum LeadFormResult { saved, queued, failed }

class LeadFormProvider extends ChangeNotifier {
  final _repo = leadRepository;

  List<LeadSource> _sources = [];
  List<LeadStatus> _statuses = [];
  List<LeadBranch> _branches = [];
  bool _lookupsLoading = false;
  bool _isSubmitting = false;
  String? _error;

  List<LeadSource> get sources => _sources;
  List<LeadStatus> get statuses => _statuses;
  List<LeadBranch> get branches => _branches;
  bool get lookupsLoading => _lookupsLoading;
  bool get isSubmitting => _isSubmitting;
  String? get error => _error;

  void _emit() {
    if (SchedulerBinding.instance.schedulerPhase != SchedulerPhase.idle &&
        SchedulerBinding.instance.schedulerPhase !=
            SchedulerPhase.postFrameCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (hasListeners) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  Future<void> loadLookups({bool forceRefresh = false}) async {
    _lookupsLoading = true;
    _emit();
    try {
      await _repo.refreshLookupsIfStale(force: forceRefresh);
      _sources = await _repo.getSources();
      _statuses = await _repo.getStatuses();
      _branches = await _repo.getBranches();
      _error = null;
    } catch (_) {
      // Load from cache even if refresh failed
      _sources = await _repo.getSources();
      _statuses = await _repo.getStatuses();
      _branches = await _repo.getBranches();
    } finally {
      _lookupsLoading = false;
      _emit();
    }
  }

  Future<LeadFormResult> submit(LeadDraft draft) async {
    _isSubmitting = true;
    _error = null;
    _emit();
    try {
      final result = await _repo.createOrQueue(draft);
      return result.queued ? LeadFormResult.queued : LeadFormResult.saved;
    } catch (e) {
      _error = 'Failed to save lead. Please try again.';
      return LeadFormResult.failed;
    } finally {
      _isSubmitting = false;
      _emit();
    }
  }

  Future<LeadModel?> updateLead(int id, Map<String, dynamic> fields) async {
    _isSubmitting = true;
    _error = null;
    _emit();
    try {
      final updated = await _repo.updateLead(id, fields);
      return updated;
    } catch (e) {
      _error = 'Failed to update lead.';
      return null;
    } finally {
      _isSubmitting = false;
      _emit();
    }
  }

  void clearError() {
    _error = null;
    _emit();
  }
}
