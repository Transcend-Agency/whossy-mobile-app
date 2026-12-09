// Individual Providers
import 'package:provider/provider.dart';

import 'provider.dart';

final onboardingProvider = ChangeNotifierProvider(
  create: (_) => OnboardingNotifier(),
);

final signUpProvider = ChangeNotifierProvider(
  create: (_) => SignUpNotifier(),
);

final loginProvider = ChangeNotifierProvider(
  create: (_) => LoginNotifier(),
);

final preferencesProvider = ChangeNotifierProvider(
  create: (_) => PreferencesNotifier(),
);

final settingsProvider = ChangeNotifierProvider(
  create: (_) => SettingsNotifier(),
);

final editProfileProvider = ChangeNotifierProvider(
  create: (_) => EditProfileNotifier(),
);

final advancedSearchProvider = ChangeNotifierProvider(
  create: (_) => AdvancedSearchNotifier(),
);

final connectivityProvider = ChangeNotifierProvider(
  create: (_) => ConnectivityNotifier(),
);

final userSearchProvider = ChangeNotifierProvider(
  create: (_) => UserSearchNotifier(),
);

final likesProvider = ChangeNotifierProvider(
  create: (_) => LikesNotifier(),
);

final matchesProvider = ChangeNotifierProvider(
  create: (_) => MatchesNotifier(),
);

final notificationProvider = ChangeNotifierProvider(
  create: (_) => NotificationNotifier(),
);

final reportProvider = ChangeNotifierProvider(
  create: (_) => ReportNotifier(),
);

final tourProvider = ChangeNotifierProvider(
  create: (_) => TourNotifier(),
);

// Not lazy, so the saved size is read at launch and the first chat opened
// already shows it.
final chatTextSizeProvider = ChangeNotifierProvider(
  lazy: false,
  create: (_) => ChatTextSizeNotifier(),
);

// Proxy Providers
final chatsProvider = ChangeNotifierProxyProvider2<EditProfileNotifier,
    ConnectivityNotifier, ChatsNotifier>(
  create: (_) => ChatsNotifier(),
  update: (_, profileData, networkStatus, chatNotifier) {
    return chatNotifier!
      ..saveProfile(profileData.staticProfile)
      ..updateConnectivity(networkStatus.isConnected);
  },
);

final swipeAndMatchProvider = ChangeNotifierProxyProvider2<EditProfileNotifier,
    PreferencesNotifier, SwipeAndMatchNotifier>(
  create: (_) => SwipeAndMatchNotifier(),
  update: (_, profileData, preferences, swipeAndMatch) {
    return swipeAndMatch!
      ..saveProfile(profileData.staticProfile)
      ..saveFilters(
        preferences.staticCorePreferences,
        preferences.staticOtherPreferences,
      );
  },
);

final exploreProvider = ChangeNotifierProxyProvider3<EditProfileNotifier,
    AdvancedSearchNotifier, PreferencesNotifier, ExploreNotifier>(
  create: (_) => ExploreNotifier(),
  update: (_, profileData, advancedSearchPrefs, preferences, explore) {
    final prefs = preferences.staticOtherPreferences;
    return explore!
      ..saveProfile(profileData.staticProfile)
      // Explore reads these itself; a change to any of them reloads the list.
      ..saveSettings(Object.hash(
        prefs?.ageRange?['min'],
        prefs?.ageRange?['max'],
        prefs?.distance,
        prefs?.meet,
        Object.hashAll(advancedSearchPrefs.staticOptions.toDoc().values),
      ));
  },
);

// List of all providers
final appProviders = [
  onboardingProvider,
  signUpProvider,
  loginProvider,
  preferencesProvider,
  settingsProvider,
  editProfileProvider,
  connectivityProvider,
  advancedSearchProvider,
  likesProvider,
  matchesProvider,
  notificationProvider,
  reportProvider,
  tourProvider,
  chatTextSizeProvider,
  chatsProvider,
  swipeAndMatchProvider,
  exploreProvider,
  userSearchProvider,
];
