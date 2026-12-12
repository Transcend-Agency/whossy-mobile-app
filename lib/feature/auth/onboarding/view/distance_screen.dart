import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show RangeValues;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../../../common/components/components.dart';
import '../../../../common/styles/text_style.dart';
import '../../../../common/utils/units.dart';
import '../../../../common/utils/utils.dart';
import '../../../../constants/index.dart';
import '../data/state/onboarding_notifier.dart';

class DistanceScreen extends StatefulWidget {
  final int pageIndex;
  const DistanceScreen({super.key, required this.pageIndex});

  @override
  State<DistanceScreen> createState() => _DistanceScreenState();
}

class _DistanceScreenState extends State<DistanceScreen>
    with AutomaticKeepAliveClientMixin<DistanceScreen> {
  late OnboardingNotifier onboardingProvider;
  final _debouncer = Debouncer(milliseconds: 1000);

  @override
  void initState() {
    super.initState();
    onboardingProvider = context.read<OnboardingNotifier>();

    // The slider starts at a value that is shown as chosen, so store it and
    // count the page as answered; otherwise Continue stays disabled until the
    // slider is moved.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      onboardingProvider
        ..updateUserProfile(distanceKm: sliderKm(distance))
        ..select(widget.pageIndex);
    });
  }

  // In km, from 0 ("Under 1 km", saved as 1) to kMaxDistanceKm.
  double distance = kDefaultDistanceKm.toDouble();
  double outRadius = _outer(kDefaultDistanceKm.toDouble());
  double inRadius = _inner(kDefaultDistanceKm.toDouble());

  static double _outer(double km) => (km / kMaxDistanceKm) * (175 - 100) + 100;
  static double _inner(double km) => (km / kMaxDistanceKm) * (170 - 70) + 70;

  void updateRadii(double external, double internal) {
    setState(() {
      outRadius = external;
      inRadius = internal;
    });
  }

  void onChanged(double newValue) {
    updateRadii(_outer(newValue), _inner(newValue));

    setState(() => distance = newValue);

    _debouncer.run(() =>
        onboardingProvider.updateUserProfile(distanceKm: sliderKm(distance)));

    // Every position saves a distance (0 saves 1 km).
    if (!onboardingProvider.isSelected(widget.pageIndex)) {
      onboardingProvider.select(widget.pageIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OnboardingHeaderText(
          title: "Distance search radius",
          subtitle: AppStrings.distanceSubHeader,
        ),
        const Spacer(flex: 4),
        Stack(
          alignment: Alignment.center,
          children: [
            Ring(
              externalRadius: outRadius,
              internalRadius: inRadius,
            ),
            Container(
              width: 144,
              height: 144,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.listTileColor,
              ),
              child: Center(
                child: Text(
                  sliderKmLabel(distance),
                  style: TextStyles.title.copyWith(fontSize: 24.sp),
                ),
              ),
            ),
          ],
        ),
        const Spacer(flex: 6),
        Padding(
          padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 90.h),
          child: AppSlider(
            range: const RangeValues(0, kMaxDistanceKm + 0.0),
            value: distance,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  @override
  bool get wantKeepAlive => true;
}
