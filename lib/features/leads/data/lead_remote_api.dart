import '../../../core/api_client.dart';
import '../../../core/constants.dart';
import 'lead_model.dart';

class LeadFilters {
  final List<String> statusSlugs;
  final List<int> sourceIds;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final String search;

  const LeadFilters({
    this.statusSlugs = const [],
    this.sourceIds = const [],
    this.dateFrom,
    this.dateTo,
    this.search = '',
  });

  LeadFilters copyWith({
    List<String>? statusSlugs,
    List<int>? sourceIds,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? search,
  }) =>
      LeadFilters(
        statusSlugs: statusSlugs ?? this.statusSlugs,
        sourceIds: sourceIds ?? this.sourceIds,
        dateFrom: dateFrom ?? this.dateFrom,
        dateTo: dateTo ?? this.dateTo,
        search: search ?? this.search,
      );

  LeadFilters clearDates() => LeadFilters(
        statusSlugs: statusSlugs,
        sourceIds: sourceIds,
        search: search,
      );

  bool get isEmpty =>
      statusSlugs.isEmpty &&
      sourceIds.isEmpty &&
      dateFrom == null &&
      dateTo == null &&
      search.isEmpty;
}

class LeadRemoteApi {
  Future<List<LeadModel>> fetchLeads({
    LeadFilters? filters,
    int skip = 0,
    int limit = 30,
  }) async {
    final f = filters ?? const LeadFilters();
    final params = <String, dynamic>{
      'skip': skip,
      'limit': limit,
      if (f.search.isNotEmpty) 'search': f.search,
      if (f.statusSlugs.isNotEmpty) 'status': f.statusSlugs.join(','),
      if (f.sourceIds.isNotEmpty)
        'source_id': f.sourceIds.map((e) => e.toString()).join(','),
      if (f.dateFrom != null) 'date_from': f.dateFrom!.toIso8601String(),
      if (f.dateTo != null) 'date_to': f.dateTo!.toIso8601String(),
    };
    final res = await apiClient.get(AppConstants.leadsPath, params: params);
    final data = res.data;
    final items = data is List ? data : (data['items'] ?? data['leads'] ?? []);
    return (items as List)
        .map((e) => LeadModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<LeadModel> createLead(LeadDraft draft) async {
    final res = await apiClient.post(
      AppConstants.leadsPath,
      data: draft.toApiMap(),
    );
    return LeadModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<LeadModel> updateLead(int id, Map<String, dynamic> fields) async {
    final res = await apiClient.dio.put(
      '${AppConstants.leadsPath}/$id',
      data: fields,
    );
    return LeadModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<LeadSource>> fetchSources() async {
    final res = await apiClient.get(AppConstants.leadSourcesPath);
    final list = res.data is List ? res.data as List : (res.data['items'] as List? ?? []);
    return list
        .map((e) => LeadSource.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<LeadStatus>> fetchStatuses() async {
    final res = await apiClient.get(AppConstants.leadStatusesPath);
    final list = res.data is List ? res.data as List : (res.data['items'] as List? ?? []);
    return list
        .map((e) => LeadStatus.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<LeadBranch>> fetchBranches() async {
    final res = await apiClient.get(AppConstants.branchesPath);
    final list = res.data is List ? res.data as List : (res.data['items'] as List? ?? []);
    return list
        .map((e) => LeadBranch.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

final leadRemoteApi = LeadRemoteApi();
