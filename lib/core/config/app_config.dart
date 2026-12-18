/// Runtime environment of the app (lab 7): `dev` or `prod`.
///
/// Values are compiled in from an env file, so switching environments needs
/// no code changes:
/// ```
/// flutter run -d chrome --dart-define-from-file=.env.dev
/// flutter build web --release --dart-define-from-file=.env.prod
/// ```
/// Without the defines the app runs as `development`.
abstract final class AppConfig {
  /// `development` or `production` (`APP_ENV`).
  static const environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  /// Name shown in the browser tab / window title (`APP_NAME`).
  static const appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'DocuNest Dev',
  );

  /// Logs BLoC events, transitions and errors to the console
  /// (`ENABLE_LOGGING`).
  static const enableLogging = bool.fromEnvironment(
    'ENABLE_LOGGING',
    defaultValue: true,
  );

  static bool get isProduction => environment == 'production';

  /// Developer-only UI: the "DEV" badge and the Sentry test button.
  static bool get showDebugTools => !isProduction;
}
