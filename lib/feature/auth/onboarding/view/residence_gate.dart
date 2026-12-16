import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../common/components/components.dart';
import '../../../../common/components/residence_form.dart';
import '../../../../common/styles/component_style.dart';
import '../../../../common/utils/residence.dart';
import '../../../../common/utils/utils.dart';

/// Whether onboarding has to stop and ask where someone lives. Sign-up asks
/// for the country and state, but an account made before it did can still
/// reach onboarding without them.
bool needsResidence(Map<String, dynamic>? user) {
  final country = user?['country_of_residence'];
  final state = user?['state_of_residence'];
  return !isResidenceComplete(
    country is String ? country : null,
    state is String ? state : null,
  );
}

/// Shows [child] (the onboarding steps) only once the country and state are
/// saved, asking for them first when they're missing. It can't be skipped.
class ResidenceGate extends StatefulWidget {
  const ResidenceGate({super.key, required this.child});

  final Widget child;

  @override
  State<ResidenceGate> createState() => _ResidenceGateState();
}

class _ResidenceGateState extends State<ResidenceGate> {
  final _ref = FirebaseFirestore.instance
      .collection('users')
      .doc(FirebaseAuth.instance.currentUser?.uid);

  bool _checking = true;
  bool _missing = false;
  Map<String, dynamic>? _user;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    Map<String, dynamic>? user;
    try {
      await loadStates();
      user = (await _ref.get()).data();
    } catch (_) {
      // Asking twice is better than letting someone through without it.
    }
    if (!mounted) return;
    setState(() {
      _user = user;
      _missing = needsResidence(user);
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const AppScaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!_missing) return widget.child;

    return ResidenceStep(
      country: _user?['country_of_residence'] as String?,
      state: _user?['state_of_residence'] as String?,
      onSave: (country, state) => _ref.update({
        'country_of_residence': country,
        'state_of_residence': state,
      }),
      onSaved: () => setState(() => _missing = false),
    );
  }
}

/// The screen [ResidenceGate] asks on.
class ResidenceStep extends StatelessWidget {
  const ResidenceStep({
    super.key,
    this.country,
    this.state,
    required this.onSave,
    required this.onSaved,
  });

  final String? country;
  final String? state;
  final Future<void> Function(String country, String? state) onSave;
  final VoidCallback onSaved;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      padding: pagePadding,
      useScrollView: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          addHeight(40),
          const OnboardingHeaderText(
            title: 'Where do you live?',
            subtitle:
                'This helps people near you find you. You can always change this later.',
          ),
          addHeight(24),
          ResidenceForm(
            country: country,
            state: state,
            onSave: onSave,
            onSaved: onSaved,
            saveText: 'Continue',
          ),
        ],
      ),
    );
  }
}
