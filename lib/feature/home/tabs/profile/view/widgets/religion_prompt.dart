import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../../../../../common/styles/text_style.dart';
import '../../../../../../common/utils/router/router.gr.dart';
import '../../../../../../common/utils/utils.dart';
import '../../../../../../constants/index.dart';
import '../../../../../../provider/provider.dart';

/// Asks for religion when it's missing. Advanced Search can filter on it,
/// but only people who have filled it in can be found that way. Same prompt
/// as the web profile page.
class ReligionPrompt extends StatelessWidget {
  const ReligionPrompt({super.key});

  @override
  Widget build(BuildContext context) {
    final missing = context.select<EditProfileNotifier, bool>(
      (p) => p.staticProfile != null && p.corePrefs != null && p.corePrefs!.religion == null,
    );
    if (!missing) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.only(top: 10.h),
      child: Material(
        color: AppColors.listTileColor,
        borderRadius: BorderRadius.circular(12.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(12.r),
          onTap: () => Nav.push(context, const EditProfile()),
          child: Padding(
            padding: EdgeInsets.all(14.r),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Add your religion so people who search for it can find you.',
                    style: TextStyles.prefText.copyWith(fontSize: 13),
                  ),
                ),
                addWidth(8),
                Text(
                  'Add',
                  style: TextStyles.boldPrefText.copyWith(color: AppColors.buttonColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
