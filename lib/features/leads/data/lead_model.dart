class LeadSource {
  final int id;
  final String name;

  const LeadSource({required this.id, required this.name});

  factory LeadSource.fromJson(Map<String, dynamic> j) =>
      LeadSource(id: j['id'] as int, name: j['name'] as String);
}

class LeadStatus {
  final int id;
  final String name;
  final String slug;

  const LeadStatus({required this.id, required this.name, required this.slug});

  factory LeadStatus.fromJson(Map<String, dynamic> j) => LeadStatus(
        id: j['id'] as int,
        name: j['name'] as String,
        slug: j['slug'] as String,
      );
}

class LeadBranch {
  final int id;
  final String name;

  const LeadBranch({required this.id, required this.name});

  factory LeadBranch.fromJson(Map<String, dynamic> j) =>
      LeadBranch(id: j['id'] as int, name: j['name'] as String);
}

class LeadModel {
  final int id;
  final String firstName;
  final String lastName;
  final String phone;
  final String statusSlug;
  final String statusName;
  final int? sourceId;
  final String? sourceName;
  final String? address;
  final String? notes;
  final int? branchId;
  final String? branchName;
  final String? assignedTo;
  final DateTime createdAt;
  final bool isDraft;

  const LeadModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.statusSlug,
    required this.statusName,
    this.sourceId,
    this.sourceName,
    this.address,
    this.notes,
    this.branchId,
    this.branchName,
    this.assignedTo,
    required this.createdAt,
    this.isDraft = false,
  });

  String get fullName => '$firstName $lastName'.trim();

  factory LeadModel.fromJson(Map<String, dynamic> j) => LeadModel(
        id: j['id'] as int,
        firstName: j['first_name'] as String? ?? '',
        lastName: j['last_name'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        statusSlug: j['status_slug'] as String? ?? j['status'] as String? ?? '',
        statusName: j['status_name'] as String? ?? j['status'] as String? ?? '',
        sourceId: j['source_id'] as int?,
        sourceName: j['source_name'] as String?,
        address: j['address'] as String?,
        notes: j['notes'] as String?,
        branchId: j['branch_id'] as int?,
        branchName: j['branch_name'] as String?,
        assignedTo: j['assigned_to_name'] as String?,
        createdAt: DateTime.tryParse(j['created_at'] as String? ?? '') ??
            DateTime.now(),
      );
}

class LeadDraft {
  final int? localId;
  final String phone;
  final String firstName;
  final String lastName;
  final int? sourceId;
  final int? branchId;
  String? address;
  final String? notes;
  final double? latitude;
  final double? longitude;
  bool addressResolved;
  bool pendingSync;
  final DateTime createdAt;

  LeadDraft({
    this.localId,
    required this.phone,
    required this.firstName,
    this.lastName = '',
    this.sourceId,
    this.branchId,
    this.address,
    this.notes,
    this.latitude,
    this.longitude,
    this.addressResolved = false,
    this.pendingSync = true,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toDbMap() => {
        'phone': phone,
        'first_name': firstName,
        'last_name': lastName,
        'source_id': sourceId,
        'branch_id': branchId,
        'address': address,
        'notes': notes,
        'latitude': latitude,
        'longitude': longitude,
        'address_resolved': addressResolved ? 1 : 0,
        'pending_sync': pendingSync ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
      };

  factory LeadDraft.fromDbMap(Map<String, dynamic> m) => LeadDraft(
        localId: m['local_id'] as int?,
        phone: m['phone'] as String,
        firstName: m['first_name'] as String,
        lastName: m['last_name'] as String? ?? '',
        sourceId: m['source_id'] as int?,
        branchId: m['branch_id'] as int?,
        address: m['address'] as String?,
        notes: m['notes'] as String?,
        latitude: m['latitude'] as double?,
        longitude: m['longitude'] as double?,
        addressResolved: (m['address_resolved'] as int? ?? 0) == 1,
        pendingSync: (m['pending_sync'] as int? ?? 1) == 1,
        createdAt:
            DateTime.tryParse(m['created_at'] as String? ?? '') ?? DateTime.now(),
      );

  LeadModel toLeadModel() => LeadModel(
        id: -(localId ?? 0),
        firstName: firstName,
        lastName: lastName,
        phone: phone,
        statusSlug: 'new',
        statusName: 'New',
        sourceId: sourceId,
        address: address,
        notes: notes,
        branchId: branchId,
        createdAt: createdAt,
        isDraft: true,
      );

  Map<String, dynamic> toApiMap() => {
        'phone': phone,
        'first_name': firstName,
        'last_name': lastName.isEmpty ? null : lastName,
        if (sourceId != null) 'source_id': sourceId,
        if (branchId != null) 'branch_id': branchId,
        if (address != null) 'address': address,
        if (notes != null) 'notes': notes,
      };
}
