import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/config/environment.dart';
import 'package:buddy/config/map_config.dart';

void main() {
  test('builds use staging unless told otherwise', () {
    expect(AppEnvironment.name, 'staging');
    expect(
      AppEnvironment.optionsFor('staging', release: false).projectId,
      'application-livora',
    );
  });

  test('a development build can never open production', () {
    expect(
      () => AppEnvironment.optionsFor('production', release: false),
      throwsStateError,
    );
  });

  test('an environment without its own project fails instead of falling back', () {
    for (final name in ['development', 'production', 'prod', '']) {
      expect(
        () => AppEnvironment.optionsFor(name, release: true),
        throwsStateError,
        reason: name,
      );
    }
  });

  test('no map key is built in', () {
    expect(MapConfig.mapTilerApiKey, isEmpty);
    expect(MapConfig.styleUrlFor('abc'), endsWith('?key=abc'));
    expect(MapConfig.styleUrlFor(' '), isEmpty);
  });
}
