import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/common/utils/signup_platform.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('names the platform the account was created on', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(signupPlatform(), 'ios');

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(signupPlatform(), 'android');
  });
}
