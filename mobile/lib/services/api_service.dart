import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiService {
  static const String baseUrl = 'https://dikhancare.io/api/v1';
  static const String _tokenKey = 'dikhan_staff_access_token';
  static const String _userKey = 'dikhan_staff_user';
  static const Duration _timeout = Duration(seconds: 20);

  final http.Client _client;
  String? _accessToken;
  StaffUser? _currentUser;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  String? get accessToken => _accessToken;
  StaffUser? get currentUser => _currentUser;

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString(_tokenKey);
    final rawUser = prefs.getString(_userKey);
    if (rawUser != null && rawUser.isNotEmpty) {
      try {
        _currentUser =
            StaffUser.fromJson(jsonDecode(rawUser) as Map<String, dynamic>);
      } catch (_) {
        _currentUser = null;
      }
    }
  }

  Future<void> clearSession() async {
    _accessToken = null;
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }

  Map<String, String> _headers({bool withAuth = false}) {
    final map = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (withAuth && _accessToken != null && _accessToken!.isNotEmpty) {
      map['Authorization'] = 'Bearer $_accessToken';
    }
    return map;
  }

  dynamic _decodeResponse(http.Response response, {bool clearOn401 = false}) {
    final text = response.body;
    dynamic decoded;
    if (text.isNotEmpty) {
      try {
        decoded = jsonDecode(text);
      } catch (_) {
        decoded = null;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    if (response.statusCode == 401 && clearOn401) {
      _accessToken = null;
      _currentUser = null;
      SharedPreferences.getInstance().then((prefs) async {
        await prefs.remove(_tokenKey);
        await prefs.remove(_userKey);
      });
    }

    String errMsg = 'Server request failed (${response.statusCode}).';
    if (decoded is Map<String, dynamic>) {
      final detail = decoded['detail'];
      if (detail is String && detail.isNotEmpty) {
        errMsg = detail;
      } else if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map<String, dynamic> && first['msg'] is String) {
          errMsg = first['msg'] as String;
        }
      } else if (decoded['message'] is String) {
        errMsg = decoded['message'];
      }
    }
    throw ApiException(errMsg, response.statusCode);
  }

  // ── Public Doctor Directory & Booking ──────────────────────────────────────

  Future<List<Doctor>> fetchDoctors({
    String? specialty,
    String? subRegion,
    String? shift,
  }) async {
    final query = <String, String>{};
    if (specialty != null && specialty.isNotEmpty) query['specialty'] = specialty;
    if (subRegion != null && subRegion.isNotEmpty) query['sub_region'] = subRegion;
    if (shift != null && shift.isNotEmpty) query['shift'] = shift;

    final uri = Uri.parse('$baseUrl/doctors').replace(
      queryParameters: query.isEmpty ? null : query,
    );
    final res = await _client.get(uri, headers: _headers()).timeout(_timeout);
    final data = _decodeResponse(res);
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(Doctor.fromJson)
          .toList();
    }
    return [];
  }

  Future<List<TimeSlot>> fetchDoctorSlots(String doctorId) async {
    final uri = Uri.parse('$baseUrl/doctors/$doctorId/slots');
    final res = await _client.get(uri, headers: _headers()).timeout(_timeout);
    final data = _decodeResponse(res);
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(TimeSlot.fromJson)
          .toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> requestBookingOtp({
    required String doctorId,
    required String slotId,
    required String fullName,
    required String phone,
    String? whatsappNumber,
    String? notes,
  }) async {
    final uri = Uri.parse('$baseUrl/booking/request');
    final body = {
      'doctor_id': doctorId,
      'slot_id': slotId,
      'full_name': fullName.trim(),
      'phone': phone.trim(),
      'whatsapp_number':
          (whatsappNumber != null && whatsappNumber.trim().isNotEmpty)
              ? whatsappNumber.trim()
              : phone.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };
    final res = await _client
        .post(uri, headers: _headers(), body: jsonEncode(body))
        .timeout(_timeout);
    return (_decodeResponse(res) as Map<String, dynamic>?) ?? {};
  }

  Future<void> resendBookingOtp({
    required String contact,
    required String slotId,
  }) async {
    final uri = Uri.parse('$baseUrl/booking/resend-otp');
    final res = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({'phone': contact.trim(), 'slot_id': slotId}),
        )
        .timeout(_timeout);
    _decodeResponse(res);
  }

  Future<Map<String, dynamic>> verifyBookingOtp({
    required String contact,
    required String code,
    required String slotId,
    required String patientName,
    required String patientPhone,
  }) async {
    final uri = Uri.parse('$baseUrl/booking/verify');
    final res = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({
            'contact': contact.trim(),
            'code': code.trim(),
            'slot_id': slotId,
            'patient_name': patientName.trim(),
            'patient_phone': patientPhone.trim(),
          }),
        )
        .timeout(_timeout);
    return (_decodeResponse(res) as Map<String, dynamic>?) ?? {};
  }

  // ── Track Appointment & Live Queue ─────────────────────────────────────────

  Future<List<AppointmentItem>> trackAppointments({
    String? phone,
    String? slipNumber,
  }) async {
    final uri = Uri.parse('$baseUrl/booking/track');
    final res = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({
            if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
            if (slipNumber != null && slipNumber.trim().isNotEmpty)
              'slip_number': slipNumber.trim(),
          }),
        )
        .timeout(_timeout);
    final data = _decodeResponse(res);
    if (data is Map<String, dynamic>) {
      final list = data['appointments'];
      if (list is List) {
        return list
            .whereType<Map<String, dynamic>>()
            .map(AppointmentItem.fromJson)
            .toList();
      }
      return [AppointmentItem.fromJson(data)];
    }
    return [];
  }

  Future<Map<String, dynamic>> fetchLiveQueue({String? doctorId}) async {
    final uri = Uri.parse('$baseUrl/booking/live-queue').replace(
      queryParameters:
          (doctorId != null && doctorId.isNotEmpty) ? {'doctor_id': doctorId} : null,
    );
    final res = await _client.get(uri, headers: _headers()).timeout(_timeout);
    return (_decodeResponse(res) as Map<String, dynamic>?) ?? {};
  }

  // ── Staff Authentication & Queue Operations ────────────────────────────────

  Future<StaffUser> staffLogin({
    required String email,
    required String password,
    required String portal,
  }) async {
    final uri = Uri.parse('$baseUrl/auth/login');
    final res = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
            'portal': portal,
            'device_name': 'D.I. Khan Care Flutter App (Android)',
          }),
        )
        .timeout(_timeout);

    final data = _decodeResponse(res) as Map<String, dynamic>;
    final token = data['access_token']?.toString();
    final userJson = data['user'] as Map<String, dynamic>?;
    if (token == null || userJson == null) {
      throw ApiException('Invalid login response from server.');
    }

    _accessToken = token;
    _currentUser = StaffUser.fromJson(userJson);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setString(_userKey, jsonEncode(userJson));
    return _currentUser!;
  }

  Future<List<AppointmentItem>> fetchStaffAppointments() async {
    final role = _currentUser?.role ?? 'ASSISTANT';
    final path = role == 'DOCTOR' ? '/doctor/appointments' : '/assistant/queue';
    final uri = Uri.parse('$baseUrl$path');
    final res = await _client
        .get(uri, headers: _headers(withAuth: true))
        .timeout(_timeout);
    final data = _decodeResponse(res, clearOn401: true);
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(AppointmentItem.fromJson)
          .toList();
    }
    return [];
  }

  Future<void> performStaffAction({
    required String appointmentId,
    required String action,
  }) async {
    final role = _currentUser?.role ?? 'ASSISTANT';
    final prefix = role == 'DOCTOR' ? '/doctor' : '/assistant';
    final uri = Uri.parse('$baseUrl$prefix/appointments/$appointmentId/$action');
    final res = await _client
        .post(uri, headers: _headers(withAuth: true))
        .timeout(_timeout);
    _decodeResponse(res, clearOn401: true);
  }

  Future<DoctorAnalytics> fetchDoctorAnalytics() async {
    final uri = Uri.parse('$baseUrl/doctor/analytics');
    final res = await _client
        .get(uri, headers: _headers(withAuth: true))
        .timeout(_timeout);
    final data = _decodeResponse(res, clearOn401: true);
    if (data is Map<String, dynamic>) {
      return DoctorAnalytics.fromJson(data);
    }
    throw ApiException('Invalid analytics payload.');
  }

  Future<List<LinkedDoctor>> fetchLinkedDoctors() async {
    final uri = Uri.parse('$baseUrl/assistant/my-doctors');
    final res = await _client
        .get(uri, headers: _headers(withAuth: true))
        .timeout(_timeout);
    final data = _decodeResponse(res, clearOn401: true);
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(LinkedDoctor.fromJson)
          .toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> posBookAppointment({
    required String doctorId,
    required String slotId,
    required String patientName,
    required String patientPhone,
    String paymentStatus = 'PENDING_CASH',
    String? notes,
  }) async {
    final uri = Uri.parse('$baseUrl/assistant/pos/book');
    final res = await _client
        .post(
          uri,
          headers: _headers(withAuth: true),
          body: jsonEncode({
            'doctor_id': doctorId,
            'slot_id': slotId,
            'patient_name': patientName.trim(),
            'patient_phone': patientPhone.trim(),
            'payment_status': paymentStatus,
            if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          }),
        )
        .timeout(_timeout);
    return (_decodeResponse(res, clearOn401: true) as Map<String, dynamic>?) ??
        {};
  }
}
