import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'screens/doctors_screen.dart';
import 'screens/staff_portal_screen.dart';
import 'screens/track_screen.dart';
import 'services/api_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DikhanCareApp());
}

class DikhanCareApp extends StatelessWidget {
  final ApiService? api;

  const DikhanCareApp({super.key, this.api});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'D.I. Khan Care',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0D9488),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF0F172A),
          elevation: 0,
          scrolledUnderElevation: 1,
        ),
      ),
      home: MainNavigationShell(api: api),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  final ApiService? api;

  const MainNavigationShell({super.key, this.api});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  late final ApiService _api;
  int _tabIndex = 0;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiService();
    _init();
  }

  Future<void> _init() async {
    await _api.restoreSession();
    if (!mounted) return;
    setState(() => _ready = true);
  }

  Future<void> _openPrivacyPolicy() async {
    final uri = Uri.parse('https://dikhancare.io/privacy-policy');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF0D9488)),
        ),
      );
    }

    final pages = [
      DoctorsScreen(api: _api),
      TrackScreen(api: _api),
      StaffPortalScreen(api: _api),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.local_hospital_rounded, color: Color(0xFF0D9488)),
            SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'D.I. Khan Care',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                Text(
                  'Doctor Appointment System',
                  style: TextStyle(
                    fontSize: 10,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _openPrivacyPolicy,
            tooltip: 'Privacy Policy',
            icon: const Icon(Icons.privacy_tip_outlined, color: Color(0xFF475569)),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFCCFBF1),
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.medical_services_outlined),
            selectedIcon: Icon(Icons.medical_services, color: Color(0xFF0F766E)),
            label: 'Doctors',
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_outlined),
            selectedIcon: Icon(Icons.qr_code_scanner, color: Color(0xFF0F766E)),
            label: 'Track & Live',
          ),
          NavigationDestination(
            icon: Icon(Icons.admin_panel_settings_outlined),
            selectedIcon:
                Icon(Icons.admin_panel_settings, color: Color(0xFF0F766E)),
            label: 'Staff Portal',
          ),
        ],
      ),
    );
  }
}
