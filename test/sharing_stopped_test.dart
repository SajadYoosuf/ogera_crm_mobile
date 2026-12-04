import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ogera_crm_mobile/core/permissions/location_permission_state.dart';
import 'package:ogera_crm_mobile/features/attendance/models/attendance_state.dart';
import 'package:ogera_crm_mobile/features/attendance/widgets/sharing_stopped_view.dart';

bool stopped(
  SessionStatus status,
  LocationPermissionLevel level, {
  bool leftOn = false,
}) =>
    isSharingStopped(status: status, sharingLeftOn: leftOn, level: level);

void main() {
  test('on duty without "all the time" is stopped', () {
    expect(stopped(SessionStatus.active, LocationPermissionLevel.denied), isTrue);
    expect(stopped(SessionStatus.active, LocationPermissionLevel.foregroundOnly),
        isTrue);
    expect(
        stopped(SessionStatus.noSession, LocationPermissionLevel.denied,
            leftOn: true),
        isTrue);
  });

  test('full, unread permission or off duty is not stopped', () {
    expect(stopped(SessionStatus.active, LocationPermissionLevel.full), isFalse);
    expect(stopped(SessionStatus.active, LocationPermissionLevel.unknown), isFalse);
    expect(stopped(SessionStatus.noSession, LocationPermissionLevel.denied), isFalse);
    expect(
        stopped(SessionStatus.closedToday, LocationPermissionLevel.denied), isFalse);
  });

  testWidgets('shows the settings button and keeps the check-out control',
      (tester) async {
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SharingStoppedView(
          onOpenSettings: () => opened++,
          checkoutSlider: const Text('checkout-slot'),
        ),
      ),
    ));

    expect(find.text('Location sharing stopped'), findsOneWidget);
    expect(find.text('checkout-slot'), findsOneWidget);
    await tester.tap(find.text('Open Settings'));
    expect(opened, 1);
  });
}
