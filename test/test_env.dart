import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Loads a deterministic configuration so tests never depend on the
/// developer's local `.env`.
void loadTestEnv() {
  dotenv.loadFromString(
    envString: '''
APP_ENV=dev
API_BASE_URL=https://api.test.invalid
API_KEY=test-key
ENABLE_HTTP_LOGGING=false
USE_STUB_DATA=true
''',
  );
}
