import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:buddy/firebase_options.dart';

/// Which Firebase project this build talks to.
///
/// Choose with `--dart-define=APP_ENV=staging`. An environment without its own
/// project stops the app rather than using another environment's data.
class AppEnvironment {
  static const name = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'staging',
  );

  static FirebaseOptions get firebaseOptions =>
      optionsFor(name, release: kReleaseMode);

  static FirebaseOptions optionsFor(String name, {required bool release}) {
    if (name == 'production' && !release) {
      throw StateError('Only release builds may use production.');
    }
    return switch (name) {
      'staging' => DefaultFirebaseOptions.currentPlatform,
      // Add development and production here once their projects exist, together
      // with their google-services.json and GoogleService-Info.plist.
      _ => throw StateError('No Firebase project is set up for "$name".'),
    };
  }
}
