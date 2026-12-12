import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/feature/home/tabs/explore/data/state/advanced_search_notifier.dart';

void main() {
  group('AdvancedSearchNotifier.update', () {
    test('a different country, or none, clears the state', () {
      final n = AdvancedSearchNotifier()
        ..update(countryCode: 'NG')
        ..update(stateCode: 'LA');
      expect(n.options.stateCode, 'LA');

      n.update(countryCode: 'NG');
      expect(n.options.stateCode, 'LA');

      n.update(countryCode: 'KE');
      expect(n.options.stateCode, isNull);

      n
        ..update(stateCode: '30')
        ..update(countryCode: null);
      expect(n.options.countryCode, isNull);
      expect(n.options.stateCode, isNull);
    });

    test('distance can be set and cleared back to Any, and Reset clears it', () {
      final n = AdvancedSearchNotifier()..update(distanceKm: 50);
      expect(n.options.distanceKm, 50);
      n.update(distanceKm: null);
      expect(n.options.distanceKm, isNull);
      n
        ..update(distanceKm: 1, countryCode: 'NG', stateCode: 'LA')
        ..resetAll();
      expect(n.options.isEmpty, isTrue);
    });
  });
}
