import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../widgets/staff_common.dart';

class AssistantAppScreen extends StatefulWidget {
  final ApiService api;

  const AssistantAppScreen({super.key, required this.api});

  @override
  State<AssistantAppScreen> createState() => _AssistantAppScreenState();
}

class _AssistantAppScreenState extends State<AssistantAppScreen> {
  int _tab = 0;
  String _statusFilter = 'PENDING_ASSISTANT_APPROVAL';
  bool _loading = false;
  String? _error;
  List<AppointmentItem> _queue = [];
  List<LinkedDoctor> _linkedDoctors = [];

  // Walk-in POS booking state
  LinkedDoctor? _posDoctor;
  List<TimeSlot> _posSlots = [];
  TimeSlot? _posSelectedSlot;
  bool _loadingPosSlots = false;
  bool _submittingPos = false;
  String _posPayment = 'PENDING_CASH';
  final _posNameCtrl = TextEditingController();
  final _posPhoneCtrl = TextEditingController();
  final _posNotesCtrl = TextEditingController();
  String? _posMessage;

  @override
  void initState() {
    super.initState();
    if (_isAssistantSignedIn) {
      _refreshAll();
    }
  }

  @override
  void dispose() {
    _posNameCtrl.dispose();
    _posPhoneCtrl.dispose();
    _posNotesCtrl.dispose();
    super.dispose();
  }

  bool get _isAssistantSignedIn =>
      widget.api.accessToken != null &&
      (widget.api.currentUser?.role == 'ASSISTANT' ||
          widget.api.currentUser?.role == 'ADMIN');

