/// Strongly-typed data models matching the FastAPI backend at https://dikhancare.io/api/v1.

class Doctor {
  final String id;
  final String userId;
  final String fullName;
  final String specialty;
  final String subRegion;
  final String clinicAddress;
  final String? googleMapsUrl;
  final double feeClinic;
  final String shift;
  final String morningStart;
  final String morningEnd;
  final String eveningStart;
  final String eveningEnd;
  final bool isSpotlight;
  final String verificationStatus;
  final String? profileImage;
  final String offDays;
  final String? qualification;
  final String? bio;
  final String? expertise;
  final int experienceYears;
  final String? nextAvailableSlot;
  final bool isAvailableToday;
  final String todayStatus;
  final int upcomingSlotsCount;

  Doctor({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.specialty,
    required this.subRegion,
    required this.clinicAddress,
    this.googleMapsUrl,
    required this.feeClinic,
    required this.shift,
    required this.morningStart,
    required this.morningEnd,
    required this.eveningStart,
    required this.eveningEnd,
    required this.isSpotlight,
    required this.verificationStatus,
    this.profileImage,
    required this.offDays,
    this.qualification,
    this.bio,
    this.expertise,
    required this.experienceYears,
    this.nextAvailableSlot,
    required this.isAvailableToday,
    required this.todayStatus,
    required this.upcomingSlotsCount,
  });

  factory Doctor.fromJson(Map<String, dynamic> json) {
    return Doctor(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      fullName: (json['full_name'] ?? 'Specialist Doctor').toString(),
      specialty: (json['specialty'] ?? 'Specialist').toString(),
      subRegion: (json['sub_region'] ?? 'D.I. Khan').toString(),
      clinicAddress: (json['clinic_address'] ?? '').toString(),
      googleMapsUrl: json['google_maps_url']?.toString(),
      feeClinic: (json['fee_clinic'] is num)
          ? (json['fee_clinic'] as num).toDouble()
          : double.tryParse(json['fee_clinic']?.toString() ?? '1000') ?? 1000,
      shift: (json['shift'] ?? 'EVENING').toString(),
      morningStart: (json['morning_start'] ?? '09:00').toString(),
      morningEnd: (json['morning_end'] ?? '13:00').toString(),
      eveningStart: (json['evening_start'] ?? '17:00').toString(),
      eveningEnd: (json['evening_end'] ?? '21:00').toString(),
      isSpotlight: json['is_spotlight'] == true,
      verificationStatus: (json['verification_status'] ?? 'verified').toString(),
      profileImage: json['profile_image']?.toString(),
      offDays: (json['off_days'] ?? 'sunday').toString(),
      qualification: json['qualification']?.toString(),
      bio: json['bio']?.toString(),
      expertise: json['expertise']?.toString(),
      experienceYears: (json['experience_years'] is num)
          ? (json['experience_years'] as num).toInt()
          : 5,
      nextAvailableSlot: json['next_available_slot']?.toString(),
      isAvailableToday: json['is_available_today'] == true,
      todayStatus: (json['today_status'] ?? '').toString(),
      upcomingSlotsCount: (json['upcoming_slots_count'] is num)
          ? (json['upcoming_slots_count'] as num).toInt()
          : 0,
    );
  }

  String? get fullProfileImageUrl {
    final img = profileImage;
    if (img == null || img.isEmpty) return null;
    if (img.startsWith('http://') || img.startsWith('https://')) return img;
    if (img.startsWith('/')) return 'https://dikhancare.io$img';
    return 'https://dikhancare.io/$img';
  }
}

class TimeSlot {
  final String id;
  final String doctorId;
  final String startTime;
  final String endTime;
  final String status;
  final String slotDate;
  final String slotDateFmt;
  final String startTimeFmt;
  final String endTimeFmt;

  TimeSlot({
    required this.id,
    required this.doctorId,
    required this.startTime,
    required this.endTime,
    required this.status,
    required this.slotDate,
    required this.slotDateFmt,
    required this.startTimeFmt,
    required this.endTimeFmt,
  });

  factory TimeSlot.fromJson(Map<String, dynamic> json) {
    return TimeSlot(
      id: (json['id'] ?? '').toString(),
      doctorId: (json['doctor_id'] ?? '').toString(),
      startTime: (json['start_time'] ?? '').toString(),
      endTime: (json['end_time'] ?? '').toString(),
      status: (json['status'] ?? 'available').toString(),
      slotDate: (json['slot_date'] ?? '').toString(),
      slotDateFmt: (json['slot_date_fmt'] ?? json['slot_date'] ?? '').toString(),
      startTimeFmt: (json['start_time_fmt'] ?? '').toString(),
      endTimeFmt: (json['end_time_fmt'] ?? '').toString(),
    );
  }
}

class AppointmentItem {
  final String id;
  final String status;
  final String? slipNumber;
  final String? patientName;
  final String? patientPhone;
  final String? doctorName;
  final String? specialty;
  final String? clinicAddress;
  final String? slotDate;
  final String? slotTime;
  final String? paymentStatus;
  final double feeAmount;
  final int? tokenNumber;
  final String? notes;

