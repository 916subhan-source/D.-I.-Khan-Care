import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dikhan_care/app_role.dart';
import 'package:dikhan_care/main.dart';
import 'package:dikhan_care/services/api_service.dart';

class _TestBackendState {
  Map<String, dynamic>? lastResendBody;
  Map<String, dynamic>? lastBookingRequestBody;
  Map<String, dynamic>? lastPosBookBody;
  final List<String> calledActions = [];
  bool doctorMarkedLate = false;
  bool doctorMarkedPaid = false;
  bool assistantApproved = false;
  String loginRoleToReturn = 'DOCTOR';

  ApiService createApi() {
    final mockClient = MockClient((request) async {
      final path = request.url.path;

      if (path.endsWith('/doctors')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'doc-1',
              'user_id': 'user-1',
              'full_name': 'Dr. Waqar Khan Gandapur',
              'specialty': 'General & Laparoscopic Surgeon',
              'sub_region': 'Opposite DHQ Hospital',
              'clinic_address': 'RK Surgical & Aesthetic Clinic, D.I. Khan',
              'fee_clinic': 1000,
              'shift': 'MORNING',
              'morning_start': '09:00',
              'morning_end': '15:00',
              'evening_start': '16:00',
              'evening_end': '21:00',
              'is_spotlight': true,
              'verification_status': 'verified',
              'off_days': 'friday',
              'experience_years': 5,
              'next_available_slot': 'Today • 05:00 PM (4 slots left)',
              'is_available_today': true,
              'today_status': 'OPEN',
              'upcoming_slots_count': 4,
            }
          ]),
          200,
        );
      }

      if (path.endsWith('/doctors/doc-1/slots')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'slot-1',
              'doctor_id': 'doc-1',
              'start_time': '2026-12-06T12:00:00+00:00',
              'end_time': '2026-12-06T12:15:00+00:00',
              'status': 'available',
              'slot_date': '2026-12-06',
              'slot_date_fmt': 'Sun, 06 Dec',
              'start_time_fmt': '05:00 PM',
              'end_time_fmt': '05:15 PM',
            }
          ]),
          200,
        );
      }

      if (path.endsWith('/booking/request')) {
        lastBookingRequestBody =
            jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'status': 'OTP_SENT',
            'message': '6-digit verification code sent via WhatsApp.',
          }),
          200,
        );
      }

      if (path.endsWith('/booking/resend-otp')) {
        lastResendBody = jsonDecode(request.body) as Map<String, dynamic>;
        if (!lastResendBody!.containsKey('phone')) {
          return http.Response(
            jsonEncode({
              'detail': [
                {'msg': 'Field required: phone'}
              ]
            }),
            422,
          );
        }
        return http.Response(
          jsonEncode({'status': 'OTP_SENT', 'message': 'Code resent.'}),
          200,
        );
      }

      if (path.endsWith('/booking/verify')) {
        return http.Response(
          jsonEncode({
            'status': 'SUCCESS',
            'slip_number': 'DIK-SURG-20261206-003-8821',
            'message': 'Appointment request submitted successfully.',
          }),
          200,
        );
      }

      if (path.endsWith('/booking/track')) {
        return http.Response(
          jsonEncode({
            'appointments': [
              {
                'id': 'appt-track-1',
                'status': 'CONFIRMED',
                'slip_number': 'DIK-SURG-20261206-003-8821',
                'token_number': 3,
                'patient_name': 'Ali Khan',
                'patient_phone': '03001234567',
                'doctor_name': 'Dr. Waqar Khan Gandapur',
                'slot_date': 'Sun, 06 Dec',
                'slot_time': '05:00 PM',
                'payment_status': 'PENDING_CASH',
                'fee_amount': 1000,
              }
            ]
          }),
          200,
        );
      }

      if (path.endsWith('/booking/live-queue')) {
        return http.Response(
          jsonEncode({
            'doctor': {
              'name': 'Dr. Waqar Khan Gandapur',
              'specialty': 'General & Laparoscopic Surgeon',
            },
            'now_serving': {'token_number': 2, 'patient_name': 'Bil***'},
            'upcoming': [
              {'token_number': 3, 'patient_name': 'Ali K.'}
            ],
            'stats': {'total': 5, 'completed': 1, 'waiting': 2},
          }),
          200,
        );
      }

      if (path.endsWith('/auth/login')) {
        return http.Response(
          jsonEncode({
            'access_token': 'jwt-test-token',
            'user': {
              'id': 'staff-1',
              'full_name': loginRoleToReturn == 'DOCTOR'
                  ? 'Dr. Waqar Khan Gandapur'
                  : 'Hamza Desk',
              'email': 'staff@dikhancare.io',
              'role': loginRoleToReturn,
            },
          }),
          200,
        );
      }

      if (path.endsWith('/doctor/appointments')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'doc-appt-1',
              'patient_name': 'Sanaullah Khan',
              'patient_phone': '03331234567',
              'status': 'CONFIRMED',
              'slip_number': 'DIK-SURG-20261206-007-1122',
              'slot_date': 'Sun, 06 Dec',
              'slot_time': '05:30 PM',
              'fee_amount': 1000,
              'payment_status': doctorMarkedPaid ? 'PAID' : 'PENDING_CASH',
              'notes': doctorMarkedLate ? '[LATE_PUSHED_TO_END]' : '',
            }
          ]),
          200,
        );
      }

      if (path.endsWith('/doctor/analytics')) {
        return http.Response(
          jsonEncode({
            'total_appointments': 10,
            'confirmed_count': 4,
            'pending_approval_count': 1,
            'completed_appointments': 5,
            'cancelled_count': 0,
            'available_slots': 8,
            'total_slots': 12,
            'cash_collected_pkr': 15000,
            'pending_cash_pkr': 3000,
          }),
          200,
        );
      }

      if (path.endsWith('/assistant/queue')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'asst-appt-1',
              'patient_name': 'Tariq Mehmood',
              'patient_phone': '03451234567',
              'doctor_name': 'Dr. Waqar Khan Gandapur',
              'status': assistantApproved
                  ? 'CONFIRMED'
                  : 'PENDING_ASSISTANT_APPROVAL',
              'slip_number': 'DIK-SURG-20261206-004-9988',
              'token_number': 4,
              'slot_date': 'Sun, 06 Dec',
              'slot_time': '05:15 PM',
              'fee_amount': 1000,
              'payment_status': 'PENDING_CASH',
              'notes': '',
            }
          ]),
          200,
        );
      }

      if (path.endsWith('/assistant/my-doctors')) {
        return http.Response(
          jsonEncode([
            {
              'doctor_id': 'doc-1',
              'doctor_name': 'Dr. Waqar Khan Gandapur',
              'specialty': 'General & Laparoscopic Surgeon',
              'clinic_address': 'RK Surgical & Aesthetic Clinic',
              'fee_clinic': 1000,
            }
          ]),
          200,
        );
      }

      if (path.endsWith('/assistant/pos/book')) {
        lastPosBookBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'status': 'SUCCESS',
            'slip_number': 'DIK-SURG-20261206-005-4455',
            'token_number': 5,
          }),
          200,
        );
      }

      if (path.contains('/appointments/')) {
        calledActions.add(path);
        if (path.endsWith('/mark-paid')) doctorMarkedPaid = true;
        if (path.endsWith('/mark-late')) doctorMarkedLate = true;
        if (path.endsWith('/restore-calling-order')) doctorMarkedLate = false;
        if (path.endsWith('/approve')) assistantApproved = true;
        return http.Response(jsonEncode({'status': 'SUCCESS'}), 200);
      }

      return http.Response('{}', 200);
    });
    return ApiService(client: mockClient);
  }
}

