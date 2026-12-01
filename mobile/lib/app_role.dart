/// Compile-time app role for the 3 separate Google Play Store apps.
/// Pass `--dart-define=APP_ROLE=patient|doctor|assistant` when building.
enum AppRole {
  patient(
    id: 'patient',
    appTitle: 'D.I. Khan Care',
    subtitle: 'Patient Appointments & Live Queue',
    packageId: 'io.dikhancare.app',
  ),
  doctor(
    id: 'doctor',
    appTitle: 'D.I. Khan Care Doctor',
    subtitle: 'PMDC Doctor Queue & Clinic Analytics',
    packageId: 'io.dikhancare.doctor',
  ),
  assistant(
    id: 'assistant',
    appTitle: 'D.I. Khan Care Assistant',
    subtitle: 'Reception Desk & Walk-In Tokens',
    packageId: 'io.dikhancare.assistant',
  );

  final String id;
  final String appTitle;
  final String subtitle;
  final String packageId;

  const AppRole({
    required this.id,
    required this.appTitle,
    required this.subtitle,
    required this.packageId,
  });

  static const String _rawEnv =
      String.fromEnvironment('APP_ROLE', defaultValue: 'patient');

  static AppRole fromEnv() {
    switch (_rawEnv.toLowerCase()) {
      case 'doctor':
        return AppRole.doctor;
      case 'assistant':
        return AppRole.assistant;
      default:
        return AppRole.patient;
    }
  }
}
