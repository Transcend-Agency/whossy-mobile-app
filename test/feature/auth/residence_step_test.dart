import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/common/utils/residence.dart';
import 'package:whossy_app/feature/auth/onboarding/view/residence_gate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadStates);

  group('needsResidence', () {
    test('when the country or its state is missing', () {
      expect(needsResidence(null), isTrue);
      expect(needsResidence({}), isTrue);
      expect(needsResidence({'country_of_residence': 'NG'}), isTrue);
      expect(
        needsResidence(
            {'country_of_residence': 'NG', 'state_of_residence': 'XX'}),
        isTrue,
      );
    });

    test('not once both are set', () {
      expect(
        needsResidence(
            {'country_of_residence': 'NG', 'state_of_residence': 'LA'}),
        isFalse,
      );
    });
  });

  group('ResidenceStep', () {
    final saved = <(String, String?)>[];
    var done = false;

    Future<void> pump(WidgetTester tester, {String? country, String? state}) {
      saved.clear();
      done = false;
      return tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: ResidenceStep(
              country: country,
              state: state,
              onSave: (c, s) async => saved.add((c, s)),
              onSaved: () => done = true,
            ),
          ),
        ),
      );
    }

    testWidgets('has no way to skip it', (tester) async {
      await pump(tester);
      expect(find.text('Later'), findsNothing);
      expect(find.text('Skip'), findsNothing);
    });

    testWidgets('needs a country', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(saved, isEmpty);
      expect(done, isFalse);
    });

    testWidgets('needs a state when only the country is set', (tester) async {
      await pump(tester, country: 'NG');
      expect(find.text('Which state or region?'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(saved, isEmpty);
      expect(done, isFalse);
    });

    testWidgets('carries on once both are set', (tester) async {
      await pump(tester, country: 'NG', state: 'LA');
      await tester.tap(find.text('Continue'));
      // The button keeps its spinner until the next screen replaces this one.
      await tester.pump();
      expect(saved, [('NG', 'LA')]);
      expect(done, isTrue);
    });
  });
}