  Future<void> _refreshAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.api.fetchStaffAppointments(),
        widget.api.fetchLinkedDoctors(),
      ]);
      if (!mounted) return;
      final docs = results[1] as List<LinkedDoctor>;
      setState(() {
        _queue = results[0] as List<AppointmentItem>;
        _linkedDoctors = docs;
        _posDoctor ??= docs.isNotEmpty ? docs.first : null;
        _loading = false;
      });
      if (_posDoctor != null && _posSlots.isEmpty) {
        await _loadPosSlots(_posDoctor!.doctorId);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadPosSlots(String doctorId) async {
    setState(() {
      _loadingPosSlots = true;
      _posSlots = [];
      _posSelectedSlot = null;
    });
    try {
      final slots = await widget.api.fetchDoctorSlots(doctorId);
      if (!mounted) return;
      setState(() {
        _posSlots = slots;
        _posSelectedSlot = slots.isNotEmpty ? slots.first : null;
        _loadingPosSlots = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingPosSlots = false);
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
      await _refreshAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _submitWalkIn() async {
    if (_posDoctor == null || _posSelectedSlot == null) {
      setState(() => _posMessage = 'Select a linked doctor and open time slot.');
      return;
    }
    if (_posNameCtrl.text.trim().length < 2 ||
        _posPhoneCtrl.text.trim().length < 7) {
      setState(() => _posMessage = 'Enter valid patient name and phone number.');
      return;
    }
    setState(() {
      _submittingPos = true;
      _posMessage = null;
    });
    try {
      final resp = await widget.api.posBookAppointment(
        doctorId: _posDoctor!.doctorId,
        slotId: _posSelectedSlot!.id,
        patientName: _posNameCtrl.text,
        patientPhone: _posPhoneCtrl.text,
        paymentStatus: _posPayment,
        notes: _posNotesCtrl.text,
      );
      if (!mounted) return;
      final token = resp['token_number'] ?? '';
      final slip = resp['slip_number'] ?? 'CONFIRMED';
      setState(() {
        _submittingPos = false;
        _posNameCtrl.clear();
        _posPhoneCtrl.clear();
        _posNotesCtrl.clear();
        _posMessage = 'Confirmed! Slip: $slip ${token != '' ? '• Token #$token' : ''}';
      });
      await _loadPosSlots(_posDoctor!.doctorId);
      await _refreshAll();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submittingPos = false;
        _posMessage = e.toString();
      });
    }
  }

  List<AppointmentItem> get _filteredQueue {
    if (_statusFilter == 'ALL') return _queue;
    return _queue.where((a) => a.status == _statusFilter).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAssistantSignedIn) {
      return StaffSignInCard(
        api: widget.api,
        title: 'Reception Assistant Sign In',
        subtitle:
            'Approve patient tokens, collect clinic cash fees, and book walk-in patients.',
        portal: 'ASSISTANT',
        allowedRoles: const ['ASSISTANT', 'ADMIN'],
        icon: Icons.support_agent_rounded,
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
            subtitle:
                '${user.role} DESK • ${_linkedDoctors.length} Linked Clinic(s)',
            onLogout: () async {
              await widget.api.clearSession();
              if (!mounted) return;
              setState(() {
                _queue = [];
                _linkedDoctors = [];
                _posDoctor = null;
                _posSlots = [];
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
                  icon: Icon(Icons.fact_check_outlined, size: 16),
                  label: Text('Queue', overflow: TextOverflow.ellipsis),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.add_box_outlined, size: 16),
                  label: Text('Walk-In Desk', overflow: TextOverflow.ellipsis),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (v) => setState(() => _tab = v.first),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _tab == 0 ? _buildQueueTab() : _buildWalkInTab(),
        ),
      ],
    );
  }

  Widget _buildQueueTab() {
    const filters = {
      'PENDING_ASSISTANT_APPROVAL': 'Needs Approval',
      'CONFIRMED': 'Confirmed',
      'ALL': 'All',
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
          else if (_filteredQueue.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('No appointments in this queue view.')),
            )
          else
            ..._filteredQueue.map((appt) {
              final isPending = appt.status == 'PENDING_ASSISTANT_APPROVAL';
              final isConfirmed = appt.status == 'CONFIRMED';
              final isLate = appt.isMarkedLate;
              final isPaid = appt.paymentStatus == 'PAID';

              return QueueAppointmentCard(
                appt: appt,
                actions: [
                  if (isPending)
                    FilledButton(
                      onPressed: () => _runAction(appt, 'approve'),
                      child: const Text('Approve'),
                    ),
                  if (isPending)
                    TextButton(
                      onPressed: () => _runAction(appt, 'reject'),
                      child: const Text('Reject'),
                    ),
                  if (!isPaid && (isPending || isConfirmed))
                    OutlinedButton(
                      onPressed: () => _runAction(appt, 'mark-paid'),
                      child: const Text('Mark Paid'),
                    ),
                  if (isConfirmed && isPaid)
                    FilledButton.tonal(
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

  Widget _buildWalkInTab() {
    if (_linkedDoctors.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No doctors linked to this assistant account yet.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        DropdownButtonFormField<LinkedDoctor>(
          value: _posDoctor,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Select Linked Doctor',
            border: OutlineInputBorder(),
            filled: true,
            fillColor: Colors.white,
          ),
          items: _linkedDoctors
              .map(
                (d) => DropdownMenuItem(
                  value: d,
                  child: Text(
                    '${d.doctorName} (${d.specialty})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (doc) {
            if (doc == null) return;
            setState(() => _posDoctor = doc);
            _loadPosSlots(doc.doctorId);
          },
        ),
        const SizedBox(height: 12),
        if (_loadingPosSlots)
          const Center(child: CircularProgressIndicator())
        else if (_posSlots.isEmpty)
          const Text(
            'No open slots remaining for this doctor.',
            style: TextStyle(color: Color(0xFF64748B)),
          )
        else
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _posSlots.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final slot = _posSlots[idx];
                return ChoiceChip(
                  label: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(slot.slotDateFmt, style: const TextStyle(fontSize: 10)),
                      Text(
                        slot.startTimeFmt,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  selected: _posSelectedSlot?.id == slot.id,
                  selectedColor: const Color(0xFFCCFBF1),
                  onSelected: (_) => setState(() => _posSelectedSlot = slot),
                );
              },
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _posNameCtrl,
          decoration: const InputDecoration(
            labelText: 'Walk-In Patient Name',
            border: OutlineInputBorder(),
            filled: true,
            fillColor: Colors.white,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _posPhoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Mobile / WhatsApp Number',
            border: OutlineInputBorder(),
            filled: true,
            fillColor: Colors.white,
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _posPayment,
          decoration: const InputDecoration(
            labelText: 'Cash Payment Status',
            border: OutlineInputBorder(),
            filled: true,
            fillColor: Colors.white,
          ),
          items: const [
            DropdownMenuItem(value: 'PENDING_CASH', child: Text('Pay Later at Desk')),
            DropdownMenuItem(value: 'PAID', child: Text('Cash Paid Now')),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _posPayment = v);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _posNotesCtrl,
          decoration: const InputDecoration(
            labelText: 'Notes (Optional)',
            border: OutlineInputBorder(),
            filled: true,
            fillColor: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        if (_posMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              _posMessage!,
              style: TextStyle(
                color: _posMessage!.startsWith('Confirmed!')
                    ? const Color(0xFF059669)
                    : const Color(0xFFBE123C),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        FilledButton.icon(
          onPressed: _submittingPos ? null : _submitWalkIn,
          icon: const Icon(Icons.confirmation_number_outlined),
          label: Text(_submittingPos ? 'Booking...' : 'Issue Walk-In Token'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF0D9488),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ],
    );
  }
}
