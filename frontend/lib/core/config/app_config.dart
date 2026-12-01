/// Build-time configuration.
///
/// The backend URL is passed at build time, so no URL is hardcoded for
/// production before deployment is agreed (API doc §1):
///
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:5000
///
/// Default: the Android emulator's alias for the computer running the
/// backend locally.
abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000',
  );
}
