import 'package:auto_route/annotations.dart';
import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:whossy_app/common/components/components.dart';

import '../../../../../common/styles/text_style.dart';
import '../../../../../common/utils/residence.dart';
import '../../../../../common/utils/units.dart';
import '../../../../../common/utils/utils.dart';
import '../../../../../constants/index.dart';
import '../../../../../provider/provider.dart';
import '../../../preferences/view/widgets/_.dart';
import '../model/explore_rules.dart';
import 'widgets/distance_sheet.dart';

typedef _Notifier = AdvancedSearchNotifier;

/// Advanced Search: the same options as the web app, each starting at "Any".
/// Saving shows the results in Explore.
@RoutePage()
class AdvancedSearchScreen extends StatefulWidget {
  const AdvancedSearchScreen({super.key});

  @override
  State<AdvancedSearchScreen> createState() => _AdvancedSearchScreenState();
}

class _AdvancedSearchScreenState extends State<AdvancedSearchScreen> {
  @override
  void initState() {
    super.initState();
    // The options may have been changed on the web app since this app
    // started, so read them again each time the screen opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context
          .read<_Notifier>()
          .getMatchingPreferences(showSnackbar: (m) => showSnackbar(m, context));
    });
  }

  static const _genderLabels = {
    null: 'Same as my profile',
    'Male': 'Men',
    'Female': 'Women',
    'Everyone': 'Everyone',
  };

  @override
  Widget build(BuildContext context) {
    final search = context.watch<_Notifier>();
    // The age section edits the Preferences age filter (one setting in both
    // places), so this screen saves and discards it with its own changes.
    final preferences = context.watch<PreferencesNotifier>();
    final o = search.options;
    final hasChanges = search.hasChanges || preferences.hasChanges;

    Future<void> showResults() async {
      void onError(String msg) => showSnackbar(msg, context);
      await search.saveFilters(showSnackbar: onError);
      await preferences.saveFilters(showSnackbar: onError);
      if (!context.mounted) return;
      context.read<ExploreNotifier>().select(ExploreFilter.advancedSearch);
      Navigator.of(context).pop();
    }

    Future<void> pick<T>(String title, List<(T?, String)> choices, T? current,
        void Function(T?) onPicked) async {
      final picked = await showModalBottomSheet<(T?, String)>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 8.h),
                child: Text(title, style: TextStyles.boldPrefText),
              ),
              for (final c in choices)
                ListTile(
                  title: Text(c.$2),
                  trailing: c.$1 == current ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.of(sheetContext).pop(c),
                ),
            ],
          ),
        ),
      );
      if (picked != null) onPicked(picked.$1);
    }

    List<(int?, String)> anyPlus(List<String> labels) =>
        [(null, 'Any'), for (var i = 0; i < labels.length; i++) (i, labels[i])];

    String label(List<String> labels, int? v) =>
        v == null || v >= labels.length ? 'Any' : labels[v];

    final relLabels = [for (final p in Preference.values) p.name];
    final smokeLabels = [for (final s in Smoke.values) s.name];
    final drinkLabels = [for (final d in Drink.values) d.name];
    final religionLabels = [for (final r in Religion.values) r.name];

    return PopScope(
      canPop: !hasChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await showConfirmationDialog(
          yes: 'Discard',
          no: 'Save',
          headerImage: Image.asset(AppAssets.caution, height: 100),
          context,
          title: 'Unsaved changes',
          content: contentText('Save your search options before leaving?'),
        );
        if (discard == null || !context.mounted) return;
        if (discard) {
          search.resetToStatic();
          if (preferences.hasChanges) preferences.resetToStatic();
          Navigator.of(context).pop();
        } else {
          await showResults();
        }
      },
      child: AppScaffold(
        useScrollView: true,
        appBar: CustomAppBar(
          addBarHeight: 4,
          title: 'Advanced Search',
          action: Padding(
            padding: EdgeInsets.only(right: 10.w),
            child: TextButton(
              onPressed: search.options.isEmpty ? null : search.resetAll,
              child: Text(
                'Reset',
                style: TextStyles.boldPrefText.copyWith(color: AppColors.saveColor),
              ),
            ),
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8.h),
              child: const AgeFilterComponent(standalone: true),
            ),
            const AppDivider(),
            Container(
              color: AppColors.inputBackGround,
              padding: EdgeInsets.symmetric(horizontal: 14.r),
              child: Column(
                children: [
                  PreferenceTile(
                    text: 'Gender',
                    trailing: _genderLabels[o.gender] ?? 'Same as my profile',
                    onTap: () => pick<String>(
                      'Gender',
                      [for (final e in _genderLabels.entries) (e.key, e.value)],
                      o.gender,
                      (v) => search.update(gender: v),
                    ),
                  ),
                  PreferenceTile(
                    text: 'Relationship preference',
                    trailing: label(relLabels, o.relationshipPreference),
                    onTap: () => pick<int>('Relationship preference', anyPlus(relLabels),
                        o.relationshipPreference, (v) => search.update(relationshipPreference: v)),
                  ),
                  PreferenceTile(
                    text: 'Where they live',
                    trailing: countryNameForCode(o.countryCode) ?? 'Any',
                    onClear: o.countryCode == null ? null : () => search.update(countryCode: null),
                    onTap: () => showCountryPicker(
                      context: context,
                      useSafeArea: true,
                      moveAlongWithKeyboard: true,
                      showPhoneCode: false,
                      countryListTheme: AppTheme().countryListTheme(),
                      onSelect: (c) => search.update(countryCode: c.countryCode),
                    ),
                  ),
                  // Only once a country with states is chosen.
                  if (countryHasStates(o.countryCode))
                    PreferenceTile(
                      text: 'State they live in',
                      trailing: stateName(o.countryCode, o.stateCode) ?? 'Any',
                      onClear: o.stateCode == null ? null : () => search.update(stateCode: null),
                      onTap: () async {
                        final picked = await showStateSheet(
                          context: context,
                          countryCode: o.countryCode!,
                          selected: o.stateCode,
                          title: 'State they live in',
                        );
                        if (picked != null) search.update(stateCode: picked.code);
                      },
                    ),
                  PreferenceTile(
                    text: 'Distance',
                    trailing: o.distanceKm == null ? 'Any' : withinLabel(o.distanceKm!.toDouble()),
                    onClear: o.distanceKm == null ? null : () => search.update(distanceKm: null),
                    onTap: () async {
                      final km = await showDistanceSheet(context: context, km: o.distanceKm);
                      if (km != null) search.update(distanceKm: km);
                    },
                  ),
                  PreferenceTile(
                    text: 'Smoking',
                    trailing: label(smokeLabels, o.smoke),
                    onTap: () => pick<int>('Smoking', anyPlus(smokeLabels), o.smoke,
                        (v) => search.update(smoke: v)),
                  ),
                  PreferenceTile(
                    text: 'Drinking',
                    trailing: label(drinkLabels, o.drink),
                    onTap: () => pick<int>('Drinking', anyPlus(drinkLabels), o.drink,
                        (v) => search.update(drink: v)),
                  ),
                  PreferenceTile(
                    text: 'Religion',
                    trailing: label(religionLabels, o.religion),
                    showDivider: false,
                    onTap: () => pick<int>('Religion', anyPlus(religionLabels), o.religion,
                        (v) => search.update(religion: v)),
                  ),
                ],
              ),
            ),
            const AppDivider(),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
              child: Text(
                'Gender here only changes Advanced Search. Everyone shown still wants to meet someone of your gender.',
                style: TextStyles.prefText.copyWith(fontSize: 12, color: AppColors.hintTextColor),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 20.h, 16.w, 20.h),
              child: AppButton(
                onPress: search.saving ? null : showResults,
                text: 'Show results',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
