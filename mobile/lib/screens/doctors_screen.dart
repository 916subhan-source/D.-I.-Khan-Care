import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class DoctorsScreen extends StatefulWidget {
  final ApiService api;

  const DoctorsScreen({super.key, required this.api});

  @override
  State<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _DoctorsScreenState extends State<DoctorsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<Doctor> _doctors = [];
  bool _loading = true;
  String? _error;
  String _selectedSpecialty = 'All';

  static const List<String> _specialtyChips = [
    'All',
    'General Surgeon',
    'Cardiologist',
    'Gynecologist',
    'Child Specialist',
    'Dermatologist',
    'Plastic Surgeon',
    'Medical Specialist',
  ];

  @override
  void initState() {
    super.initState();
    _loadDoctors();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDoctors() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.api.fetchDoctors();
      if (!mounted) return;
      setState(() {
        _doctors = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  bool _matchesSpecialty(String docSpecialty, String selectedFilter) {
    if (selectedFilter == 'All') return true;
    final spec = docSpecialty.toLowerCase();
    switch (selectedFilter.toLowerCase()) {
      case 'general surgeon':
        return spec.contains('general') && spec.contains('surgeon');
      case 'plastic surgeon':
        return spec.contains('plastic');
      case 'child specialist':
        return spec.contains('child') || spec.contains('pediat');
      case 'gynecologist':
        return spec.contains('gyn');
      case 'cardiologist':
        return spec.contains('cardio');
      case 'dermatologist':
        return spec.contains('dermat') || spec.contains('skin');
      case 'medical specialist':
        return spec.contains('medical specialist') ||
            spec.contains('internal medicine');
      default:
        return spec.contains(selectedFilter.toLowerCase());
    }
  }

  List<Doctor> get _filteredDoctors {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _doctors.where((doc) {
      if (!_matchesSpecialty(doc.specialty, _selectedSpecialty)) {
        return false;
      }
      if (q.isEmpty) return true;
      return doc.fullName.toLowerCase().contains(q) ||
          doc.specialty.toLowerCase().contains(q) ||
          doc.clinicAddress.toLowerCase().contains(q) ||
          doc.subRegion.toLowerCase().contains(q) ||
          (doc.expertise ?? '').toLowerCase().contains(q);
    }).toList();
  }

  void _openBookingSheet(Doctor doctor) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _DoctorBookingSheet(doctor: doctor, api: widget.api),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredDoctors;

    return RefreshIndicator(
      color: const Color(0xFF0D9488),
      onRefresh: _loadDoctors,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.verified_user, color: Color(0xFF99F6E4), size: 18),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'PMDC-VERIFIED SPECIALISTS • D.I. KHAN',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFFCCFBF1),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  'Book Doctor Appointments & Live Tokens',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  '100% Free Online Booking • Pay Cash at Clinic Arrival',
                  style: TextStyle(
                    color: Color(0xFFE2E8F0),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search doctor, specialty, DHQ / clinic...',
              prefixIcon: const Icon(Icons.search, color: Color(0xFF0D9488)),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _specialtyChips.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final chip = _specialtyChips[idx];
                final active = _selectedSpecialty == chip;
                return ChoiceChip(
                  label: Text(chip),
                  selected: active,
                  selectedColor: const Color(0xFFCCFBF1),
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? const Color(0xFF0F766E) : const Color(0xFF475569),
                  ),
                  side: BorderSide(
                    color: active ? const Color(0xFF0D9488) : const Color(0xFFE2E8F0),
                  ),
                  onSelected: (_) => setState(() => _selectedSpecialty = chip),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF0D9488)),
              ),
            )
          else if (_error != null)
            Card(
              color: const Color(0xFFFFF1F2),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      _error!,
                      style: const TextStyle(color: Color(0xFFBE123C)),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _loadDoctors,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          else if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'No specialists match your search.',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 14),
                ),
              ),
            )
          else
            ...filtered.map((doc) => _DoctorCard(
                  doctor: doc,
                  onBookTap: () => _openBookingSheet(doc),
                )),
        ],
      ),
    );
  }
}

class _DoctorCard extends StatelessWidget {
  final Doctor doctor;
  final VoidCallback onBookTap;

  const _DoctorCard({required this.doctor, required this.onBookTap});

  Future<void> _openMaps() async {
    final raw = doctor.googleMapsUrl;
    final url = (raw != null && raw.isNotEmpty)
        ? raw
        : 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(doctor.clinicAddress)}';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final imgUrl = doctor.fullProfileImageUrl;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: doctor.isSpotlight
              ? const Color(0xFF0D9488).withAlpha(120)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: imgUrl != null
                      ? Image.network(
                          imgUrl,
                          width: 68,
                          height: 68,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _avatarPlaceholder(),
                        )
                      : _avatarPlaceholder(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              doctor.fullName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.verified,
                            color: Color(0xFF0D9488),
                            size: 18,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        doctor.specialty,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F766E),
                        ),
                      ),
                      if (doctor.qualification != null &&
                          doctor.qualification!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          doctor.qualification!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 15, color: Color(0xFF64748B)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    doctor.clinicAddress,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                  ),
                ),
                TextButton.icon(
                  onPressed: _openMaps,
                  icon: const Icon(Icons.map_outlined, size: 14),
                  label: const Text('Map', style: TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: const Color(0xFF0F766E),
                  ),
                ),
              ],
            ),
            const Divider(height: 18, color: Color(0xFFF1F5F9)),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Rs. ${doctor.feeClinic.toInt()}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        doctor.nextAvailableSlot ?? 'Check schedule',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: doctor.isAvailableToday
                              ? const Color(0xFF059669)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: onBookTap,
                  icon: const Icon(Icons.calendar_month, size: 16),
                  label: const Text('Book Token'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _avatarPlaceholder() {
    return Container(
      width: 68,
      height: 68,
      color: const Color(0xFFCCFBF1),
      child: const Icon(Icons.person, color: Color(0xFF0F766E), size: 34),
    );
  }
}

