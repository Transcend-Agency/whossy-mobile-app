import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:whossy_app/feature/home/edit_profile/data/source/extensions.dart';

import '../../../../../../../../common/styles/text_style.dart';
import '../../../../../../../../common/utils/utils.dart';
import '../../../../../matching/model/user_profile.dart';

class UserDetails extends StatelessWidget {
  final UserProfile userProfile;
  final int columnCount;

  /// A short line under the name, e.g. "3 shared interests".
  final String? subtitle;

  const UserDetails({
    super.key,
    required this.userProfile,
    required this.columnCount,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 10, bottom: 6, right: 10),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          RichText(
            text: TextSpan(
              text: '${userProfile.name}, ',
              style: TextStyles.profileHead.copyWith(
                fontSize: AppUtils.scale(14.sp),
                color: Colors.white,
              ),
              children: [
                if (userProfile.preferences.dateOfBirth != null)
                  TextSpan(
                    text: '${userProfile.preferences.dateOfBirth!.age}',
                    style: TextStyles.profileHead.copyWith(
                      fontSize: AppUtils.scale(12.sp) ?? 16.sp,
                      fontWeight: FontWeight.w400,
                      color: Colors.white,
                    ),
                  ),
                if (userProfile.isOnline)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: greenDot(),
                    ),
                  ),
              ],
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: TextStyles.profileHead.copyWith(
                fontSize: AppUtils.scale(10.sp) ?? 12.sp,
                fontWeight: FontWeight.w400,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }
}
