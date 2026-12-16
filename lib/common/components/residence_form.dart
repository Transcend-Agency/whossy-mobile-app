import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../styles/text_style.dart';
import '../utils/residence.dart';
import '../utils/utils.dart';
import 'components.dart';

/// The country (prefilled when set) and its state, both picked from lists.
/// Both are required to save. With no [onLater] there is no way to put it off.
class ResidenceForm extends StatefulWidget {
  const ResidenceForm({
    super.key,
    this.country,
    this.state,
    required this.onSave,
    required this.onSaved,
    this.onLater,
    this.saveText = 'Save',
  });

  final String? country;
  final String? state;
  final Future<void> Function(String country, String? state) onSave;
  final VoidCallback onSaved;
  final VoidCallback? onLater;
  final String saveText;

  @override
  State<ResidenceForm> createState() => _ResidenceFormState();
}

class _ResidenceFormState extends State<ResidenceForm> {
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
      state =
          stateName(c, widget.state) != null ? widget.state : onlyStateOf(c);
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
      if (mounted) widget.onSaved();
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      showSnackbar("Couldn't save where you live. Please try again.", context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saveButton = AppButton(
      onPress: save,
      loading: saving,
      text: widget.saveText,
    );

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
            validation: (_) =>
                country == null ? 'Choose the country you live in' : null,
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
              validation: (_) =>
                  state == null ? 'Choose your state or region' : null,
            ),
          ],
          addHeight(20),
          if (widget.onLater == null)
            saveButton
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedAppButton(
                    onPress: saving ? null : widget.onLater,
                    text: 'Later',
                  ),
                ),
                addWidth(12),
                Expanded(child: saveButton),
              ],
            ),
        ],
      ),
    );
  }
}
