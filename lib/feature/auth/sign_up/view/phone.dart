import 'package:auto_route/auto_route.dart';
import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:whossy_app/common/components/components.dart';
import 'package:whossy_app/common/styles/component_style.dart';
import 'package:whossy_app/common/utils/router/router.gr.dart';
import 'package:whossy_app/feature/auth/sign_up/data/state/sign_up_notifier.dart';

import '../../../../common/styles/text_style.dart';
import '../../../../common/utils/residence.dart';
import '../../../../common/utils/utils.dart';
import '../../../../constants/index.dart';
import '../data/repository/user_repository.dart';

@RoutePage()
class SignUpPhoneScreen extends StatefulWidget {
  const SignUpPhoneScreen({super.key});

  @override
  State<SignUpPhoneScreen> createState() => _SignUpPhoneScreenState();
}

class _SignUpPhoneScreenState extends State<SignUpPhoneScreen> {
  late SignUpNotifier signUpProvider;
  late UserRepository _userRepository;

  Country? country;
  Country? origin;

  /// The state they live in, a code from [origin]'s states. Null until
  /// picked, and always null for a country without states.
  String? stateCode;
  bool isLoading = false;
  bool _pickedCountry = false;

  String? existingPhoneNumber;
  final _debouncer = Debouncer(milliseconds: 1500);

  // Controllers
  final countryController = TextEditingController();
  final stateController = TextEditingController();
  final phoneController = TextEditingController();

  // Form keys
  final formKey2 = GlobalKey<FormState>();
  final formKey3 = GlobalKey<FormState>();
  final formKey4 = GlobalKey<FormState>();

  // Shake state keys
  final shakeState2 = GlobalKey<ShakeState>();
  final shakeState3 = GlobalKey<ShakeState>();
  final shakeState4 = GlobalKey<ShakeState>();

  // Focus nodes
  final countryFocusNode = FocusNode();
  final stateFocusNode = FocusNode();
  final phoneFocusNode = FocusNode();

  void updateCountry(Country c) {
    setState(() {
      country = c;
      _pickedCountry = true;

      if (existingPhoneNumber == 'Select a country code') {
        existingPhoneNumber = null;
      }
    });
  }

  /// Where they live: picked from the list, saved as its two-letter code.
  /// A new country clears the state; a country with only one is filled in.
  void updateResidence(Country c) {
    if (origin?.countryCode == c.countryCode) return;
    final only = onlyStateOf(c.countryCode);
    setState(() {
      origin = c;
      countryController.text = c.name;
      stateCode = only;
      stateController.text = stateName(c.countryCode, only) ?? '';
    });
    formKey3.currentState?.validate();
  }

  /// Asked whenever the country has more than one state to choose from.
  bool get _asksForState =>
      origin != null && statesFor(origin!.countryCode).length > 1;

  Future<void> pickState() async {
    final country = origin?.countryCode;
    if (country == null) return;
    final picked = await showStateSheet(
      context: context,
      countryCode: country,
      selected: stateCode,
    );
    if (picked == null || !mounted) return;
    setState(() {
      stateCode = picked.code;
      stateController.text = picked.name;
    });
    formKey4.currentState?.validate();
  }

  /// Switches to the country a number is written for, such as `+234…`, and
  /// leaves only the rest of the number in the field. True when it did.
  bool _detectCountry() {
    final match = detectPhoneCountry(
      phoneController.text,
      allowBare: !_pickedCountry,
    );

    if (match == null) return false;

    setState(() {
      country = match.country;
      if (existingPhoneNumber == 'Select a country code') {
        existingPhoneNumber = null;
      }
    });

    // Setting the text runs this listener again on the shortened number.
    phoneController.value = TextEditingValue(
      text: match.nationalNumber,
      selection: TextSelection.collapsed(offset: match.nationalNumber.length),
    );

    return true;
  }

  _onPhoneNumberChanged() async {
    if (_detectCountry()) return;

    String text = phoneController.text.trim();

    if (text.validatePhoneNumberInput()) {
      setState(() {
        isLoading = true;
        existingPhoneNumber = 'Checking ...';
      });

      _debouncer.run(() async {
        final countryCode = '+${country?.phoneCode ?? ''}';
        // Perform the phone number availability check here
        final result =
            await _userRepository.checkPhone(text.formatNumber(countryCode));

        final unique = result['isEmpty'] ?? false;
        final message =
            result['message'] ?? 'Already registered with another account';

        if (mounted) {
          setState(() {
            existingPhoneNumber = unique ? null : message;

            if (existingPhoneNumber == null && country == null) {
              existingPhoneNumber = 'Select a country code';
            }

            isLoading = false;
          });
        }
      });
    }
  }

  void validate() {
    final isPhoneValid = formKey2.currentState?.validate() ?? false;
    final isCountryValid = formKey3.currentState?.validate() ?? false;
    // Hidden when the country has no states to choose from.
    final isStateValid = formKey4.currentState?.validate() ?? true;

    if (isPhoneValid && isCountryValid && isStateValid) {
      setValues();
      return;
    }

    if (!isPhoneValid) shakeState2.currentState?.shake();
    if (!isCountryValid) shakeState3.currentState?.shake();
    if (!isStateValid) shakeState4.currentState?.shake();
  }

