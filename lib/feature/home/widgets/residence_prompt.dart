import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../common/components/components.dart';
import '../../../common/components/residence_form.dart';
import '../../../common/styles/component_style.dart';
import '../../../common/styles/text_style.dart';
import '../../../common/utils/residence.dart';
import '../../../common/utils/utils.dart';
import '../../../constants/index.dart';

/// "Later" puts the prompt off for this long, on this device.
const kResidencePromptSnooze = Duration(days: 3);

/// Where "Later" is kept (epoch ms it's put off until). The web app keeps the
/// same key in localStorage.
String residencePromptSnoozeKey(String uid) =>
    'residence_prompt_snoozed_until_$uid';

/// Whether to ask someone where they live: they finished onboarding, where
/// they live isn't complete (no country, or no state for a country that has
/// states), and they haven't tapped "Later" in the last few days.
bool shouldAskForResidence(
  Map<String, dynamic>? user, {
  int? snoozedUntil,
  required DateTime now,
}) {
  if (user == null || user['has_completed_onboarding'] != true) return false;
  final country = user['country_of_residence'];
  final state = user['state_of_residence'];
  if (isResidenceComplete(
    country is String ? country : null,
    state is String ? state : null,
  )) {
    return false;
  }
  return snoozedUntil == null || snoozedUntil <= now.millisecondsSinceEpoch;
}

/// Asks the signed-in user where they live when the home screen opens, if
/// [shouldAskForResidence] says so. People who picked a state at sign-up are
/// never asked.
Future<void> maybeAskForResidence(BuildContext context) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;
  final ref = FirebaseFirestore.instance.collection('users').doc(uid);
  final prefs = SharedPreferencesAsync();
  final key = residencePromptSnoozeKey(uid);

  final Map<String, dynamic>? user;
  final int? snoozedUntil;
  try {
    await loadStates();
    user = (await ref.get()).data();
    snoozedUntil = await prefs.getInt(key);
  } catch (_) {
    return;
  }
  if (!shouldAskForResidence(user,
      snoozedUntil: snoozedUntil, now: DateTime.now())) {
    return;
  }
  if (!context.mounted) return;

  final saved = await showModalBottomSheet<bool>(
    isScrollControlled: true,
    clipBehavior: Clip.hardEdge,
    context: context,
    shape: roundedTop,
    builder: (_) => ResidencePrompt(
      country: user?['country_of_residence'] as String?,
      state: user?['state_of_residence'] as String?,
      onSave: (country, state) => ref.update({
        'country_of_residence': country,
        'state_of_residence': state,
      }),
    ),
  );

  // "Later", or closed without saving: ask again in a few days.
  if (saved != true) {
    final until = DateTime.now().add(kResidencePromptSnooze);
    await prefs.setInt(key, until.millisecondsSinceEpoch);
  }
}

/// The prompt itself: [ResidenceForm] in a sheet, with "Later". Pops true once
/// saved.
class ResidencePrompt extends StatelessWidget {
  const ResidencePrompt({
    super.key,
    this.country,
    this.state,
    required this.onSave,
  });

  final String? country;
  final String? state;
  final Future<void> Function(String country, String? state) onSave;

  @override
  Widget build(BuildContext context) {
    final hasCountry = country?.trim().isNotEmpty ?? false;

    return AppSheetScaffold(
      useBottomInsets: true,
      title: 'Where do you live?',
      topPadding: 12,
      onExit: () => Navigator.of(context).pop(false),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: pagePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                hasCountry
                    ? 'Add your state so people near you can find you.'
                    : 'Add where you live so people near you can find you.',
                style: TextStyles.prefText.copyWith(
                  color: AppColors.hintTextColor,
                ),
              ),
              addHeight(16),
              ResidenceForm(
                country: country,
                state: state,
                onSave: onSave,
                onSaved: () => Navigator.of(context).pop(true),
                onLater: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
