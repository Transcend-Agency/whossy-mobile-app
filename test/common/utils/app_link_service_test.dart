import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/common/utils/services/app_links/app_link_service.dart';

void main() {
  AppLinkTarget? target(String url) => appLinkTargetFor(Uri.parse(url));

  group('appLinkTargetFor', () {
    test('maps each email button to its tab', () {
      expect(target('https://whossy.com/dashboard/chat'), AppLinkTarget.chat);
      expect(
        target('https://whossy.com/dashboard/matches'),
        AppLinkTarget.matches,
      );
      expect(
        target('https://whossy.com/dashboard/explore'),
        AppLinkTarget.explore,
      );
    });

    test('maps the other website sections', () {
      expect(
        target('https://whossy.com/dashboard/swipe-and-match'),
        AppLinkTarget.swipe,
      );
      expect(
          target('https://whossy.com/dashboard/heart'), AppLinkTarget.matches);
      expect(
        target('https://whossy.com/dashboard/user-profile'),
        AppLinkTarget.profile,
      );
      expect(
        target('https://whossy.com/dashboard/notification'),
        AppLinkTarget.notifications,
      );
    });

    test('opens home for the dashboard itself or an unknown section', () {
      expect(target('https://whossy.com/dashboard'), AppLinkTarget.home);
      expect(target('https://whossy.com/dashboard/'), AppLinkTarget.home);
      expect(
          target('https://whossy.com/dashboard/billing'), AppLinkTarget.home);
    });

    test('accepts www, any letter case in the host, and query strings', () {
      expect(
          target('https://www.whossy.com/dashboard/chat'), AppLinkTarget.chat);
      expect(target('https://WHOSSY.com/dashboard/chat'), AppLinkTarget.chat);
      expect(
        target('https://whossy.com/dashboard/chat?utm_source=email'),
        AppLinkTarget.chat,
      );
      expect(
        target('https://whossy.com/dashboard/chat/abc'),
        AppLinkTarget.chat,
      );
    });

    test('ignores links that are not whossy.com/dashboard over https', () {
      expect(target('https://whossy.com/'), isNull);
      expect(target('https://whossy.com/auth'), isNull);
      expect(target('http://whossy.com/dashboard/chat'), isNull);
      expect(target('https://evil.com/dashboard/chat'), isNull);
      expect(target('https://whossy.com.evil.com/dashboard/chat'), isNull);
      expect(target('whossy://dashboard/chat'), isNull);
    });

    test('tabs line up with the home screen order', () {
      expect(AppLinkTarget.explore.tabIndex, 0);
      expect(AppLinkTarget.swipe.tabIndex, 1);
      expect(AppLinkTarget.matches.tabIndex, 2);
      expect(AppLinkTarget.chat.tabIndex, 3);
      expect(AppLinkTarget.profile.tabIndex, 4);
      expect(AppLinkTarget.home.tabIndex, isNull);
      expect(AppLinkTarget.notifications.tabIndex, isNull);
    });
  });

  group('AppLinkService', () {
    final service = AppLinkService.instance;

    tearDown(service.take);

    test('keeps a whossy link until home takes it, then clears it', () {
      service.receive(Uri.parse('https://whossy.com/dashboard/chat'));
      expect(service.pending.value, AppLinkTarget.chat);

      expect(service.take(), AppLinkTarget.chat);
      expect(service.take(), isNull);
    });

    test('ignores other links and keeps the one already waiting', () {
      service.receive(Uri.parse('https://whossy.com/dashboard/matches'));
      service.receive(Uri.parse('https://example.com/dashboard/chat'));
      expect(service.take(), AppLinkTarget.matches);
    });

    test('the newest link wins', () {
      service.receive(Uri.parse('https://whossy.com/dashboard/matches'));
      service.receive(Uri.parse('https://whossy.com/dashboard/chat'));
      expect(service.take(), AppLinkTarget.chat);
    });

    test('tells home when a link arrives', () {
      var calls = 0;
      void listener() => calls++;
      service.pending.addListener(listener);
      addTearDown(() => service.pending.removeListener(listener));

      service.receive(Uri.parse('https://whossy.com/dashboard/explore'));
      expect(calls, 1);
    });
  });
}