void main() {
  testWidgets(
      'Main app: specialty filter, OTP booking + resend, and slip tracking work on 360dp phone',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _TestBackendState();
    await tester.pumpWidget(
      DikhanCareApp(api: state.createApi(), role: AppRole.patient),
    );
    await tester.pumpAndSettle();

    expect(find.text('D.I. Khan Care'), findsOneWidget);
    expect(find.text('Dr. Waqar Khan Gandapur'), findsOneWidget);

    // Verify General Surgeon chip matches General & Laparoscopic Surgeon
    await tester.tap(find.text('General Surgeon'));
    await tester.pumpAndSettle();
    expect(find.text('Dr. Waqar Khan Gandapur'), findsOneWidget);

    // Open booking sheet and submit OTP booking
    await tester.tap(find.text('Book Token'));
    await tester.pumpAndSettle();
    expect(find.text('05:00 PM'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Patient Full Name'),
      'Ali Khan',
    );
    await tester.enterText(
      find.widgetWithText(
          TextField, 'WhatsApp / Mobile Number (e.g. 03001234567)'),
      '03001234567',
    );
    await tester.ensureVisible(find.text('Request Free Digital Token'));
    await tester.tap(find.text('Request Free Digital Token'));
    await tester.pumpAndSettle();

    expect(state.lastBookingRequestBody?['full_name'], 'Ali Khan');
    expect(find.text('Resend Code'), findsOneWidget);

    // Verify Resend Code sends 'phone' key expected by backend
    await tester.tap(find.text('Resend Code'));
    await tester.pumpAndSettle();
    expect(state.lastResendBody?['phone'], '03001234567');

    await tester.enterText(
      find.widgetWithText(TextField, '6-Digit Verification Code'),
      '123456',
    );
    await tester.ensureVisible(find.text('Verify & Confirm'));
    await tester.tap(find.text('Verify & Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('Digital Token Slip Generated'), findsOneWidget);
    expect(find.text('DIK-SURG-20261206-003-8821'), findsOneWidget);

    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Switch to Track & Live tab
    await tester.tap(find.text('Track & Live'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Now Serving Token #2'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Mobile / WhatsApp Number'),
      '03001234567',
    );
    await tester.ensureVisible(find.text('Track Status'));
    await tester.tap(find.text('Track Status'));
    await tester.pumpAndSettle();

    expect(find.text('Token #3'), findsOneWidget);
    expect(find.text('Slip: DIK-SURG-20261206-003-8821'), findsOneWidget);
  });

  testWidgets(
      'Doctor app: role guard, token parsing, Mark Paid / Late / Restore, and Analytics work',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _TestBackendState()..loginRoleToReturn = 'ASSISTANT';
    await tester.pumpWidget(
      DikhanCareApp(api: state.createApi(), role: AppRole.doctor),
    );
    await tester.pumpAndSettle();

    // Wrong role rejected cleanly
    await tester.enterText(
      find.widgetWithText(TextField, 'Email Address'),
      'asst@dikhancare.io',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'secret123',
    );
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot sign into Doctor Sign In'), findsOneWidget);

    // Valid Doctor sign in
    state.loginRoleToReturn = 'DOCTOR';
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('#7'), findsOneWidget);
    expect(find.text('Sanaullah Khan'), findsOneWidget);

    // Mark Late adds [LATE_PUSHED_TO_END] and switches button to Restore
    await tester.tap(find.text('Late'));
    await tester.pumpAndSettle();
    expect(find.text('Marked Late • Pushed to end of shift'), findsOneWidget);
    expect(find.text('Restore'), findsOneWidget);

    await tester.tap(find.text('Mark Paid'));
    await tester.pumpAndSettle();
    expect(find.text('Complete'), findsOneWidget);

    await tester.tap(find.text('Clinic Analytics'));
    await tester.pumpAndSettle();
    expect(find.text('Rs. 15000'), findsOneWidget);
    expect(find.text('8 / 12'), findsOneWidget);
  });

  testWidgets(
      'Assistant app: queue approval and Walk-In Desk booking work without overflow',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _TestBackendState()..loginRoleToReturn = 'ASSISTANT';
    await tester.pumpWidget(
      DikhanCareApp(api: state.createApi(), role: AppRole.assistant),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Email Address'),
      'desk@dikhancare.io',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'secret123',
    );
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('#4'), findsOneWidget);
    expect(find.text('Tariq Mehmood'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(
      state.calledActions,
      contains('/api/v1/assistant/appointments/asst-appt-1/approve'),
    );

    // Switch to Walk-In Desk
    await tester.tap(find.text('Walk-In Desk'));
    await tester.pumpAndSettle();
    expect(find.text('05:00 PM'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Walk-In Patient Name'),
      'Usman Tariq',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Mobile / WhatsApp Number'),
      '03331112223',
    );
    await tester.ensureVisible(find.text('Issue Walk-In Token'));
    await tester.tap(find.text('Issue Walk-In Token'));
    await tester.pumpAndSettle();

    expect(state.lastPosBookBody?['patient_name'], 'Usman Tariq');
    expect(find.textContaining('Token #5'), findsOneWidget);
  });
}
