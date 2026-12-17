import 'package:dio/dio.dart';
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

  // Extract the human-readable error from a backend DioException.
  // Backend format: {"detail": "<one plain sentence>"} on 422/400/409.
  static String _extractDioError(DioException e) {
    final data = e.response?.data;
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      // Pydantic returns a list of errors on 422 in some cases
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map) {
          final msg = first['msg'] ?? first['message'];
          if (msg is String) return msg;
        }
      }
    }
    final status = e.response?.statusCode;
    if (status == 409) return 'A lead with this phone number already exists.';
    if (status == 422) return 'Invalid input. Please check the form.';
    if (status == 403) return 'You do not have permission to create leads.';
    return 'Failed to save lead. Please try again.';
  }

  Future<void> loadLookups({bool forceRefresh = false}) async {
    // Load cache immediately — no spinner if data already exists.
    _sources = await _repo.getSources();
    _statuses = await _repo.getStatuses();
    _branches = await _repo.getBranches();

    final cacheEmpty =
        _sources.isEmpty || _statuses.isEmpty || _branches.isEmpty;

    if (cacheEmpty) {
      // First run: nothing to show yet, show loading state.
      _lookupsLoading = true;
      _emit();
    }
    // If cache has data we already emitted implicitly; refresh silently in
    // background and re-emit when done (dropdowns swap without a spinner).

    try {
      await _repo.refreshLookupsIfStale(force: forceRefresh || cacheEmpty);
      _sources = await _repo.getSources();
      _statuses = await _repo.getStatuses();
      _branches = await _repo.getBranches();
      _error = null;
    } catch (_) {
      // Offline and cache is empty — nothing more we can do.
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
    } on DioException catch (e) {
      // Surface the actual backend message (validation error, duplicate, etc.)
      _error = _extractDioError(e);
      return LeadFormResult.failed;
    } catch (_) {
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
    } on DioException catch (e) {
      _error = _extractDioError(e);
      return null;
    } catch (_) {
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
