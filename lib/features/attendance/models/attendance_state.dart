enum SessionStatus { unknown, unavailable, noSession, active, closedToday }

/// Result of a check-in attempt.
enum CheckinOutcome {
  /// A new session was opened.
  created,

  /// The server already had an open session today. Continue live sharing.
  resumed,

  /// Today's session was already closed. No new check-in is allowed today.
  alreadyClosed,

  /// Request failed. The error message is in state.error.
  failed,
}
/// Result of a check-out attempt.
enum CheckoutOutcome {
  /// The session was closed now.
  closed,

  /// The server has no open session for today (new day, or already closed).
  noOpenSession,

  /// Request failed. The user is still on duty.
  failed,
}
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
  /// True after the server returned 403 on check-in. Shows the "not available
  /// for this role" card instead of the check-in button.
  final bool checkinForbidden;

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
    this.checkinForbidden = false,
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
    bool? checkinForbidden,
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
        checkinForbidden: checkinForbidden ?? this.checkinForbidden,
      );
}
