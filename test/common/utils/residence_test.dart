import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/common/utils/residence.dart';

// The same cases as the web app's states helper tests, so both apps read
// assets/data/states.json (web: src/data/states.json) the same way.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadStates);

  group('states', () {
    test('lists a country\'s states by name', () {
      expect(statesFor('NG'), hasLength(37));
      expect(stateName('NG', 'LA'), 'Lagos');
      expect(statesFor('KE'), hasLength(47));
      expect(stateName('KE', '05'), 'Elgeyo-Marakwet');
      final names = [for (final s in statesFor('NG')) s.name];
      expect(names, [...names]..sort());
    });

    test('a code missing from the file has no states', () {
      expect(statesFor('ZZ'), isEmpty);
      expect(countryHasStates('ZZ'), isFalse);
      expect(statesFor(null), isEmpty);
      expect(countryHasStates('NG'), isTrue);
    });

    test('a country with one entry has it picked automatically', () {
      expect(onlyStateOf('VA'), '01');
      expect(onlyStateOf('AQ'), 'AQ');
      expect(onlyStateOf('NG'), isNull);
      expect(onlyStateOf('ZZ'), isNull);
    });

    test('a state code from another country is not a state here', () {
      expect(stateName('KE', 'LA'), isNull);
      expect(stateName('NG', null), isNull);
    });
  });

  group('where you live is complete', () {
    test('needs a country, and one of its states when it has any', () {
      expect(isResidenceComplete(null, null), isFalse);
      expect(isResidenceComplete('', 'LA'), isFalse);
      expect(isResidenceComplete('NG', null), isFalse);
      expect(isResidenceComplete('NG', 'XX'), isFalse);
      expect(isResidenceComplete('NG', 'LA'), isTrue);
      expect(isResidenceComplete('VA', '01'), isTrue);
      expect(isResidenceComplete('ZZ', null), isTrue);
    });
  });

  group('residenceLabel', () {
    test('shows state and country, or the country alone', () {
      expect(residenceLabel('NG', 'LA'), 'Lagos, Nigeria');
      expect(residenceLabel('NG', null), 'Nigeria');
      expect(residenceLabel('NG', 'XX'), 'Nigeria');
      expect(residenceLabel(null, 'LA'), isNull);
    });
  });
}
