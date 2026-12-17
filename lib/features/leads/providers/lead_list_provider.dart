import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import '../data/lead_model.dart';
import '../data/lead_remote_api.dart';
import '../data/lead_repository.dart';

class LeadListProvider extends ChangeNotifier {
  final _repo = leadRepository;

  List<LeadModel> _leads = [];
  bool _isLoading = false;
  bool _hasMore = true;
  String? _error;
  bool _isOffline = false;
  int _pendingDrafts = 0;
  LeadFilters _filters = const LeadFilters();
  Timer? _searchDebounce;

  static const _pageSize = 30;

  List<LeadModel> get leads => _leads;
  bool get isLoading => _isLoading;
  bool get hasMore => _hasMore;
  String? get error => _error;
  bool get isOffline => _isOffline;
  int get pendingDrafts => _pendingDrafts;
  LeadFilters get filters => _filters;
  bool get hasActiveFilters => !_filters.isEmpty;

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

  Future<void> loadLeads({bool refresh = false}) async {
    if (_isLoading) return;
    if (!refresh && !_hasMore) return;

    if (refresh) {
      _leads = [];
      _hasMore = true;
      _error = null;
    }

    _isLoading = true;
    _emit();

    try {
      final result = await _repo.loadList(
        filters: _filters,
        skip: _leads.where((l) => !l.isDraft).length,
        limit: _pageSize,
      );
      final newLeads = result.leads;
      _isOffline = result.fromCache;

      if (refresh) {
        _leads = newLeads;
      } else {
        // Keep offline drafts pinned at top; append new remote leads after existing remote leads.
        final drafts = _leads.where((l) => l.isDraft).toList();
        final remote = _leads.where((l) => !l.isDraft).toList();
        final newRemote = newLeads.where((l) => !l.isDraft).toList();
        _leads = [...drafts, ...remote, ...newRemote];
      }

      _hasMore = newLeads.where((l) => !l.isDraft).length >= _pageSize;
      _pendingDrafts = await _repo.pendingDraftCount();
      _error = null;
    } catch (e) {
      _error = 'Failed to load leads.';
    } finally {
      _isLoading = false;
      _emit();
    }
  }

  void setSearch(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      _filters = _filters.copyWith(search: query);
      loadLeads(refresh: true);
    });
  }

  void applyFilters(LeadFilters filters) {
    _filters = filters;
    loadLeads(refresh: true);
  }

  void clearFilters() {
    _filters = const LeadFilters();
    loadLeads(refresh: true);
  }

  Future<void> syncDrafts() async {
    try {
      final count = await _repo.syncPending();
      if (count > 0) {
        await loadLeads(refresh: true);
      } else {
        _pendingDrafts = await _repo.pendingDraftCount();
        _emit();
      }
    } catch (_) {
      // Sync failed (offline or server error) — leave pending count as-is.
    }
  }

  void addLeadLocally(LeadModel lead) {
    _leads = [lead, ..._leads];
    if (lead.isDraft) _pendingDrafts++;
    _emit();
  }

  void replaceLeadLocally(LeadModel updated) {
    _leads = _leads.map((l) => l.id == updated.id ? updated : l).toList();
    _emit();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }
}
