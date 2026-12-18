import 'package:mydocs/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // `flutter test` runs without --dart-define, so the defaults apply.
  test('defaults to the development environment', () {
    expect(AppConfig.environment, 'development');
    expect(AppConfig.isProduction, isFalse);
    expect(AppConfig.showDebugTools, isTrue);
    expect(AppConfig.enableLogging, isTrue);
    expect(AppConfig.appName, 'DocuNest Dev');
  });
}
