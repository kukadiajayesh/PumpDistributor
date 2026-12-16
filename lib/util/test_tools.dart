import 'package:flutter/foundation.dart';

/// Whether the "autofill test data" helpers are available.
///
/// Always on in debug builds. A release build gets them only when it is built
/// with `--dart-define=TEST_TOOLS=true` — `TEST_TOOLS=true` in `.env` does that
/// when the build passes `--dart-define-from-file=.env`. Leave it out (or set
/// it to `false`) for a build that goes to real users.
const bool kTestTools = kDebugMode || bool.fromEnvironment('TEST_TOOLS');
