import 'package:dio/dio.dart';
import '../../../features/attendance/services/address_service.dart';
import 'lead_local_db.dart';
import 'lead_lookup_cache.dart';
import 'lead_model.dart';
import 'lead_remote_api.dart';

class LeadRepository {
  final _api = leadRemoteApi;
  final _db = leadLocalDb;
  final _cache = leadLookupCache;
  final _address = AddressService();

  // Returns true only for genuine network failures (no connectivity / DNS).
  // Server errors (4xx/5xx) have a response body, so they return false and
  // must be rethrown so the caller surfaces the real backend message.
  static bool _isNetworkFailure(DioException e) {
    if (e.response != null) return false;
    return e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout;
  }

  // List

  Future<({List<LeadModel> leads, bool fromCache})> loadList(
      {LeadFilters? filters, int skip = 0, int limit = 30}) async {
    try {
      final remote = await _api.fetchLeads(
          filters: filters, skip: skip, limit: limit);
      if (skip == 0) {
        final drafts = await _db.getPendingDrafts();
        final draftLeads = drafts.map((d) => d.toLeadModel()).toList();
        return (leads: [...draftLeads, ...remote], fromCache: false);
      }
      return (leads: remote, fromCache: false);
    } on DioException {
      if (skip > 0) return (leads: <LeadModel>[], fromCache: true);
      final drafts = await _db.getPendingDrafts();
      return (
        leads: drafts.map((d) => d.toLeadModel()).toList(),
        fromCache: true
      );
    }
  }

  // Create / queue

  Future<({bool saved, bool queued})> createOrQueue(LeadDraft draft) async {
    try {
      if (draft.latitude != null &&
          draft.longitude != null &&
          (draft.address == null || draft.address!.startsWith('GPS:'))) {
        final resolved =
            await _address.reverseGeocode(draft.latitude!, draft.longitude!);
        if (resolved != null) {
          draft.address = resolved;
          draft.addressResolved = true;
        }
      }
      await _api.createLead(draft);
      return (saved: true, queued: false);
    } on DioException catch (e) {
      // Queue offline only for genuine network failures (no response).
      // Server-side errors (4xx/5xx) have a response; rethrow them so the
      // caller can display the backend validation message to the user.
      if (_isNetworkFailure(e)) {
        await _db.insertDraft(draft);
        return (saved: false, queued: true);
      }
      rethrow;
    }
  }

  // Update

  Future<LeadModel> updateLead(int id, Map<String, dynamic> fields) =>
      _api.updateLead(id, fields);

  // Sync pending drafts

  Future<int> syncPending() async {
    final pending = await _db.getPendingDrafts();
    int synced = 0;
    for (final draft in pending) {
      if (!draft.addressResolved &&
          draft.latitude != null &&
          draft.longitude != null) {
        final resolved =
            await _address.reverseGeocode(draft.latitude!, draft.longitude!);
        if (resolved != null) {
          await _db.updateDraftAddress(draft.localId!, resolved);
          draft.address = resolved;
          draft.addressResolved = true;
        }
      }

      try {
        await _api.createLead(draft);
        await _db.markSynced(draft.localId!);
        synced++;
      } on DioException catch (e) {
        if (e.response?.statusCode == 409) {
          // Already exists on server; mark synced anyway
          await _db.markSynced(draft.localId!);
          synced++;
        }
        // Still offline or server error: leave draft for next attempt
      }
    }
    return synced;
  }

  // Lookup lists

  Future<void> refreshLookupsIfStale({bool force = false}) async {
    final tasks = <Future>[];
    if (force || await _cache.sourcesStale()) {
      tasks.add(_api.fetchSources().then(_cache.saveSources));
    }
    if (force || await _cache.statusesStale()) {
      tasks.add(_api.fetchStatuses().then(_cache.saveStatuses));
    }
    if (force || await _cache.branchesStale()) {
      tasks.add(_api.fetchBranches().then(_cache.saveBranches));
    }
    await Future.wait(tasks);
  }

  Future<List<LeadSource>> getSources() => _cache.loadSources();
  Future<List<LeadStatus>> getStatuses() => _cache.loadStatuses();
  Future<List<LeadBranch>> getBranches() => _cache.loadBranches();
  Future<int> pendingDraftCount() => _db.pendingCount();
}

final leadRepository = LeadRepository();
