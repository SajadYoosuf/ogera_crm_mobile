import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'lead_model.dart';

const _ttlHours = 1;

class LeadLookupCache {
  static const _sourcesKey = 'lead_sources';
  static const _sourcesFetchedKey = 'lead_sources_fetched';
  static const _statusesKey = 'lead_statuses';
  static const _statusesFetchedKey = 'lead_statuses_fetched';
  static const _branchesKey = 'lead_branches';
  static const _branchesFetchedKey = 'lead_branches_fetched';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  bool _isStale(String? fetchedIso) {
    if (fetchedIso == null) return true;
    final fetched = DateTime.tryParse(fetchedIso);
    if (fetched == null) return true;
    return DateTime.now().difference(fetched).inHours >= _ttlHours;
  }

  Future<bool> isStale(String key) async {
    final prefs = await _prefs;
    return _isStale(prefs.getString('${key}_fetched'));
  }

  // ── Sources ────────────────────────────────────────────────────────────────

  Future<void> saveSources(List<LeadSource> sources) async {
    final prefs = await _prefs;
    await prefs.setString(
        _sourcesKey, jsonEncode(sources.map((s) => {'id': s.id, 'name': s.name}).toList()));
    await prefs.setString(_sourcesFetchedKey, DateTime.now().toIso8601String());
  }

  Future<List<LeadSource>> loadSources() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_sourcesKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => LeadSource.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<bool> sourcesStale() async {
    final prefs = await _prefs;
    return _isStale(prefs.getString(_sourcesFetchedKey));
  }

  // ── Statuses ───────────────────────────────────────────────────────────────

  Future<void> saveStatuses(List<LeadStatus> statuses) async {
    final prefs = await _prefs;
    await prefs.setString(
        _statusesKey,
        jsonEncode(statuses
            .map((s) => {'id': s.id, 'name': s.name, 'slug': s.slug})
            .toList()));
    await prefs.setString(_statusesFetchedKey, DateTime.now().toIso8601String());
  }

  Future<List<LeadStatus>> loadStatuses() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_statusesKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => LeadStatus.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<bool> statusesStale() async {
    final prefs = await _prefs;
    return _isStale(prefs.getString(_statusesFetchedKey));
  }

  // ── Branches ───────────────────────────────────────────────────────────────

  Future<void> saveBranches(List<LeadBranch> branches) async {
    final prefs = await _prefs;
    await prefs.setString(
        _branchesKey,
        jsonEncode(branches.map((b) => {'id': b.id, 'name': b.name}).toList()));
    await prefs.setString(_branchesFetchedKey, DateTime.now().toIso8601String());
  }

  Future<List<LeadBranch>> loadBranches() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_branchesKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => LeadBranch.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<bool> branchesStale() async {
    final prefs = await _prefs;
    return _isStale(prefs.getString(_branchesFetchedKey));
  }

  Future<bool> anyEmpty() async {
    final prefs = await _prefs;
    return prefs.getString(_sourcesKey) == null ||
        prefs.getString(_statusesKey) == null ||
        prefs.getString(_branchesKey) == null;
  }
}

final leadLookupCache = LeadLookupCache();
