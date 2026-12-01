import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class StaffPortalScreen extends StatefulWidget {
  final ApiService api;

  const StaffPortalScreen({super.key, required this.api});

  @override
  State<StaffPortalScreen> createState() => _StaffPortalScreenState();
}

class _StaffPortalScreenState extends State<StaffPortalScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String _selectedPortal = 'DOCTOR';
  bool _loading = false;
  String? _error;
  List<AppointmentItem> _appointments = [];

  @override
  void initState() {
    super.initState();
    if (widget.api.accessToken != null && widget.api.currentUser != null) {
      _loadQueue();
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.api.staffLogin(
        email: _emailCtrl.text,
        password: _passCtrl.text,
        portal: _selectedPortal,
      );
      await _loadQueue();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadQueue() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.api.fetchStaffAppointments();
      if (!mounted) return;
      setState(() {
        _appointments = list;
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
        SnackBar(content: Text('Updated ${item.patientName ?? 'appointment'}.')),
      );
      await _loadQueue();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.api.currentUser;

    if (user == null || widget.api.accessToken == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Clinic Staff Portal Sign In',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'For PMDC-verified Doctors, Reception Assistants & Clinic Admins.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'DOCTOR', label: Text('Doctor')),
                      ButtonSegment(value: 'ASSISTANT', label: Text('Assistant')),
                      ButtonSegment(value: 'ADMIN', label: Text('Admin')),
                    ],
                    selected: {_selectedPortal},
                    onSelectionChanged: (s) =>
                        setState(() => _selectedPortal = s.first),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Staff Email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Color(0xFFBE123C)),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _loading ? null : _signIn,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Sign In to Portal'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final isAssistantOrAdmin =
        user.role == 'ASSISTANT' || user.role == 'ADMIN';

    return RefreshIndicator(
      onRefresh: _loadQueue,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 0,
            color: const Color(0xFF0F766E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.fullName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          '${user.role} PORTAL • ${_appointments.length} Appointments',
                          style: const TextStyle(
                            color: Color(0xFFCCFBF1),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () async {
                      await widget.api.clearSession();
                      if (!mounted) return;
                      setState(() => _appointments = []);
                    },
                    icon: const Icon(Icons.logout, color: Colors.white),
                    tooltip: 'Sign out',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red))
          else if (_appointments.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('No appointments in queue right now.')),
            )
          else
            ..._appointments.map((appt) {
              final isPending = appt.status == 'PENDING_ASSISTANT_APPROVAL';
              final isConfirmed = appt.status == 'CONFIRMED';
              final isPaid = appt.paymentStatus == 'PAID';

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              appt.patientName ?? 'Patient',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(
                              appt.status,
                              style: const TextStyle(fontSize: 10.5),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      Text(
                        '${appt.patientPhone ?? '-'} • ${appt.slotDate ?? ''} ${appt.slotTime ?? ''}',
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF475569)),
                      ),
                      Text(
                        'Fee: Rs. ${appt.feeAmount.toInt()} • ${appt.paymentStatus ?? 'PENDING_CASH'}',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (isAssistantOrAdmin && isPending)
                            FilledButton(
                              onPressed: () => _runAction(appt, 'approve'),
                              child: const Text('Approve'),
                            ),
                          if (!isPaid &&
                              (isConfirmed || isPending))
                            OutlinedButton(
                              onPressed: () => _runAction(appt, 'mark-paid'),
                              child: const Text('Mark Paid'),
                            ),
                          if (isConfirmed)
                            FilledButton.tonal(
                              onPressed: () => _runAction(appt, 'complete'),
                              child: const Text('Complete'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
