import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:country_picker/country_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../common/components/components.dart';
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

/// The prompt itself: the country (prefilled when set) and its state, both
/// picked from lists, with "Save" and "Later". Pops true once saved.
class ResidencePrompt extends StatefulWidget {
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
  State<ResidencePrompt> createState() => _ResidencePromptState();
}

class _ResidencePromptState extends State<ResidencePrompt> {
  final countryController = TextEditingController();
  final stateController = TextEditingController();
  final countryFocusNode = FocusNode();
  final stateFocusNode = FocusNode();
  final formKey = GlobalKey<FormState>();

  String? country;
  String? state;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.country?.trim();
    if (c != null && c.isNotEmpty) {
      country = c;
      // Keep a saved state only if it belongs to the country.
      state = stateName(c, widget.state) != null
          ? widget.state
          : onlyStateOf(c);
    }
    _syncText();
  }

  @override
  void dispose() {
    countryController.dispose();
    stateController.dispose();
    countryFocusNode.dispose();
    stateFocusNode.dispose();
    super.dispose();
  }

  void _syncText() {
    countryController.text = countryNameForCode(country) ?? '';
    stateController.text = stateName(country, state) ?? '';
  }

  bool get _asksForState => statesFor(country).length > 1;

  void pickCountry() => showCountryPicker(
        context: context,
        useSafeArea: true,
        moveAlongWithKeyboard: true,
        showPhoneCode: false,
        countryListTheme: AppTheme().countryListTheme(),
        onSelect: (c) {
          if (c.countryCode == country) return;
          setState(() {
            country = c.countryCode;
            state = onlyStateOf(c.countryCode);
            _syncText();
          });
        },
      );

  Future<void> pickState() async {
    final c = country;
    if (c == null) return;
    final picked =
        await showStateSheet(context: context, countryCode: c, selected: state);
    if (picked == null || !mounted) return;
    setState(() {
      state = picked.code;
      _syncText();
    });
  }

  Future<void> save() async {
    if (!(formKey.currentState?.validate() ?? false)) return;
    setState(() => saving = true);
    try {
      await widget.onSave(country!, state);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      showSnackbar("Couldn't save where you live. Please try again.", context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasCountry = widget.country?.trim().isNotEmpty ?? false;

    return AppSheetScaffold(
      useBottomInsets: true,
      title: 'Where do you live?',
      topPadding: 12,
      onExit: () => Navigator.of(context).pop(false),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: pagePadding,
          child: Form(
            key: formKey,
            child: Column(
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
                Padding(
                  padding: EdgeInsets.only(bottom: 6.h),
                  child: Text('Country', style: TextStyles.fieldHeader),
                ),
                AppTextField(
                  focusNode: countryFocusNode,
                  textController: countryController,
                  hintText: 'Choose the country you live in',
                  readOnly: true,
                  onTap: pickCountry,
                  suffixIcon: GestureDetector(
                    onTap: pickCountry,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: dropDownIcon(),
                    ),
                  ),
                  validation: (_) => country == null
                      ? 'Choose the country you live in'
                      : null,
                ),
                if (_asksForState) ...[
                  addHeight(12),
                  Padding(
                    padding: EdgeInsets.only(bottom: 6.h),
                    child: Text(
                      'Which state or region?',
                      style: TextStyles.fieldHeader,
                    ),
                  ),
                  AppTextField(
                    focusNode: stateFocusNode,
                    textController: stateController,
                    hintText: 'Choose your state or region',
                    readOnly: true,
                    onTap: pickState,
                    suffixIcon: GestureDetector(
                      onTap: pickState,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: dropDownIcon(),
                      ),
                    ),
                    validation: (_) => state == null
                        ? 'Choose your state or region'
                        : null,
                  ),
                ],
                addHeight(20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedAppButton(
                        onPress: saving
                            ? null
                            : () => Navigator.of(context).pop(false),
                        text: 'Later',
                      ),
                    ),
                    addWidth(12),
                    Expanded(
                      child: AppButton(
                        onPress: save,
                        loading: saving,
                        text: 'Save',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
