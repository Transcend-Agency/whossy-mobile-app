import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/feature/home/tabs/explore/model/explore_rules.dart';

// The same cases as the web app's src/utils/exploreFilters.test.ts and
// explorePool.test.ts, so both apps' rules are checked against one list.
void main() {
  final now = DateTime(2026, 6, 15);
  Timestamp bornAged(int age) => Timestamp.fromDate(DateTime(2026 - age, 1, 1));

  // A man who wants to meet women.
  const ctx = ExploreContext(
    uid: 'me',
    gender: 'Male',
    meet: 1,
    interests: ['Art', 'Chess', 'Cooking'],
    preference: 2,
    countryOfResidence: 'NG',
    ageRange: null,
    hiddenIds: [],
  );

  Map<String, dynamic> woman([Map<String, dynamic> extra = const {}]) => {
        'uid': 'w',
        'has_completed_onboarding': true,
        'is_approved': true,
        'gender': 'Female',
        'meet': 0,
        'date_of_birth': bornAged(30),
        ...extra,
      };

  bool matches(ExploreFilter f, Map<String, dynamic> c,
          {ExploreContext viewer = ctx, AdvancedOptions advanced = AdvancedOptions.none}) =>
      matchesFilter(f, viewer, c, advanced: advanced, now: now);

  group('Discover (base pool)', () {
    test('needs onboarding and approval; missing banned/public search are defaults', () {
      expect(matches(ExploreFilter.discover, woman()), isTrue);
      expect(matches(ExploreFilter.discover, woman({'is_approved': false})), isFalse);
      expect(matches(ExploreFilter.discover, woman({'is_approved': null})), isFalse);
      expect(matches(ExploreFilter.discover, woman({'has_completed_onboarding': false})), isFalse);
      expect(matches(ExploreFilter.discover, woman({'is_banned': true})), isFalse);
      expect(matches(ExploreFilter.discover, woman({'user_settings': {'public_search': false}})), isFalse);
    });

    test('keeps a mutual match, drops one-way matches', () {
      expect(matches(ExploreFilter.discover, woman({'meet': 2})), isTrue);
      expect(matches(ExploreFilter.discover, woman({'meet': 1})), isFalse);
      expect(matches(ExploreFilter.discover, woman({'gender': 'Male', 'meet': 2})), isFalse);
      expect(matches(ExploreFilter.discover, woman({'meet': null})), isTrue);
    });

    test('drops the viewer, hidden ids and people who blocked the viewer', () {
      expect(matches(ExploreFilter.discover, woman({'uid': 'me'})), isFalse);
      expect(
          matches(ExploreFilter.discover, woman(),
              viewer: ExploreContext.fromDocs(uid: 'me', user: {'gender': 'Male', 'meet': 1}, filters: null, hiddenIds: ['w'])),
          isFalse);
      expect(matches(ExploreFilter.discover, woman({'blockedIds': ['me']})), isFalse);
    });

    test('applies the age range only when the filter is on', () {
      final withAge = ExploreContext.fromDocs(
        uid: 'me',
        user: {'gender': 'Male', 'meet': 1},
        filters: {'age_range': {'min': 20, 'max': 40}},
        hiddenIds: [],
      );
      final older = woman({'date_of_birth': bornAged(45)});
      expect(matches(ExploreFilter.discover, older), isTrue);
      expect(matches(ExploreFilter.discover, older, viewer: withAge), isFalse);
      expect(matches(ExploreFilter.discover, woman(), viewer: withAge), isTrue);
    });
  });

  group('Similar interest', () {
    test('needs at least one shared interest', () {
      expect(matches(ExploreFilter.similarInterest, woman({'interests': ['Chess']})), isTrue);
      expect(matches(ExploreFilter.similarInterest, woman({'interests': ['Art galleries']})), isFalse);
      expect(matches(ExploreFilter.similarInterest, woman()), isFalse);
    });

    test('works with any number of interests', () {
      final many = [for (var i = 0; i < 150; i++) 'Interest $i', 'Cooking'];
      expect(sharedInterestCount(many, ['Cooking']), 1);
    });

    test('sorts most shared first, keeping newest first on ties', () {
      final a = woman({'uid': 'a', 'interests': ['Art']});
      final b = woman({'uid': 'b', 'interests': ['Art', 'Chess']});
      final c = woman({'uid': 'c', 'interests': ['Chess']});
      expect(sortBySharedInterests(ctx, [a, b, c]).map((p) => p['uid']), ['b', 'a', 'c']);
    });

    test('asks for interests when the viewer has none', () {
      final none = ExploreContext.fromDocs(uid: 'me', user: {'gender': 'Male'}, filters: null, hiddenIds: []);
      expect(emptyReasonFor(ExploreFilter.similarInterest, none), ExploreEmptyReason.noInterests);
    });
  });

  group('Wants the same as you', () {
    test("matches the viewer's relationship preference", () {
      expect(matches(ExploreFilter.sameIntent, woman({'preference': 2})), isTrue);
      expect(matches(ExploreFilter.sameIntent, woman({'preference': 0})), isFalse);
      final none = ExploreContext.fromDocs(uid: 'me', user: {'gender': 'Male'}, filters: null, hiddenIds: []);
      expect(emptyReasonFor(ExploreFilter.sameIntent, none), ExploreEmptyReason.noPreference);
    });
  });

  group('Outside my country', () {
    test("uses where people live and leaves out people who haven't said", () {
      expect(matches(ExploreFilter.outsideMyCountry, woman({'country_of_residence': 'KE'})), isTrue);
      expect(matches(ExploreFilter.outsideMyCountry, woman({'country_of_residence': 'NG'})), isFalse);
      expect(matches(ExploreFilter.outsideMyCountry, woman({'country_of_origin': 'Kenya'})), isFalse);
      final none = ExploreContext.fromDocs(uid: 'me', user: {'gender': 'Male'}, filters: null, hiddenIds: []);
      expect(emptyReasonFor(ExploreFilter.outsideMyCountry, none), ExploreEmptyReason.noResidence);
    });
  });

  test('every filter keeps the Discover rules', () {
    final notMutual = woman({'meet': 1, 'interests': ['Art'], 'preference': 2});
    for (final f in [ExploreFilter.discover, ExploreFilter.similarInterest, ExploreFilter.sameIntent, ExploreFilter.online]) {
      expect(matches(f, notMutual), isFalse, reason: f.label);
    }
  });

  group('Advanced Search', () {
    test('reads the shared fields, falling back to older mobile names', () {
      final old = AdvancedOptions.fromDoc({'meet': 1, 'preference': 2, 'smoke': 4});
      expect(old.gender, 'Female');
      expect(old.relationshipPreference, 2);
      expect(old.smoke, 4);
      expect(AdvancedOptions.fromDoc({'meet': 2}).gender, isNull);
      final shared = AdvancedOptions.fromDoc({'gender': 'Everyone', 'relationship_preference': 0});
      expect(shared.gender, 'Everyone');
      expect(shared.relationshipPreference, 0);
      expect(AdvancedOptions.fromDoc(null).isEmpty, isTrue);
    });

    test('gender can be wider than the profile, but stays mutual', () {
      const everyone = AdvancedOptions(gender: 'Everyone');
      final manWhoWantsMen = woman({'gender': 'Male', 'meet': 0});
      final manWhoWantsWomen = woman({'gender': 'Male', 'meet': 1});
      expect(matches(ExploreFilter.advancedSearch, manWhoWantsMen), isFalse);
      expect(matches(ExploreFilter.advancedSearch, manWhoWantsMen, advanced: everyone), isTrue);
      expect(matches(ExploreFilter.advancedSearch, manWhoWantsWomen, advanced: everyone), isFalse);
    });

    test('applies each option, with 0 counting as a real choice', () {
      const o = AdvancedOptions(relationshipPreference: 0, countryCode: 'KE', smoke: 4, drink: 1, religion: 0);
      final fits = woman({'preference': 0, 'country_of_residence': 'KE', 'smoke': 4, 'drink': 1, 'religion': 0});
      expect(matches(ExploreFilter.advancedSearch, fits, advanced: o), isTrue);
      for (final miss in [
        {'preference': 1},
        {'country_of_residence': 'GH'},
        {'smoke': 0},
        {'drink': 0},
        {'religion': 1},
      ]) {
        expect(matches(ExploreFilter.advancedSearch, {...fits, ...miss}, advanced: o), isFalse, reason: '$miss');
      }
    });
  });
}
