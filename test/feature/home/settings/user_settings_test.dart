import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/common/utils/enum/enums.dart';
import 'package:whossy_app/feature/home/settings/data/source/core_settings_text_data.dart';
import 'package:whossy_app/feature/home/settings/model/user_settings.dart';

void main() {
  group('Email notifications setting', () {
    test('is on for accounts that never set it', () {
      final settings = UserSettings.fromJson({'public_search': false});
      expect(settings.getValue(CoreSettings.emailNotifications), isTrue);
    });

    test('reads and writes user_settings.email_notifications', () {
      final settings = UserSettings.fromJson({'email_notifications': false});
      expect(settings.getValue(CoreSettings.emailNotifications), isFalse);
      expect(CoreSettings.emailNotifications.key, 'email_notifications');

      settings.updateSwitch(CoreSettings.emailNotifications, true);
      expect(settings.toJson()['email_notifications'], isTrue);
      expect(settings.getValue(CoreSettings.publicSearch), isTrue,
          reason: 'other settings are untouched');
    });

    test('is listed on the Settings screen', () {
      expect(coreSettingItems.map((item) => item.value),
          contains(CoreSettings.emailNotifications));
    });
  });
}
