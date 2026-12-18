import 'package:flutter_test/flutter_test.dart';
import 'package:knit/app/startup/launch_destination.dart';

void main() {
  test('only an identity with its profile is onboarded', () {
    expect(
      LaunchDestination.of(hasIdentity: true, hasProfile: true),
      LaunchDestination.timeline,
    );
    expect(
      LaunchDestination.of(hasIdentity: true, hasProfile: false),
      LaunchDestination.onboarding,
    );
    expect(
      LaunchDestination.of(hasIdentity: false, hasProfile: false),
      LaunchDestination.onboarding,
    );
  });
}
