import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

/// What each Explore filter shows. Every filter is the Discover list (the
/// base pool) plus one condition. The web app has the same rules in
/// src/utils/explorePool.ts and src/utils/exploreFilters.ts, so one account
/// sees the same people, in the same order, on both. Spec: "Explore Filter
/// Cleanup" in the Whossy vault.
///
/// The rules read raw profile documents (the map Firestore returns), exactly
/// as the web does, so both apps check the same fields the same way.

/// Explore's filters, in chip order. The labels match the web app.
enum ExploreFilter {
  discover('Discover'),
  similarInterest('Similar interest'),
  online('Online'),
  newMembers('New members'),
  sameIntent('Wants the same as you'),
  outsideMyCountry('Outside my country'),
  advancedSearch('Advanced Search');

  final String label;
  const ExploreFilter(this.label);
}

/// Why a filter can't show anyone until the viewer adds something.
/// [noLocation]: Advanced Search's Distance needs the viewer's location.
enum ExploreEmptyReason { noInterests, noPreference, noResidence, noLocation }

const meetMen = 0;
const meetWomen = 1;
const meetEveryone = 2;

/// The gender a `meet` value asks for, or null for everyone.
String? genderForMeet(int? meet) => switch (meet) {
      meetMen => 'Male',
      meetWomen => 'Female',
      _ => null,
    };

/// The `meet` value that means "wants to meet people of this gender".
int? meetValueForGender(String? gender) => switch (gender) {
      'Male' => meetMen,
      'Female' => meetWomen,
      _ => null,
    };

int? _intOrNull(dynamic v) => v is int ? v : null;

String? _textOrNull(dynamic v) =>
    v is String && v.trim().isNotEmpty ? v.trim() : null;

double? _numOrNull(dynamic v) => v is num ? v.toDouble() : null;

/// Advanced Search's Distance: a whole number of km from 1 to 300, else null.
int? _distanceKmOrNull(dynamic v) {
  if (v is! num || v != v.roundToDouble()) return null;
  final km = v.toInt();
  return km >= 1 && km <= 300 ? km : null;
}

DateTime? _dateOrNull(dynamic v) {
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  return null;
}

/// Everything about the viewer the filters need.
class ExploreContext {
  final String uid;
  final String? gender;
  final int? meet;
  final List<String> interests;
  final int? preference;
  final String? countryOfResidence;

  /// The viewer's own location (users/{uid}.latitude/longitude), if shared.
  final double? latitude;
  final double? longitude;

  /// The Preferences age filter, when it's on: {'min': x, 'max': y}.
  final Map<String, int>? ageRange;
  final List<String> hiddenIds;

  const ExploreContext({
    required this.uid,
    required this.gender,
    required this.meet,
    required this.interests,
    required this.preference,
    required this.countryOfResidence,
    this.latitude,
    this.longitude,
    required this.ageRange,
    required this.hiddenIds,
  });

  bool get hasLocation => latitude != null && longitude != null;

  /// Builds the context from the viewer's own users/{uid} and filters/{uid}.
  factory ExploreContext.fromDocs({
    required String uid,
    required Map<String, dynamic>? user,
    required Map<String, dynamic>? filters,
    required List<String> hiddenIds,
  }) {
    final me = user ?? const {};
    final range = filters?['age_range'];
    Map<String, int>? ageRange;
    if (range is Map && range['min'] is int && range['max'] is int) {
      ageRange = {'min': range['min'] as int, 'max': range['max'] as int};
    }
    return ExploreContext(
      uid: uid,
      gender: _textOrNull(me['gender']),
      meet: _intOrNull(me['meet']),
      interests: (me['interests'] is List)
          ? (me['interests'] as List).whereType<String>().toList()
          : const [],
      preference: _intOrNull(me['preference']),
      countryOfResidence: _textOrNull(me['country_of_residence']),
      latitude: _numOrNull(me['latitude']),
      longitude: _numOrNull(me['longitude']),
      ageRange: ageRange,
      hiddenIds: hiddenIds,
    );
  }

  ExploreContext withMeet(int? meet) => ExploreContext(
        uid: uid,
        gender: gender,
        meet: meet,
        interests: interests,
        preference: preference,
        countryOfResidence: countryOfResidence,
        latitude: latitude,
        longitude: longitude,
        ageRange: ageRange,
        hiddenIds: hiddenIds,
      );
}

/// Advanced Search's own options. null means "Any".
class AdvancedOptions {
  /// "Same as my profile" when null; 'Male', 'Female' or 'Everyone'
  /// otherwise, used by Advanced Search only.
  final String? gender;
  final int? relationshipPreference;

  /// Two-letter country code of where they live.
  final String? countryCode;

  /// The state they live in, a code from [countryCode]'s states. Only set
  /// while a country is.
  final String? stateCode;

  /// How far away they can be, in km from 1 to 300.
  final int? distanceKm;
  final int? smoke;
  final int? drink;
  final int? religion;

