import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/common/utils/residence.dart';
import 'package:whossy_app/feature/home/widgets/account_gate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadStates);

  Map<String, dynamic> user([Map<String, dynamic> extra = const {}]) => {
        'has_completed_onboarding': true,
        'photos': ['a', 'b'],
        ...extra,
      };
  const lagos = {'country_of_residence': 'NG', 'state_of_residence': 'LA'};

  test('holds people whose country or state is missing', () {
    for (final where in [
      <String, dynamic>{},
      {'country_of_residence': 'NG'},
      {'country_of_residence': 'NG', 'state_of_residence': 'XX'},
    ]) {
      expect(missingFromAccount(user(where)), MissingFromAccount.residence);
    }
  });

  test('lets people in once where they live is complete', () {
    expect(missingFromAccount(user(lagos)), isNull);
    // A country with no states.
    expect(missingFromAccount(user({'country_of_residence': 'ZZ'})), isNull);
  });

  test('still asks for photos after that', () {
    expect(
      missingFromAccount(user({...lagos, 'photos': ['a']})),
      MissingFromAccount.photos,
    );
  });

  test('leaves people still in onboarding alone', () {
    expect(missingFromAccount({'has_completed_onboarding': false}), isNull);
    // Only part of the profile has loaded.
    expect(missingFromAccount({}), isNull);
  });
}
