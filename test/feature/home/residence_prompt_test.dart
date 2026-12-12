import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/common/utils/residence.dart';
import 'package:whossy_app/feature/home/widgets/residence_prompt.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadStates);

  final now = DateTime(2026, 12, 12, 9);
  Map<String, dynamic> user([Map<String, dynamic> extra = const {}]) =>
      {'has_completed_onboarding': true, ...extra};

  group('shouldAskForResidence', () {
    test('asks when the country or its state is missing', () {
      expect(shouldAskForResidence(user(), now: now), isTrue);
      expect(shouldAskForResidence(user({'country_of_residence': 'NG'}), now: now), isTrue);
      expect(
          shouldAskForResidence(user({'country_of_residence': 'NG', 'state_of_residence': 'XX'}), now: now),
          isTrue);
    });

    test('never asks once where they live is complete', () {
      expect(
          shouldAskForResidence(user({'country_of_residence': 'NG', 'state_of_residence': 'LA'}), now: now),
          isFalse);
      expect(shouldAskForResidence(user({'country_of_residence': 'ZZ'}), now: now), isFalse);
    });

    test('only asks people who finished onboarding', () {
      expect(shouldAskForResidence(null, now: now), isFalse);
      expect(shouldAskForResidence({'has_completed_onboarding': false}, now: now), isFalse);
    });

    test('"Later" puts it off until the snooze runs out', () {
      final later = now.add(kResidencePromptSnooze).millisecondsSinceEpoch;
      expect(shouldAskForResidence(user(), snoozedUntil: later, now: now), isFalse);
      expect(
          shouldAskForResidence(user(),
              snoozedUntil: later, now: now.add(kResidencePromptSnooze)),
          isTrue);
      expect(kResidencePromptSnooze, const Duration(days: 3));
      expect(residencePromptSnoozeKey('abc'), 'residence_prompt_snoozed_until_abc');
    });
  });
}