  const AdvancedOptions({
    this.gender,
    this.relationshipPreference,
    this.countryCode,
    this.stateCode,
    this.distanceKm,
    this.smoke,
    this.drink,
    this.religion,
  });

  static const none = AdvancedOptions();

  bool get isEmpty =>
      gender == null &&
      relationshipPreference == null &&
      countryCode == null &&
      stateCode == null &&
      distanceKm == null &&
      smoke == null &&
      drink == null &&
      religion == null;

  /// Reads advancedSearchPreferences/{uid}. Older mobile builds saved gender
  /// as `meet` (0 men, 1 women, 2 everyone) and relationship preference as
  /// `preference`; those are read when the shared field is missing. Old
  /// mobile "Everyone" was its default, so it reads as "same as my profile".
  factory AdvancedOptions.fromDoc(Map<String, dynamic>? doc) {
    final d = doc ?? const {};
    String? gender;
    final g = d['gender'];
    if (g == 'Male' || g == 'Female' || g == 'Everyone') {
      gender = g as String;
    } else if (d['meet'] == meetMen) {
      gender = 'Male';
    } else if (d['meet'] == meetWomen) {
      gender = 'Female';
    }
    return AdvancedOptions(
      gender: gender,
      relationshipPreference:
          _intOrNull(d['relationship_preference']) ?? _intOrNull(d['preference']),
      countryCode: _textOrNull(d['country_code']),
      // A state means nothing without its country (same as the web).
      stateCode: _textOrNull(d['country_code']) == null
          ? null
          : _textOrNull(d['state_code']),
      distanceKm: _distanceKmOrNull(d['distance_km']),
      smoke: _intOrNull(d['smoke']),
      drink: _intOrNull(d['drink']),
      religion: _intOrNull(d['religion']),
    );
  }

  /// The fields to write; null clears an option back to "Any".
  Map<String, dynamic> toDoc() => {
        'gender': gender,
        'relationship_preference': relationshipPreference,
        'country_code': countryCode,
        'state_code': stateCode,
        'distance_km': distanceKm,
        'smoke': smoke,
        'drink': drink,
        'religion': religion,
      };
}

/// Birth date of someone turning [age] on [today].
DateTime _turnsAgeOn(DateTime today, int age) =>
    DateTime(today.year - age, today.month, today.day);

bool _inAgeRange(dynamic dateOfBirth, Map<String, int> range, DateTime now) {
  final dob = _dateOrNull(dateOfBirth);
  if (dob == null) return false;
  final bornOnOrBefore = _turnsAgeOn(now, range['min']!);
  final bornAfter = _turnsAgeOn(now, range['max']! + 1);
  return !dob.isAfter(bornOnOrBefore) && dob.isAfter(bornAfter);
}

/// The base pool, the same on every filter:
///  1. Complete and visible: onboarded, approved, not banned, public search
///     not switched off (missing banned/public-search fields are defaults).
///  2. Not blocked either way, and not the viewer.
///  3. The gender the viewer wants to meet.
///  4. Wants to meet the viewer's gender. No `meet` counts as everyone.
///  5. In the viewer's age range, when their age filter is on.
bool inExplorePool(
  ExploreContext viewer,
  Map<String, dynamic> c, {
  DateTime? now,
}) {
  final uid = c['uid'];
  if (uid is! String || uid.isEmpty || uid == viewer.uid) return false;
  if (viewer.hiddenIds.contains(uid)) return false;
  final theirBlocks = c['blockedIds'];
  if (theirBlocks is List && theirBlocks.contains(viewer.uid)) return false;

  if (c['has_completed_onboarding'] != true) return false;
  if (c['is_approved'] != true) return false;
  if (c['is_banned'] == true) return false;
  final settings = c['user_settings'];
  if (settings is Map && settings['public_search'] == false) return false;

  final wanted = genderForMeet(viewer.meet);
  if (wanted != null && c['gender'] != wanted) return false;

  final theirMeet = _intOrNull(c['meet']);
  if (theirMeet != null &&
      theirMeet != meetEveryone &&
      theirMeet != meetValueForGender(viewer.gender)) {
    return false;
  }

  final range = viewer.ageRange;
  if (range != null &&
      !_inAgeRange(c['date_of_birth'], range, now ?? DateTime.now())) {
    return false;
  }
  return true;
}

int sharedInterestCount(List<String> mine, dynamic theirs) {
  if (theirs is! List || mine.isEmpty) return 0;
  final set = mine.toSet();
  return theirs.where(set.contains).length;
}

