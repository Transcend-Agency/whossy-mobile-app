import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../../../../../../../common/styles/component_style.dart';
import '../../../../../../../../common/components/components.dart';
import '../../../../../../../../common/styles/text_style.dart';
import '../../../../../../../../common/utils/router/router.gr.dart';
import '../../../../../../../../common/utils/services/services.dart';
import '../../../../../../../../common/utils/utils.dart';
import '../../../../../../../../constants/index.dart';
import '../../../../../../../../provider/provider.dart';
import '../../../../model/explore_rules.dart';

/// Shown when the selected Explore filter finds nobody. Says why, and offers
/// the way out that fits: add what the filter needs, change the search, or go
/// back to Discover. Same wording as the web app.
class EmptyDataGrid extends StatelessWidget {
  const EmptyDataGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final explore = context.read<ExploreNotifier>();
    final filter = explore.filter;

    final (String title, String message, String? action, VoidCallback? onAction) =
        switch (explore.emptyReason) {
      ExploreEmptyReason.noInterests => (
          'Add some interests to use this filter',
          "You haven't added any interests to your profile yet, so we can't find people who share them.",
          'Add interests',
          () => Nav.push(context, const EditProfile()),
        ),
      ExploreEmptyReason.noPreference => (
          "Choose what you're looking for",
          'Set your relationship preference to see people who want the same as you.',
          'Set relationship preference',
          () => Nav.push(context, const EditProfile()),
        ),
      ExploreEmptyReason.noLocation => (
          'Distance needs your location',
          'Turn on location to see people near you.',
          'Turn on location',
          () => _turnOnLocation(context),
        ),
      ExploreEmptyReason.noResidence => (
          'Tell us where you live',
          'Add the country you live in to see people who live in other countries.',
          'Add where you live',
          () => Nav.push(context, const EditProfile()),
        ),
      null => switch (filter) {
          ExploreFilter.advancedSearch => (
              'No profiles match right now',
              'Try changing some of your search options.',
              'Adjust search',
              () => Nav.push(context, const AdvancedSearchRoute()),
            ),
          ExploreFilter.online => (
              "Nobody you'd match with is online right now",
              'Check back later, or see everyone in Discover.',
              'Show ${ExploreFilter.discover.label}',
              () => explore.select(ExploreFilter.discover),
            ),
          ExploreFilter.discover => (
              'No profiles match right now',
              'Check back soon as new people join every day.',
              null,
              null,
            ),
          _ => (
              'No profiles match right now',
              'Try a different filter, or check back soon as new people join every day.',
              'Show ${ExploreFilter.discover.label}',
              () => explore.select(ExploreFilter.discover),
            ),
        },
    };

    return RefreshIndicator(
      onRefresh: explore.refresh,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              key: const ValueKey('empty'),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(AppAssets.noLikes, height: 100.r),
                    addHeight(12),
                    Text(
                      title,
                      style: TextStyles.prefText.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    addHeight(6),
                    Text(
                      message,
                      style: TextStyles.prefText.copyWith(
                        fontSize: 13,
                        color: AppColors.hintTextColor,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (action != null && onAction != null) ...[
                      addHeight(16),
                      TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.listTileColor,
                          shape: circularBorder,
                          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
                        ),
                        onPressed: onAction,
                        child: Text(
                          action,
                          style: TextStyles.prefText.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.buttonColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks for the location, saves it the way the home screen does (location,
/// latitude, longitude, geohash, geography) and reloads the list. When it's
/// switched off for good, opens the settings where it can be turned on.
Future<void> _turnOnLocation(BuildContext context) async {
  final explore = context.read<ExploreNotifier>();
  final profile = context.read<EditProfileNotifier>();
  void onError(String msg) {
    if (context.mounted) showSnackbar(msg, context);
  }

  try {
    final position = await LocationService.determinePosition(false);
    if (position == null) return;
    await LocationService().updateUserLocation(position);
    profile.saveUserLocationLocally(position, showSnackbar: onError);
    await explore.refresh();
  } on LocationServicesNotEnabledException catch (e) {
    onError(e.message);
    await Geolocator.openLocationSettings();
  } on LocationPermissionDeniedForeverException catch (e) {
    onError(e.message);
    await Geolocator.openAppSettings();
  } on LocationServiceException catch (e) {
    onError(e.message);
  }
}