  // Save the values to the authentication provider and proceed
  void setValues() {
    final phone =
        phoneController.text.trim().formatNumber('+${country!.phoneCode}');
    signUpProvider.updateAppUser(
      phoneNumber: phone,
      countryOfResidence: origin?.countryCode,
      stateOfResidence: stateCode,
    );

    Nav.push(context, const SignUpGenderRoute());
  }

  @override
  void initState() {
    signUpProvider = context.read<SignUpNotifier>();

    _userRepository = UserRepository();

    // The field shows a flag and dial code, so one has to actually be set:
    // before this, "US" was displayed while nothing was selected and the
    // number was refused with "Select a country code".
    final deviceCountry =
        WidgetsBinding.instance.platformDispatcher.locale.countryCode;
    country = Country.tryParse(deviceCountry ?? '') ?? Country.parse('US');

    phoneController.addListener(_onPhoneNumberChanged);

    super.initState();
  }

  @override
  void dispose() {
    countryController.dispose();
    stateController.dispose();
    phoneController.dispose();

    // Dispose focus nodes
    countryFocusNode.dispose();
    stateFocusNode.dispose();
    phoneFocusNode.dispose();

    // Dispose form keys and shake states if necessary
    formKey2.currentState?.dispose();
    formKey3.currentState?.dispose();

    shakeState2.currentState?.dispose();
    shakeState3.currentState?.dispose();

    super.dispose();
  }

  void showPicker({
    bool showCode = true,
    required void Function(Country) onSelect,
  }) {
    showCountryPicker(
      useSafeArea: true,
      context: context,
      moveAlongWithKeyboard: true,
      showPhoneCode: showCode,
      countryListTheme: AppTheme().countryListTheme(),
      onSelect: onSelect,
    );
  }

  @override
  Widget build(BuildContext context) {
    double? padding = ScreenUtil().screenWidth > 500 ? 5 : 8;

    return AppScaffold(
      back: true,
      padding: pagePadding,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SignupHeaderText(
            title: "Just a few more steps to go!",
            subtitle:
                "Ensure you have access to the phone number entered in order to receive otp code.",
          ),
          Padding(
            padding: EdgeInsets.only(bottom: 6.h),
            child: Text(
              "Phone number",
              style: TextStyles.fieldHeader,
            ),
          ),
          Form(
            key: formKey2,
            child: Shake(
              key: shakeState2,
              child: AppTextField(
                focusNode: phoneFocusNode,
                textController: phoneController,
                hintText:
                    '${country?.phoneCode != null ? '' : '(+1) '}000 000 0000',
                isPhone: true,
                validation: (text) =>
                    text?.trim().validatePhoneNumber(existingPhoneNumber),
                prefixIcon: GestureDetector(
                  onTap: () => showPicker(onSelect: updateCountry),
                  child: Padding(
                    padding: EdgeInsets.only(left: 10.w, right: 3.w),
                    child: SizedBox(
                      height: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppUtils.countryCodeToEmoji(
                                country?.countryCode ?? 'US'),
                            style: const TextStyle(
                              fontSize: 23,
                              fontFamily: null,
                            ),
                          ),
                          addWidth(padding),
                          Text(
                            country?.countryCode ?? 'US',
                            style: TextStyles.hintThemeText,
                          ),
                          addWidth(4),
                          Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: dropDownIcon(size: 14)),
                          const VerticalDivider(
                            indent: 12,
                            endIndent: 12,
                            color: AppColors.hintTextColor,
                          ),
                          country?.phoneCode != null
                              ? Text('(+${country!.phoneCode})',
                                  style: TextStyles.fieldHeader)
                              : const SizedBox.shrink(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          addHeight(12),
          Padding(
            padding: EdgeInsets.only(bottom: 6.h),
            child: Text(
              "Where do you live?",
              style: TextStyles.fieldHeader,
            ),
          ),
          Form(
            key: formKey3,
            child: Shake(
              key: shakeState3,
              child: AppTextField(
                focusNode: countryFocusNode,
                textController: countryController,
                hintText: "Choose the country you live in",
                // Picked from the list only, so it's always a real country.
                readOnly: true,
                onTap: () =>
                    showPicker(showCode: false, onSelect: updateResidence),
                suffixIcon: GestureDetector(
                  onTap: () =>
                      showPicker(showCode: false, onSelect: updateResidence),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: dropDownIcon(),
                  ),
                ),
                onFieldSubmitted: (_) => validate(),
                validation: (_) => origin == null
                    ? 'Choose the country you live in'
                    : null,
              ),
            ),
          ),
          if (_asksForState) ...[
            addHeight(12),
            Padding(
              padding: EdgeInsets.only(bottom: 6.h),
              child: Text(
                "Which state or region?",
                style: TextStyles.fieldHeader,
              ),
            ),
            Form(
              key: formKey4,
              child: Shake(
                key: shakeState4,
                child: AppTextField(
                  focusNode: stateFocusNode,
                  textController: stateController,
                  hintText: "Choose your state or region",
                  // Picked from the list only, so it's always a real state.
                  readOnly: true,
                  onTap: pickState,
                  suffixIcon: GestureDetector(
                    onTap: pickState,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: dropDownIcon(),
                    ),
                  ),
                  onFieldSubmitted: (_) => validate(),
                  validation: (_) => stateCode == null
                      ? 'Choose your state or region'
                      : null,
                ),
              ),
            ),
          ],
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: AppButton(
              onPress: validate,
              text: 'Continue',
            ),
          ),
        ],
      ),
    );
  }
}
