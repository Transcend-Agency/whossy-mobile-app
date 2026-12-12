import 'dart:math' as math;

/// Every distance in the UI is in kilometres, as on the web app (spec: "State
/// and distance" in the Whossy vault). App versions already released read the
/// swipe deck's `distance` as whole miles from 1 to 100, so wherever it's
/// saved (filters/{uid}, users/{uid}) `distance_km` is saved next to it and
/// `distance` keeps holding miles for them.
const kKmPerMile = 1.609344;

/// The swipe deck's distance when none was saved.
const kDefaultDistanceKm = 80;

/// The distance sliders go from 0 to this; 0 shows "Under 1 km" and saves 1.
const kMaxDistanceKm = 300;

double milesToKm(double miles) => miles * kKmPerMile;

/// What older app versions read as `distance`: whole miles from 1 to 100.
int legacyMilesForKm(int km) => (km / kKmPerMile).round().clamp(1, 100);

/// The fields to write for a swipe-deck distance of [km].
Map<String, int> distanceFields(int km) => {
      'distance_km': km,
      'distance': legacyMilesForKm(km),
    };

/// One document's distance in km: `distance_km` when it's a number above 0,
/// else `distance` (miles) converted, else null.
int? distanceKmFromFields(Object? km, Object? miles) {
  if (km is num && km > 0) return km.round();
  if (miles is num && miles > 0) return milesToKm(miles.toDouble()).round();
  return null;
}

/// The swipe deck's distance: filters/{uid} first, then users/{uid}, then
/// [kDefaultDistanceKm].
int readDistanceKm(
  Map<String, dynamic>? filters,
  Map<String, dynamic>? user,
) =>
    distanceKmFromFields(filters?['distance_km'], filters?['distance']) ??
    distanceKmFromFields(user?['distance_km'], user?['distance']) ??
    kDefaultDistanceKm;

/// A distance slider's position (0 to [kMaxDistanceKm]) as the km it saves.
int sliderKm(double value) => math.max(1, value.round());

/// A distance slider's label: "Under 1 km" at 0, otherwise "50 km".
String sliderKmLabel(double value) =>
    value.round() < 1 ? 'Under 1 km' : '${value.round()} km';

/// Advanced Search's Distance, in its row and at the top of its sheet:
/// "Under 1 km" at 0, otherwise "Within 50 km". Same as the web's withinLabel.
String withinLabel(double km) =>
    km < 1 ? 'Under 1 km' : 'Within ${km.round()} km';

/// Where a saved distance puts a slider.
double sliderValueForKm(int km) =>
    km.clamp(0, kMaxDistanceKm).toDouble();

/// How far away someone is, for their profile: "3.2 km".
/// One decimal under 10 km, whole km from 10 up, as on the web.
String formatKm(double km) =>
    km < 10 ? '${km.toStringAsFixed(1)} km' : '${km.round()} km';
