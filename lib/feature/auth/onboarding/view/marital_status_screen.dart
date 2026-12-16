import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../common/components/components.dart';
import '../../../../common/utils/utils.dart';
import '../../../home/preferences/data/source/options.dart';
import '../data/state/onboarding_notifier.dart';

class MaritalStatusScreen extends StatefulWidget {
  final int pageIndex;

  const MaritalStatusScreen({super.key, required this.pageIndex});

  @override
  State<MaritalStatusScreen> createState() => _MaritalStatusScreenState();
}

class _MaritalStatusScreenState extends State<MaritalStatusScreen>
    with AutomaticKeepAliveClientMixin<MaritalStatusScreen> {
  MaritalStatus? _status;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final onboarding = context.read<OnboardingNotifier>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OnboardingHeaderText(
          title: "What's your marital status?",
          subtitle: 'You can always change this later.',
          skip: true,
        ),
        addHeight(24),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: Options.maritalStatusOptions.map((data) {
                return GenericTile<MaritalStatus?>(
                  value: data.value,
                  groupValue: _status,
                  onChanged: (newValue) {
                    setState(() => _status = newValue);
                    onboarding.select(widget.pageIndex);
                    onboarding.updateUserProfile(
                      maritalStatus: newValue?.index,
                    );
                  },
                  title: data.text,
                );
              }).toList(),
            ),
          ),
        ),
        // Room for the Continue button.
        addHeight(80),
      ],
    );
  }
}