/// Whether candidate [c] shows under [filter].
bool matchesFilter(
  ExploreFilter filter,
  ExploreContext ctx,
  Map<String, dynamic> c, {
  AdvancedOptions advanced = AdvancedOptions.none,
  DateTime? now,
}) {
  if (filter == ExploreFilter.advancedSearch) {
    final meet = switch (advanced.gender) {
      'Male' => meetMen,
      'Female' => meetWomen,
      'Everyone' => meetEveryone,
      _ => ctx.meet,
    };
    if (!inExplorePool(ctx.withMeet(meet), c, now: now)) return false;
    if (advanced.relationshipPreference != null &&
        c['preference'] != advanced.relationshipPreference) {
      return false;
    }
    if (advanced.countryCode != null &&
        _textOrNull(c['country_of_residence']) != advanced.countryCode) {
      return false;
    }
    if (advanced.stateCode != null &&
        _textOrNull(c['state_of_residence']) != advanced.stateCode) {
      return false;
    }
    if (advanced.smoke != null && c['smoke'] != advanced.smoke) return false;
    if (advanced.drink != null && c['drink'] != advanced.drink) return false;
    if (advanced.religion != null && c['religion'] != advanced.religion) {
      return false;
    }
    return true;
  }

  if (!inExplorePool(ctx, c, now: now)) return false;

  switch (filter) {
    case ExploreFilter.similarInterest:
      return sharedInterestCount(ctx.interests, c['interests']) > 0;
    case ExploreFilter.sameIntent:
      return ctx.preference != null && c['preference'] == ctx.preference;
    case ExploreFilter.outsideMyCountry:
      final theirs = _textOrNull(c['country_of_residence']);
      return ctx.countryOfResidence != null &&
          theirs != null &&
          theirs != ctx.countryOfResidence;
    default:
      return true;
  }
}

/// What the viewer has to add before [filter] can show anyone, if anything.
ExploreEmptyReason? emptyReasonFor(
  ExploreFilter filter,
  ExploreContext ctx, {
  AdvancedOptions advanced = AdvancedOptions.none,
}) {
  if (filter == ExploreFilter.advancedSearch &&
      advanced.distanceKm != null &&
      !ctx.hasLocation) {
    return ExploreEmptyReason.noLocation;
  }
  if (filter == ExploreFilter.similarInterest && ctx.interests.isEmpty) {
    return ExploreEmptyReason.noInterests;
  }
  if (filter == ExploreFilter.sameIntent && ctx.preference == null) {
    return ExploreEmptyReason.noPreference;
  }
  if (filter == ExploreFilter.outsideMyCountry &&
      ctx.countryOfResidence == null) {
    return ExploreEmptyReason.noResidence;
  }
  return null;
}

/// Similar interest: most shared interests first. The input is newest first
/// and the sort is stable, so people with the same count stay newest first.
List<Map<String, dynamic>> sortBySharedInterests(
  ExploreContext ctx,
  List<Map<String, dynamic>> people,
) {
  final indexed = [
    for (var i = 0; i < people.length; i++)
      (i, sharedInterestCount(ctx.interests, people[i]['interests']), people[i])
  ];
  indexed.sort((a, b) {
    final byCount = b.$2.compareTo(a.$2);
    return byCount != 0 ? byCount : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$3];
}

/// Distance in km between two points, the way the web app measures it
/// (geofire-common's distanceBetween: haversine, mean Earth radius).
double distanceKmBetween(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

/// How far candidate [c] is from the viewer, or null when either of them
/// hasn't shared a location.
double? distanceKmTo(ExploreContext ctx, Map<String, dynamic> c) {
  final lat = _numOrNull(c['latitude']);
  final lng = _numOrNull(c['longitude']);
  if (!ctx.hasLocation || lat == null || lng == null) return null;
  return distanceKmBetween(ctx.latitude!, ctx.longitude!, lat, lng);
}

/// Advanced Search with Distance: of [people] (whatever the area query
/// found), those within the distance who match every other option, nearest
/// first, and newest first at the same distance. People with no location
/// never show.
List<Map<String, dynamic>> nearestWithin(
  ExploreContext ctx,
  AdvancedOptions advanced,
  Iterable<Map<String, dynamic>> people, {
  DateTime? now,
}) {
  final maxKm = advanced.distanceKm;
  if (maxKm == null || !ctx.hasLocation) return const [];
  final found = <(Map<String, dynamic>, double, DateTime?)>[];
  final seen = <String>{};
  for (final c in people) {
    final km = distanceKmTo(ctx, c);
    if (km == null || km > maxKm) continue;
    if (!matchesFilter(ExploreFilter.advancedSearch, ctx, c,
        advanced: advanced, now: now)) {
      continue;
    }
    final uid = c['uid'];
    if (uid is! String || !seen.add(uid)) continue;
    found.add((c, km, _dateOrNull(c['created_at'])));
  }
  found.sort((a, b) {
    final byKm = a.$2.compareTo(b.$2);
    if (byKm != 0) return byKm;
    final ta = a.$3?.millisecondsSinceEpoch ?? 0;
    final tb = b.$3?.millisecondsSinceEpoch ?? 0;
    return tb.compareTo(ta);
  });
  return [for (final f in found) f.$1];
}
