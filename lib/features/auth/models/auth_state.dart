enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final String? employeeId;
  final String? tenantSlug;
  final String?   roleSlug;
  final String? name;
  final String? error;
  final bool isLoading;

  const AuthState({
    this.status = AuthStatus.unknown,
    this.employeeId,
    this.tenantSlug,
    this.roleSlug,
    this.name,
    this.error,
    this.isLoading = false,
  });

  bool get isFieldStaff => roleSlug == 'sales_executive' ;

  AuthState copyWith({
    AuthStatus? status,
    String? employeeId,
    String? tenantSlug,
    String? roleSlug,
    String? name,
    String? error,
    bool? isLoading,
  }) =>
      AuthState(
        status: status ?? this.status,
        employeeId: employeeId ?? this.employeeId,
        tenantSlug: tenantSlug ?? this.tenantSlug,
        roleSlug: roleSlug ?? this.roleSlug,
        name: name ?? this.name,
        error: error,
        isLoading: isLoading ?? this.isLoading,
      );
}
