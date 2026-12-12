import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:whossy_app/common/styles/component_style.dart';

import '../../../../../../common/components/components.dart';
import '../../../../../../common/styles/text_style.dart';
import '../../../../../../common/utils/units.dart';
import '../../../../../../common/utils/utils.dart';
import '../../../../../../constants/index.dart';

/// Advanced Search's Distance starts here the first time it's opened.
const kAdvancedDistanceStartKm = 50;

/// Advanced Search's Distance: a slider from 0 to 300 km. 0 shows
/// "Under 1 km" and saves 1. Pops the km to save, or null for no change.
class DistanceSheet extends StatefulWidget {
  const DistanceSheet({super.key, this.km});

  /// The saved distance, or null while it's "Any".
  final int? km;

  @override
  State<DistanceSheet> createState() => _DistanceSheetState();
}

class _DistanceSheetState extends State<DistanceSheet> {
  late double value;
  late final double store;

  // Opened while "Any": the starting 50 km counts as the choice.
  bool get hasChanged => widget.km == null || value != store;

  @override
  void initState() {
    super.initState();
    value = sliderValueForKm(widget.km ?? kAdvancedDistanceStartKm);
    store = value;
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetScaffold(
      title: 'Distance',
      topPadding: 16,
      onExit: () => Navigator.pop(context, hasChanged ? sliderKm(value) : null),
      exitIcon: hasChanged ? checkIcon() : cancelIcon(),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8.r),
          color: AppColors.inputBackGround,
        ),
        padding: EdgeInsets.symmetric(vertical: 12.h),
        margin: EdgeInsets.symmetric(horizontal: 14.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.r),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('How far away', style: TextStyles.prefText),
                  AppChip(
                    data: withinLabel(value),
                    isSelected: false,
                    outlined: false,
                    padding: EdgeInsets.symmetric(
                      vertical: 4.h,
                      horizontal: 8.w,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: 12.w).copyWith(top: 10.h),
              child: AppSlider(
                useSliderTheme: true,
                range: const RangeValues(0, kMaxDistanceKm + 0.0),
                value: value,
                onChanged: (v) => setState(() => value = v.roundToDouble()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows [DistanceSheet]; the km to save, or null for no change.
Future<int?> showDistanceSheet({
  required BuildContext context,
  int? km,
}) {
  return showModalBottomSheet<int?>(
    clipBehavior: Clip.hardEdge,
    context: context,
    shape: roundedTop,
    builder: (_) => DistanceSheet(km: km),
  );
}
