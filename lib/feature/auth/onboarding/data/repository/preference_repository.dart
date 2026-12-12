import 'dart:async';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:whossy_app/common/utils/utils.dart';

import '../../model/preferences.dart';

class PreferenceRepository {
  final _prefFirestore = FirebaseFirestore.instance.collection('users');
  final _filtersFirestore = FirebaseFirestore.instance.collection('filters');

  final _deletePicQueue =
      FirebaseFirestore.instance.collection('deletePicQueue');

  Future<void> uploadFilters({required Map<String, dynamic> data}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    try {
      // Check if the map contains 'meet' and 'distance' keys

      if (data.containsKeys(['meet', 'distance'])) {
        final filtersData = {
          'meet': data['meet'],
          'distance': data['distance'],
          'distance_km': data['distance_km'],
          'outreach': true,
          'has_bio': false,
          // No age_range: the age filter starts off. It used to be set to
          // 20-40 here, which hid everyone else from new accounts without
          // them ever choosing it.
          'similar_interest': false,
        };

        // Update the 'filters' collection
        await _filtersFirestore
            .doc(uid)
            .set(filtersData, SetOptions(merge: true))
            .timeout(
              const Duration(seconds: 5),
              onTimeout: () => throw TimeoutException(
                  'The filters update operation timed out'),
            );
      }
    } on TimeoutException catch (e) {
      log("Timeout: ${e.message}");
    } catch (e) {
      rethrow;
    }
  }

  Future<Preferences?> getPreferences() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    final docSnapshot = await _prefFirestore.doc(uid).get();

    if (docSnapshot.exists) {
      final data = docSnapshot.data();

      if (data != null) return Preferences.fromJson(data);
    }

    return null;
  }

  Future<void> addDeletePicQueue() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return; // Ensure uid is not null

    final docRef = _deletePicQueue.doc(uid);
    final batch = FirebaseFirestore.instance.batch();

    batch.delete(docRef);
    batch.set(docRef, {"uid": uid});

    try {
      await batch.commit().timeout(
            const Duration(seconds: 5),
            onTimeout: () => throw TimeoutException('The operation timed out'),
          );
    } on TimeoutException catch (e) {
      log("Timeout: ${e.message}");
    } catch (e) {
      rethrow;
    }
  }
}
