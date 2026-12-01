import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dikhan_care/main.dart';
import 'package:dikhan_care/services/api_service.dart';

void main() {
  testWidgets('D.I. Khan Care renders doctors, track, and staff tabs',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    final mockClient = MockClient((request) async {
      if (request.url.path.endsWith('/doctors')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'doc-1',
              'user_id': 'user-1',
              'full_name': 'Dr. Waqar Khan Gandapur',
              'specialty': 'General Surgeon',
              'sub_region': 'Opposite DHQ Hospital',
              'clinic_address': 'RK Surgical Clinic, D.I. Khan',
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
              'is_available_today': true,
              'today_status': 'OPEN',
              'upcoming_slots_count': 4,
            }
          ]),
          200,
        );
      }
      if (request.url.path.endsWith('/booking/live-queue')) {
        return http.Response(
          jsonEncode({'now_serving': null, 'upcoming': []}),
          200,
        );
      }
      return http.Response('{}', 200);
    });

    final api = ApiService(client: mockClient);
    await tester.pumpWidget(DikhanCareApp(api: api));
    await tester.pumpAndSettle();

    expect(find.text('D.I. Khan Care'), findsOneWidget);
    expect(find.text('Dr. Waqar Khan Gandapur'), findsOneWidget);
    expect(find.text('Doctors'), findsOneWidget);
    expect(find.text('Track & Live'), findsOneWidget);
    expect(find.text('Staff Portal'), findsOneWidget);
  });
}
