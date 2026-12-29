import 'dart:async';
import 'dart:developer';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

/// The part of the app a whossy.com link points at. The website and the app
/// share the same sections, so an email button that opens
/// whossy.com/dashboard/chat on the web opens the Chat tab here.
enum AppLinkTarget {
  /// A whossy.com/dashboard link this app has no screen for: open home.
  home(null),
  explore(0),
  swipe(1),
  matches(2),
  chat(3),
  profile(4),
  notifications(null);

  const AppLinkTarget(this.tabIndex);

  /// The bottom tab to show, or null when the target isn't a tab.
  final int? tabIndex;
}

const _linkHosts = {'whossy.com', 'www.whossy.com'};

/// Reads a link opened from outside the app, such as an email button, and
/// says where it should go. Returns null for anything that isn't a
/// whossy.com/dashboard link, which the app leaves alone.
AppLinkTarget? appLinkTargetFor(Uri uri) {
  if (uri.scheme != 'https' || !_linkHosts.contains(uri.host.toLowerCase())) {
    return null;
  }

  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty || segments.first != 'dashboard') return null;

  return switch (segments.length > 1 ? segments[1] : '') {
    'explore' => AppLinkTarget.explore,
    'swipe-and-match' => AppLinkTarget.swipe,
    'matches' || 'heart' => AppLinkTarget.matches,
    'chat' => AppLinkTarget.chat,
    'user-profile' => AppLinkTarget.profile,
    'notification' => AppLinkTarget.notifications,
    _ => AppLinkTarget.home,
  };
}

/// Holds the latest link opened from outside the app until home is on
/// screen to act on it. A link can arrive before the user is signed in or
/// before home has loaded; it waits here until then.
class AppLinkService {
  AppLinkService._();

  static final instance = AppLinkService._();

  /// Home listens to this and opens the target when it changes.
  final pending = ValueNotifier<AppLinkTarget?>(null);

  StreamSubscription<Uri>? _subscription;

  /// Start listening. Call once at startup, before the first frame, so the
  /// link that opened the app is not missed.
  void init() {
    _subscription ??= AppLinks().uriLinkStream.listen(
          receive,
          onError: (Object e) => log('Could not read an app link: $e'),
        );
  }

  @visibleForTesting
  void receive(Uri uri) {
    final target = appLinkTargetFor(uri);
    if (target != null) pending.value = target;
  }

  /// Hands over the waiting target, if any, and clears it so it is opened
  /// only once.
  AppLinkTarget? take() {
    final target = pending.value;
    pending.value = null;
    return target;
  }
}
