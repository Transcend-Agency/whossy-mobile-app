import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:country_picker/country_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../../../common/components/components.dart';
import '../../../../../../common/utils/residence.dart';
import '../../../../../../common/utils/utils.dart';
import '../../../../../../constants/index.dart';

/// "Where you live": a country from the country list, then one of its states
/// (required when it has any), saved together straight away as their codes.
/// Explore's "Outside my country" and Advanced Search use them, and profiles
/// show them as "Stays in" ("Lagos, Nigeria").
class ResidenceEditTile extends StatelessWidget {
  const ResidenceEditTile({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();
    final ref = FirebaseFirestore.instance.collection('users').doc(uid);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppDivider(),
        Container(
          decoration: const BoxDecoration(color: AppColors.inputBackGround),
          padding: EdgeInsets.symmetric(horizontal: 14.r),
          child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: ref.snapshots(),
            builder: (context, snap) {
              final data = snap.data?.data();
              final country = data?['country_of_residence'] as String?;
              final state = data?['state_of_residence'] as String?;
              return PreferenceTile(
                text: 'Where you live',
                trailing: residenceLabel(country, state) ?? 'Choose',
                showDivider: false,
                onTap: () async {
                  final picked = await pickResidence(context, state: state);
                  if (picked == null) return;
                  try {
                    await ref.update({
                      'country_of_residence': picked.country,
                      'state_of_residence': picked.state,
                    });
                  } catch (_) {
                    if (context.mounted) {
                      showSnackbar("Couldn't save where you live. Please try again.", context);
                    }
                  }
                },
              );
            },
          ),
        ),
        const AppDivider(),
      ],
    );
  }
}

/// Picks a country, then one of its states when it has more than one (a
/// country with exactly one gets it automatically). Null when either picker
/// was closed without choosing, so a country is never saved without its
/// state.
Future<({String country, String? state})?> pickResidence(
  BuildContext context, {
  String? state,
}) async {
  final completer = Completer<Country?>();
  showCountryPicker(
    context: context,
    useSafeArea: true,
    moveAlongWithKeyboard: true,
    showPhoneCode: false,
    countryListTheme: AppTheme().countryListTheme(),
    onSelect: completer.complete,
    onClosed: () {
      if (!completer.isCompleted) completer.complete(null);
    },
  );
  final country = (await completer.future)?.countryCode;
  if (country == null || !context.mounted) return null;

  await loadStates();
  if (statesFor(country).length <= 1) {
    return (country: country, state: onlyStateOf(country));
  }
  if (!context.mounted) return null;
  final picked = await showStateSheet(
    context: context,
    countryCode: country,
    selected: state,
  );
  return picked == null ? null : (country: country, state: picked.code);
}
