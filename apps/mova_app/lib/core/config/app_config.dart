/// Build-time configuration.
///
/// Pass the API host with `--dart-define=MOVA_API_URL=...`:
///  * Android emulator -> http://10.0.2.2:8080
///  * iOS simulator    -> http://localhost:8080
///  * Physical device  -> http://<your-lan-ip>:8080
class AppConfig {
  const AppConfig._();

  static const String appName = 'MOVA';

  static const String apiBaseUrl = String.fromEnvironment(
    'MOVA_API_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  static const Duration requestTimeout = Duration(seconds: 20);
}