class _DoctorBookingSheet extends StatefulWidget {
  final Doctor doctor;
  final ApiService api;

  const _DoctorBookingSheet({required this.doctor, required this.api});

  @override
  State<_DoctorBookingSheet> createState() => _DoctorBookingSheetState();
}

class _DoctorBookingSheetState extends State<_DoctorBookingSheet> {
  List<TimeSlot> _slots = [];
  bool _loadingSlots = true;
  String? _slotsError;
  TimeSlot? _selectedSlot;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _submitting = false;
  bool _otpSent = false;
  String? _slipNumber;
  String? _bookingMessage;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _loadSlots();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSlots() async {
    setState(() {
      _loadingSlots = true;
      _slotsError = null;
    });
    try {
      final list = await widget.api.fetchDoctorSlots(widget.doctor.id);
      if (!mounted) return;
      setState(() {
        _slots = list;
        _selectedSlot = list.isNotEmpty ? list.first : null;
        _loadingSlots = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _slotsError = e.toString();
        _loadingSlots = false;
      });
    }
  }

  Future<void> _sendOtp() async {
    if (_selectedSlot == null) {
      setState(() => _formError = 'Please select an available time slot.');
      return;
    }
    if (_nameCtrl.text.trim().length < 2) {
      setState(() => _formError = 'Please enter patient full name.');
      return;
    }
    if (_phoneCtrl.text.trim().length < 10) {
      setState(() => _formError = 'Please enter a valid mobile/WhatsApp number.');
      return;
    }

    setState(() {
      _submitting = true;
      _formError = null;
    });
    try {
      final resp = await widget.api.requestBookingOtp(
        doctorId: widget.doctor.id,
        slotId: _selectedSlot!.id,
        fullName: _nameCtrl.text,
        phone: _phoneCtrl.text,
        notes: _notesCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _bookingMessage = resp['message']?.toString() ??
            '6-digit verification code sent via WhatsApp/SMS.';
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = e.toString();
        _submitting = false;
      });
    }
  }

  Future<void> _verifyOtp() async {
    if (_otpCtrl.text.trim().length != 6) {
      setState(() => _formError = 'Enter the 6-digit verification code.');
      return;
    }
    setState(() {
      _submitting = true;
      _formError = null;
    });
    try {
      final resp = await widget.api.verifyBookingOtp(
        contact: _phoneCtrl.text,
        code: _otpCtrl.text,
        slotId: _selectedSlot!.id,
        patientName: _nameCtrl.text,
        patientPhone: _phoneCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _slipNumber = resp['slip_number']?.toString() ?? 'CONFIRMED';
        _bookingMessage = resp['message']?.toString() ??
            'Appointment request submitted successfully.';
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = e.toString();
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.doctor.fullName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${widget.doctor.specialty} • Fee Rs. ${widget.doctor.feeClinic.toInt()}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF0F766E),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Divider(height: 20),
            if (_slipNumber != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF6EE7B7)),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.check_circle,
                        color: Color(0xFF059669), size: 42),
                    const SizedBox(height: 8),
                    const Text(
                      'Digital Token Slip Generated',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF065F46),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      _slipNumber!,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _bookingMessage ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Done'),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (_otpSent) ...[
              Text(
                _bookingMessage ?? 'Enter the 6-digit OTP sent to your WhatsApp/SMS:',
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF0F766E),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: '6-Digit Verification Code',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_formError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    _formError!,
                    style: const TextStyle(color: Color(0xFFBE123C), fontSize: 12.5),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: _submitting
                          ? null
                          : () async {
                              try {
                                await widget.api.resendBookingOtp(
                                  contact: _phoneCtrl.text,
                                  slotId: _selectedSlot!.id,
                                );
                                if (!mounted) return;
                                setState(() {
                                  _formError = null;
                                  _bookingMessage =
                                      'A new 6-digit verification code was sent.';
                                });
                              } catch (e) {
                                if (!mounted) return;
                                setState(() => _formError = e.toString());
                              }
                            },
                      child: const Text('Resend Code'),
                    ),
                    FilledButton(
                      onPressed: _submitting ? null : _verifyOtp,
                      child: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Verify & Confirm'),
                    ),
                  ],
                ),
              ),
            ] else ...[
              const Text(
                '1. Select Time Slot',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 8),
              if (_loadingSlots)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_slotsError != null)
                Text(_slotsError!, style: const TextStyle(color: Colors.red))
              else if (_slots.isEmpty)
                const Text(
                  'No upcoming slots available for this doctor right now.',
                  style: TextStyle(color: Color(0xFF64748B)),
                )
              else
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _slots.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final slot = _slots[idx];
                      final selected = _selectedSlot?.id == slot.id;
                      return ChoiceChip(
                        label: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              slot.slotDateFmt,
                              style: const TextStyle(fontSize: 10.5),
                            ),
                            Text(
                              slot.startTimeFmt,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        selected: selected,
                        selectedColor: const Color(0xFFCCFBF1),
                        onSelected: (_) => setState(() => _selectedSlot = slot),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 14),
              const Text(
                '2. Patient Details (100% Free Booking)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Patient Full Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'WhatsApp / Mobile Number (e.g. 03001234567)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Symptoms / Visit Note (Optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              if (_formError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    _formError!,
                    style: const TextStyle(color: Color(0xFFBE123C), fontSize: 12.5),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: (_submitting || _slots.isEmpty) ? null : _sendOtp,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Request Free Digital Token',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
