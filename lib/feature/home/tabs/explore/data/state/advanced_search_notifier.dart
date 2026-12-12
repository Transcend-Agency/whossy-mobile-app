import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../../../../constants/index.dart';
import '../../model/explore_rules.dart';

/// Advanced Search's options (spec: "Explore Filter Cleanup" in the Whossy
/// vault). The same options as the web app, saved once in
/// advancedSearchPreferences/{uid} under the same field names, so a change on
/// one app shows on the other. Every option starts at "Any" (null).
class AdvancedSearchNotifier extends ChangeNotifier {
  /// Field names older versions used for the same options, or for options
  /// that were dropped. Saving clears them, so nothing stale is read back.
  static const _legacyFields = [
    'meet', 'preference', 'country', 'zodiac', 'education', 'love_language',
    'family_goal', 'communication_style', 'workout', 'pets', 'dietary',
    'marital_status', 'height_range', 'weight_range', 'city',
    'similar_interest', 'has_bio', 'interests', 'age_range',
  ];

  AdvancedOptions _saved = AdvancedOptions.none;
  AdvancedOptions _draft = AdvancedOptions.none;
  bool _saving = false;

  /// The options as saved; Explore reloads when these change.
  AdvancedOptions get staticOptions => _saved;
  AdvancedOptions get options => _draft;
  bool get saving => _saving;
  bool get hasChanges => !_same(_saved, _draft);

  static bool _same(AdvancedOptions a, AdvancedOptions b) =>
      mapEquals(a.toDoc(), b.toDoc());

  DocumentReference<Map<String, dynamic>>? get _ref {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('advancedSearchPreferences')
        .doc(uid);
  }

  Future<void> getMatchingPreferences({
    required void Function(String) showSnackbar,
  }) async {
    try {
      final snap = await _ref?.get();
      _saved = AdvancedOptions.fromDoc(snap?.data());
      _draft = _saved;
    } catch (e) {
      log('Advanced Search: $e');
      showSnackbar(AppStrings.errorUnknown);
    } finally {
      notifyListeners();
    }
  }

  /// Changes one option in the draft; null sets it back to "Any".
  void update({
    Object? gender = _keep,
    Object? relationshipPreference = _keep,
    Object? countryCode = _keep,
    Object? stateCode = _keep,
    Object? distanceKm = _keep,
    Object? smoke = _keep,
    Object? drink = _keep,
    Object? religion = _keep,
  }) {
    T? pick<T>(Object? v, T? current) => identical(v, _keep) ? current : v as T?;
    final country = pick<String>(countryCode, _draft.countryCode);
    // The state belongs to the country: a different country, or none,
    // clears it.
    final state = country == _draft.countryCode
        ? pick<String>(stateCode, _draft.stateCode)
        : null;
    _draft = AdvancedOptions(
      gender: pick<String>(gender, _draft.gender),
      relationshipPreference: pick<int>(relationshipPreference, _draft.relationshipPreference),
      countryCode: country,
      stateCode: state,
      distanceKm: pick<int>(distanceKm, _draft.distanceKm),
      smoke: pick<int>(smoke, _draft.smoke),
      drink: pick<int>(drink, _draft.drink),
      religion: pick<int>(religion, _draft.religion),
    );
    notifyListeners();
  }

  /// Every option back to "Any" (saved with [saveFilters]).
  void resetAll() {
    _draft = AdvancedOptions.none;
    notifyListeners();
  }

  Future<void> saveFilters({
    required void Function(String) showSnackbar,
  }) async {
    final ref = _ref;
    if (ref == null || !hasChanges) return;
    _saving = true;
    notifyListeners();
    try {
      await ref.set({
        for (final f in _legacyFields) f: FieldValue.delete(),
        ..._draft.toDoc(),
      }, SetOptions(merge: true));
      _saved = _draft;
    } on FirebaseException catch (e) {
      handleFirebaseError(e, showSnackbar);
    } catch (e) {
      log('Advanced Search save: $e');
      showSnackbar(AppStrings.errorUnknown);
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  /// Drops unsaved changes.
  void resetToStatic() {
    _draft = _saved;
    notifyListeners();
  }

  /// Back to defaults (on sign-out).
  void reset() {
    _saved = AdvancedOptions.none;
    _draft = AdvancedOptions.none;
    _saving = false;
    notifyListeners();
  }
}

const _keep = Object();
