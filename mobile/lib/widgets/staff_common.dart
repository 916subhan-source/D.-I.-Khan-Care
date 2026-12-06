import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class StaffSignInCard extends StatefulWidget {
  final ApiService api;
  final String title;
  final String subtitle;
  final String portal;
  final List<String> allowedRoles;
  final IconData icon;
  final VoidCallback onSignedIn;

  const StaffSignInCard({
    super.key,
    required this.api,
    required this.title,
    required this.subtitle,
    required this.portal,
    required this.allowedRoles,
    required this.icon,
    required this.onSignedIn,
  });

  @override
  State<StaffSignInCard> createState() => _StaffSignInCardState();
}

class _StaffSignInCardState extends State<StaffSignInCard> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_emailCtrl.text.trim().isEmpty || _passCtrl.text.isEmpty) {
      setState(() => _error = 'Enter your registered email and password.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await widget.api.staffLogin(
        email: _emailCtrl.text,
        password: _passCtrl.text,
        portal: widget.portal,
      );
      if (!widget.allowedRoles.contains(user.role)) {
        await widget.api.clearSession();
        if (!mounted) return;
        setState(() {
          _error =
              'Account role "${user.role}" cannot sign into ${widget.title}.';
          _loading = false;
        });
        return;
      }
      if (!mounted) return;
      setState(() => _loading = false);
      widget.onSignedIn();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: const Color(0xFFCCFBF1),
                  child: Icon(widget.icon, color: const Color(0xFF0F766E)),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.subtitle,
                  style:
                      const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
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
                      style: const TextStyle(
                        color: Color(0xFFBE123C),
                        fontSize: 12.5,
                      ),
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
                        : const Text('Sign In'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class StaffHeaderBanner extends StatelessWidget {
  final String name;
  final String subtitle;
  final VoidCallback onLogout;

  const StaffHeaderBanner({
    super.key,
    required this.name,
    required this.subtitle,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: const Color(0xFF0F766E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFFCCFBF1),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onLogout,
              icon: const Icon(Icons.logout, color: Colors.white),
              tooltip: 'Sign out',
            ),
          ],
        ),
      ),
    );
  }
}

class StaffTabSwitch extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final String firstLabel;
  final IconData firstIcon;
  final String secondLabel;
  final IconData secondIcon;

  const StaffTabSwitch({
    super.key,
    required this.selectedIndex,
    required this.onChanged,
    required this.firstLabel,
    required this.firstIcon,
    required this.secondLabel,
    required this.secondIcon,
  });

  Widget _buildTab({
    required int index,
    required String label,
    required IconData icon,
  }) {
    final active = selectedIndex == index;
    return Expanded(
      child: Material(
        color: active ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onChanged(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: active
                        ? const Color(0xFF0F766E)
                        : const Color(0xFF475569),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                      color: active
                          ? const Color(0xFF0F172A)
                          : const Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _buildTab(index: 0, label: firstLabel, icon: firstIcon),
          const SizedBox(width: 4),
          _buildTab(index: 1, label: secondLabel, icon: secondIcon),
        ],
      ),
    );
  }
}

class QueueAppointmentCard extends StatelessWidget {
  final AppointmentItem appt;
  final List<Widget> actions;

  const QueueAppointmentCard({
    super.key,
    required this.appt,
    required this.actions,
  });

  String _shortStatus(String raw) {
    switch (raw.toUpperCase()) {
      case 'PENDING_ASSISTANT_APPROVAL':
        return 'Pending';
      case 'CONFIRMED':
        return 'Confirmed';
      case 'COMPLETED':
        return 'Completed';
      case 'CANCELLED':
        return 'Cancelled';
      case 'REJECTED':
        return 'Rejected';
      default:
        return raw.replaceAll('_', ' ');
    }
  }

  @override
  Widget build(BuildContext context) {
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
                if (appt.tokenNumber != null) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F766E),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '#${appt.tokenNumber}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    appt.patientName ?? 'Patient',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Chip(
                  label: Text(
                    _shortStatus(appt.status),
                    style: const TextStyle(fontSize: 10.5),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${appt.patientPhone ?? '-'} • ${appt.slotDate ?? ''} ${appt.slotTime ?? ''}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
            ),
            if (appt.doctorName != null && appt.doctorName!.isNotEmpty)
              Text(
                appt.doctorName!,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF0F766E),
                  fontWeight: FontWeight.w600,
                ),
              ),
            Text(
              'Fee: Rs. ${appt.feeAmount.toInt()} • ${appt.paymentStatus ?? 'PENDING_CASH'}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            if (appt.isMarkedLate) ...[
              const SizedBox(height: 4),
              const Text(
                'Marked Late • Pushed to end of shift',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFD97706),
                ),
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}
