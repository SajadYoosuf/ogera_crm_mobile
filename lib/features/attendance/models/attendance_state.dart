enum SessionStatus { unknown, noSession, active }
enum MovementState { moving, idle, connectionLost }
enum NetworkState { online, offline }

class AttendanceState {
  final SessionStatus sessionStatus;
  final DateTime? checkedInAt;
  final String? currentAddress;
  final MovementState movementState;
  final NetworkState networkState;
  final DateTime? lastPingSentAt;
  final bool isThrottled;
  final bool isLoading;
  final String? error;

  const AttendanceState({
    this.sessionStatus = SessionStatus.unknown,
    this.checkedInAt,
    this.currentAddress,
    this.movementState = MovementState.idle,
    this.networkState = NetworkState.online,
    this.lastPingSentAt,
    this.isThrottled = false,
    this.isLoading = false,
    this.error,
  });

  AttendanceState copyWith({
    SessionStatus? sessionStatus,
    DateTime? checkedInAt,
    String? currentAddress,
    MovementState? movementState,
    NetworkState? networkState,
    DateTime? lastPingSentAt,
    bool? isThrottled,
    bool? isLoading,
    String? error,
  }) =>
      AttendanceState(
        sessionStatus: sessionStatus ?? this.sessionStatus,
        checkedInAt: checkedInAt ?? this.checkedInAt,
        currentAddress: currentAddress ?? this.currentAddress,
        movementState: movementState ?? this.movementState,
        networkState: networkState ?? this.networkState,
        lastPingSentAt: lastPingSentAt ?? this.lastPingSentAt,
        isThrottled: isThrottled ?? this.isThrottled,
        isLoading: isLoading ?? this.isLoading,
        error: error,
      );
}
