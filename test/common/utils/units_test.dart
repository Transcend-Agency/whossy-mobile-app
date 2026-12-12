import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/common/utils/units.dart';

// The same cases as the web app's distance tests ("State and distance" in
// the Whossy vault), so both apps read and write the swipe deck's distance
// the same way.
void main() {
  group('writing the swipe deck distance', () {
    test('saves km, and whole miles from 1 to 100 for older versions', () {
      expect(distanceFields(80), {'distance_km': 80, 'distance': 50});
      expect(distanceFields(1), {'distance_km': 1, 'distance': 1});
      expect(distanceFields(300), {'distance_km': 300, 'distance': 100});
      expect(legacyMilesForKm(161), 100);
      expect(legacyMilesForKm(2), 1);
    });
  });

  group('reading the swipe deck distance', () {
    test('uses distance_km when it is above 0', () {
      expect(readDistanceKm({'distance_km': 120, 'distance': 10}, null), 120);
      expect(readDistanceKm({'distance_km': 0, 'distance': 10}, null), 16);
    });

    test('converts older miles, rounded', () {
      expect(readDistanceKm({'distance': 50}, null), 80);
      expect(readDistanceKm({'distance': 100}, null), 161);
      expect(distanceKmFromFields(null, 31), 50);
    });

    test('checks filters first, then the profile, then 80 km', () {
      expect(readDistanceKm({'distance': 50}, {'distance_km': 200}), 80);
      expect(readDistanceKm({}, {'distance_km': 200}), 200);
      expect(readDistanceKm(null, {'distance': 10}), 16);
      expect(readDistanceKm(null, null), kDefaultDistanceKm);
      expect(readDistanceKm({'distance': 'far'}, {'distance': 0}), 80);
    });
  });

  group('distance slider', () {
    test('0 shows "Under 1 km" and saves 1', () {
      expect(sliderKmLabel(0), 'Under 1 km');
      expect(sliderKm(0), 1);
      expect(sliderKmLabel(50.4), '50 km');
      expect(sliderKm(50.4), 50);
      expect(sliderKm(300), 300);
    });

    test("Advanced Search's label: Under 1 km, else Within N km", () {
      expect(withinLabel(0), 'Under 1 km');
      expect(withinLabel(1), 'Within 1 km');
      expect(withinLabel(50), 'Within 50 km');
    });

    test('a saved distance past the end sits at the end', () {
      expect(sliderValueForKm(500), 300);
      expect(sliderValueForKm(80), 80);
    });
  });

  test('profiles show km with one decimal', () {
    expect(formatKm(3.24), '3.2 km');
    expect(formatKm(42.6), '43 km');
    expect(formatKm(152), '152 km');
    expect(milesToKm(50), closeTo(80.47, 0.01));
  });
}
