enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final String? employeeId;
  final String? tenantSlug;
  final String? roleSlug;
  final String? name;
  final String? email;
  final String? companyName;
  final String? error;
  final bool isLoading;

  const AuthState({
    this.status = AuthStatus.unknown,
    this.employeeId,
    this.tenantSlug,
    this.roleSlug,
    this.name,
    this.email,
    this.companyName,
    this.error,
    this.isLoading = false,
  });

  // Roles that use the field map (GPS check-in, location tracking).
  bool get hasFieldMap =>
      roleSlug == 'sales_executive' || roleSlug == 'field_executive';

  // Legacy alias kept so existing callers don't break.
  bool get isFieldStaff => hasFieldMap;

  bool get isTeleCaller => roleSlug == 'tele_caller';

  AuthState copyWith({
    AuthStatus? status,
    String? employeeId,
    String? tenantSlug,
    String? roleSlug,
    String? name,
    String? email,
    String? companyName,
    String? error,
    bool? isLoading,
  }) =>
      AuthState(
        status: status ?? this.status,
        employeeId: employeeId ?? this.employeeId,
        tenantSlug: tenantSlug ?? this.tenantSlug,
        roleSlug: roleSlug ?? this.roleSlug,
        name: name ?? this.name,
        email: email ?? this.email,
        companyName: companyName ?? this.companyName,
        error: error,
        isLoading: isLoading ?? this.isLoading,
      );
}
