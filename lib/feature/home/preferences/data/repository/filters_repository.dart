import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:whossy_app/feature/home/preferences/model/other_preferences.dart';

import '../../model/core_preferences.dart';
import '../../model/filters.dart';

class FiltersRepository {
  final _filtersFirestore = FirebaseFirestore.instance.collection('filters');

  Future<Filters?> fetchFilters() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final filtersSnapshot = await _filtersFirestore.doc(uid).get();

    if (filtersSnapshot.exists) {
      final data = filtersSnapshot.data();

      // log('The data gotten back from filters $data');

      if (data != null) {
        return Filters(
          core: CorePreferences.fromJson(data),
          other: OtherPreferences.fromJson(data),
        );
      }
    }

    return null;
  }

  Future<void> updateFilters(Map<String, dynamic>? data) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    if (data == null) return;
    final batch = FirebaseFirestore.instance.batch()
      ..set(_filtersFirestore.doc(uid), data, SetOptions(merge: true));
    // "I want to meet" is also kept on the profile, which Explore (on both
    // apps) reads, so changing it here changes Discover too.
    if (data.containsKey('meet')) {
      batch.update(
        FirebaseFirestore.instance.collection('users').doc(uid),
        {'meet': data['meet']},
      );
    }
    await batch.commit();
  }
}