  AppointmentItem({
    required this.id,
    required this.status,
    this.slipNumber,
    this.patientName,
    this.patientPhone,
    this.doctorName,
    this.specialty,
    this.clinicAddress,
    this.slotDate,
    this.slotTime,
    this.paymentStatus,
    required this.feeAmount,
    this.tokenNumber,
    this.notes,
  });

  bool get isMarkedLate => (notes ?? '').contains('[LATE_PUSHED_TO_END]');

  static int? _parseTokenFromSlip(String? slip) {
    if (slip == null || slip.trim().isEmpty) return null;
    final parts = slip.trim().split('-');
    if (parts.length >= 4) {
      final parsed = int.tryParse(parts[3]);
      if (parsed != null && parsed >= 1 && parsed <= 999) {
        return parsed;
      }
    }
    return null;
  }

  factory AppointmentItem.fromJson(Map<String, dynamic> json) {
    final slip = json['slip_number']?.toString();
    final rawToken = json['token_number'];
    final parsedToken = (rawToken is num)
        ? rawToken.toInt()
        : int.tryParse(rawToken?.toString() ?? '') ?? _parseTokenFromSlip(slip);
    return AppointmentItem(
      id: (json['id'] ?? '').toString(),
      status: (json['status'] ?? 'PENDING').toString(),
      slipNumber: slip,
      patientName: json['patient_name']?.toString(),
      patientPhone: json['patient_phone']?.toString(),
      doctorName: json['doctor_name']?.toString(),
      specialty: json['specialty']?.toString(),
      clinicAddress: json['clinic_address']?.toString(),
      slotDate: json['slot_date']?.toString(),
      slotTime: json['slot_time']?.toString(),
      paymentStatus: json['payment_status']?.toString(),
      feeAmount: (json['fee_amount'] is num)
          ? (json['fee_amount'] as num).toDouble()
          : double.tryParse(json['fee_amount']?.toString() ?? '1000') ?? 1000,
      tokenNumber: parsedToken,
      notes: json['notes']?.toString(),
    );
  }
}

class StaffUser {
  final String id;
  final String fullName;
  final String email;
  final String role;

  StaffUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
  });

  factory StaffUser.fromJson(Map<String, dynamic> json) {
    return StaffUser(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? 'Staff').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'ASSISTANT').toString().toUpperCase(),
    );
  }
}

class DoctorAnalytics {
  final int totalAppointments;
  final int confirmedCount;
  final int pendingApprovalCount;
  final int completedAppointments;
  final int cancelledCount;
  final int availableSlots;
  final int totalSlots;
  final double cashCollectedPkr;
  final double pendingCashPkr;

  DoctorAnalytics({
    required this.totalAppointments,
    required this.confirmedCount,
    required this.pendingApprovalCount,
    required this.completedAppointments,
    required this.cancelledCount,
    required this.availableSlots,
    required this.totalSlots,
    required this.cashCollectedPkr,
    required this.pendingCashPkr,
  });

  factory DoctorAnalytics.fromJson(Map<String, dynamic> json) {
    int toInt(dynamic v) => (v is num) ? v.toInt() : int.tryParse('$v') ?? 0;
    double toDouble(dynamic v) =>
        (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0;
    return DoctorAnalytics(
      totalAppointments: toInt(json['total_appointments']),
      confirmedCount: toInt(json['confirmed_count']),
      pendingApprovalCount: toInt(json['pending_approval_count']),
      completedAppointments: toInt(json['completed_appointments']),
      cancelledCount: toInt(json['cancelled_count']),
      availableSlots: toInt(json['available_slots']),
      totalSlots: toInt(json['total_slots']),
      cashCollectedPkr: toDouble(json['cash_collected_pkr']),
      pendingCashPkr: toDouble(json['pending_cash_pkr']),
    );
  }
}

class LinkedDoctor {
  final String doctorId;
  final String doctorName;
  final String specialty;
  final String clinicAddress;
  final double feeClinic;

  LinkedDoctor({
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    required this.clinicAddress,
    required this.feeClinic,
  });

  factory LinkedDoctor.fromJson(Map<String, dynamic> json) {
    return LinkedDoctor(
      doctorId: (json['doctor_id'] ?? '').toString(),
      doctorName: (json['doctor_name'] ?? 'Doctor').toString(),
      specialty: (json['specialty'] ?? 'Specialist').toString(),
      clinicAddress: (json['clinic_address'] ?? '').toString(),
      feeClinic: (json['fee_clinic'] is num)
          ? (json['fee_clinic'] as num).toDouble()
          : double.tryParse('${json['fee_clinic'] ?? 1000}') ?? 1000,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LinkedDoctor &&
          runtimeType == other.runtimeType &&
          doctorId == other.doctorId;

  @override
  int get hashCode => doctorId.hashCode;
}
