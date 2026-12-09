import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:country_picker/country_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../../../common/components/components.dart';
import '../../../../../../common/utils/residence.dart';
import '../../../../../../common/utils/utils.dart';
import '../../../../../../constants/index.dart';

/// "Where you live": picked from the country list and saved straight away as
/// its two-letter code. Explore's "Outside my country" and Advanced Search
/// use it, and profiles show it as "Stays in".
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
              final code = snap.data?.data()?['country_of_residence'] as String?;
              return PreferenceTile(
                text: 'Where you live',
                trailing: countryNameForCode(code) ?? 'Choose',
                showDivider: false,
                onTap: () => showCountryPicker(
                  context: context,
                  useSafeArea: true,
                  moveAlongWithKeyboard: true,
                  showPhoneCode: false,
                  countryListTheme: AppTheme().countryListTheme(),
                  onSelect: (c) async {
                    try {
                      await ref.update({'country_of_residence': c.countryCode});
                    } catch (_) {
                      if (context.mounted) {
                        showSnackbar("Couldn't save where you live. Please try again.", context);
                      }
                    }
                  },
                ),
              );
            },
          ),
        ),
        const AppDivider(),
      ],
    );
  }
}
