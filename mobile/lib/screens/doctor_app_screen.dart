import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../widgets/staff_common.dart';

class DoctorAppScreen extends StatefulWidget {
  final ApiService api;

  const DoctorAppScreen({super.key, required this.api});

  @override
  State<DoctorAppScreen> createState() => _DoctorAppScreenState();
}

class _DoctorAppScreenState extends State<DoctorAppScreen> {
  int _tab = 0;
  String _statusFilter = 'ALL';
  bool _loading = false;
  String? _error;
  List<AppointmentItem> _appointments = [];
  DoctorAnalytics? _analytics;

  @override
  void initState() {
    super.initState();
    if (_isDoctorSignedIn) {
      _refreshAll();
    }
  }

  bool get _isDoctorSignedIn =>
      widget.api.accessToken != null &&
      widget.api.currentUser?.role == 'DOCTOR';

  Future<void> _refreshAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.api.fetchStaffAppointments(),
        widget.api.fetchDoctorAnalytics(),
      ]);
      if (!mounted) return;
      setState(() {
        _appointments = results[0] as List<AppointmentItem>;
        _analytics = results[1] as DoctorAnalytics;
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

  Future<void> _runAction(AppointmentItem item, String action) async {
    try {
      await widget.api.performStaffAction(
        appointmentId: item.id,
        action: action,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Updated ${item.patientName ?? 'patient'}.')),
      );
      await _refreshAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  List<AppointmentItem> get _filtered {
    if (_statusFilter == 'ALL') return _appointments;
    return _appointments.where((a) => a.status == _statusFilter).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isDoctorSignedIn) {
      return StaffSignInCard(
        api: widget.api,
        title: 'Doctor Sign In',
        subtitle:
            'Sign in with your PMDC Doctor account to manage your live patient queue and clinic earnings.',
        portal: 'DOCTOR',
        allowedRoles: const ['DOCTOR'],
        icon: Icons.medical_services_rounded,
        onSignedIn: () {
          setState(() {});
          _refreshAll();
        },
      );
    }

    final user = widget.api.currentUser!;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: StaffHeaderBanner(
            name: user.fullName,
            subtitle: 'DOCTOR PORTAL • ${_appointments.length} Total Patients',
            onLogout: () async {
              await widget.api.clearSession();
              if (!mounted) return;
              setState(() {
                _appointments = [];
                _analytics = null;
              });
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.queue, size: 16),
                  label: Text('Queue', overflow: TextOverflow.ellipsis),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.analytics_outlined, size: 16),
                  label: Text('Clinic Analytics', overflow: TextOverflow.ellipsis),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (v) => setState(() => _tab = v.first),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _tab == 0 ? _buildQueueTab() : _buildAnalyticsTab(),
        ),
      ],
    );
  }

  Widget _buildQueueTab() {
    const filters = {
      'ALL': 'All',
      'CONFIRMED': 'Confirmed',
      'PENDING_ASSISTANT_APPROVAL': 'Pending',
      'COMPLETED': 'Completed',
    };

    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: filters.entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(entry.value),
                    selected: _statusFilter == entry.key,
                    selectedColor: const Color(0xFFCCFBF1),
                    onSelected: (_) => setState(() => _statusFilter = entry.key),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red))
          else if (_filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('No appointments match this filter.')),
            )
          else
            ..._filtered.map((appt) {
              final isConfirmed = appt.status == 'CONFIRMED';
              final isLate = appt.isMarkedLate;
              final isPending = appt.status == 'PENDING_ASSISTANT_APPROVAL';
              final isPaid = appt.paymentStatus == 'PAID';

              return QueueAppointmentCard(
                appt: appt,
                actions: [
                  if (!isPaid && (isConfirmed || isPending))
                    OutlinedButton(
                      onPressed: () => _runAction(appt, 'mark-paid'),
                      child: const Text('Mark Paid'),
                    ),
                  if (isConfirmed && isPaid)
                    FilledButton(
                      onPressed: () => _runAction(appt, 'complete'),
                      child: const Text('Complete'),
                    ),
                  if (isConfirmed && !isLate)
                    TextButton(
                      onPressed: () => _runAction(appt, 'mark-late'),
                      child: const Text('Late'),
                    ),
                  if (isConfirmed && isLate)
                    TextButton(
                      onPressed: () => _runAction(appt, 'restore-calling-order'),
                      child: const Text('Restore'),
                    ),
                ],
              );
            }),
        ],
      ),
    );
  }

  Widget _buildAnalyticsTab() {
    final stats = _analytics;
    if (_loading && stats == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (stats == null) {
      return Center(
        child: FilledButton(
          onPressed: _refreshAll,
          child: const Text('Load Clinic Analytics'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _metricRow(
            'Cash Collected',
            'Rs. ${stats.cashCollectedPkr.toInt()}',
            const Color(0xFF059669),
          ),
          _metricRow(
            'Pending Cash at Clinic',
            'Rs. ${stats.pendingCashPkr.toInt()}',
            const Color(0xFFD97706),
          ),
          _metricRow(
            'Confirmed in Queue',
            '${stats.confirmedCount}',
            const Color(0xFF0F766E),
          ),
          _metricRow(
            'Pending Reception Approval',
            '${stats.pendingApprovalCount}',
            const Color(0xFF475569),
          ),
          _metricRow(
            'Completed Consultations',
            '${stats.completedAppointments}',
            const Color(0xFF0284C7),
          ),
          _metricRow(
            'Available / Total Slots',
            '${stats.availableSlots} / ${stats.totalSlots}',
            const Color(0xFF7C3AED),
          ),
        ],
      ),
    );
  }

  Widget _metricRow(String label, String value, Color accent) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: ListTile(
        title: Text(
          label,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        trailing: Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: accent,
          ),
        ),
      ),
    );
  }
}
