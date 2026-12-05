import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class TrackScreen extends StatefulWidget {
  final ApiService api;

  const TrackScreen({super.key, required this.api});

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  final _phoneCtrl = TextEditingController();
  final _slipCtrl = TextEditingController();

  bool _searching = false;
  String? _searchError;
  List<AppointmentItem> _results = [];

  bool _loadingLive = true;
  Map<String, dynamic>? _liveQueue;

  @override
  void initState() {
    super.initState();
    _loadLiveQueue();
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _slipCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLiveQueue() async {
    setState(() => _loadingLive = true);
    try {
      final data = await widget.api.fetchLiveQueue();
      if (!mounted) return;
      setState(() {
        _liveQueue = data;
        _loadingLive = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingLive = false);
    }
  }

  Future<void> _trackNow() async {
    if (_phoneCtrl.text.trim().isEmpty && _slipCtrl.text.trim().isEmpty) {
      setState(() => _searchError = 'Enter mobile number or slip number.');
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final items = await widget.api.trackAppointments(
        phone: _phoneCtrl.text,
        slipNumber: _slipCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _results = items;
        _searching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searchError = e.toString();
        _results = [];
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final queueDoctor = _liveQueue?['doctor'];
    final nowServing = _liveQueue?['now_serving'];
    final upcoming = (_liveQueue?['upcoming'] is List)
        ? (_liveQueue!['upcoming'] as List)
        : const [];
    final stats = _liveQueue?['stats'];

    return RefreshIndicator(
      color: const Color(0xFF0D9488),
      onRefresh: _loadLiveQueue,
      child: ListView(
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
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Track Your Appointment Slip',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Check live approval status, token number, and clinic timing.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Mobile / WhatsApp Number',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _slipCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Digital Slip Number (Optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_searchError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        _searchError!,
                        style: const TextStyle(color: Color(0xFFBE123C)),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _searching ? null : _trackNow,
                      icon: const Icon(Icons.search),
                      label: Text(_searching ? 'Searching...' : 'Track Status'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 14),
            ..._results.map((appt) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFF99F6E4)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                appt.doctorName ?? 'Specialist Clinic',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFCCFBF1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                appt.status.replaceAll('_', ' '),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F766E),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (appt.tokenNumber != null)
                          Text(
                            'Token #${appt.tokenNumber}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F766E),
                            ),
                          ),
                        Text('Slip: ${appt.slipNumber ?? appt.id}'),
                        Text(
                            'Patient: ${appt.patientName ?? '-'} (${appt.patientPhone ?? '-'})'),
                        if (appt.slotDate != null || appt.slotTime != null)
                          Text(
                              'Schedule: ${appt.slotDate ?? ''} • ${appt.slotTime ?? ''}'),
                        Text(
                          'Fee: Rs. ${appt.feeAmount.toInt()} (${appt.paymentStatus ?? 'PENDING_CASH'})',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                )),
          ],
          const SizedBox(height: 18),
          Card(
            elevation: 0,
            color: const Color(0xFF0F172A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.sensors, color: Color(0xFF2DD4BF), size: 18),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Live Clinic Queue Board',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _loadLiveQueue,
                        icon: const Icon(Icons.refresh, color: Colors.white70),
                      ),
                    ],
                  ),
                  if (_loadingLive)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: CircularProgressIndicator(color: Color(0xFF2DD4BF)),
                      ),
                    )
                  else ...[
                    if (queueDoctor is Map) ...[
                      Text(
                        '${queueDoctor['name'] ?? 'Clinic'} • ${queueDoctor['specialty'] ?? ''}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      nowServing is Map
                          ? 'Now Serving Token #${nowServing['token_number'] ?? '-'} • ${nowServing['patient_name'] ?? ''}'
                          : 'No patient currently in consultation.',
                      style: const TextStyle(
                        color: Color(0xFF99F6E4),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      stats is Map
                          ? 'Waiting: ${stats['waiting'] ?? upcoming.length} • Completed: ${stats['completed'] ?? 0}'
                          : 'Upcoming in Queue: ${upcoming.length}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                    if (upcoming.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: upcoming.take(4).map((u) {
                          final token = (u is Map) ? u['token_number'] : null;
                          final pName = (u is Map) ? u['patient_name'] : null;
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white10,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '#${token ?? '-'} ${pName ?? ''}'.trim(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
