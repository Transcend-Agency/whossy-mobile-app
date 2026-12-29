import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:whossy_app/app/whossy.dart';
import 'package:whossy_app/provider/app_providers.dart';

import 'common/utils/residence.dart';
import 'common/utils/services/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // First, so the link that opened the app is not missed.
  AppLinkService.instance.init();

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await initFirebase();

  // Start up necessary services
  await CrashlyticsService().init();

  await NotificationService().init();

  // The state pickers and "Stays in" read it without waiting.
  await loadStates();

  runApp(
    MultiProvider(
      providers: appProviders,
      child: const Whossy(),
    ),
  );
}
