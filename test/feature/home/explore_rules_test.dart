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

    test('reads state_code and distance_km, and counts them as options', () {
      final o = AdvancedOptions.fromDoc({'country_code': 'NG', 'state_code': 'LA', 'distance_km': 50});
      expect(o.stateCode, 'LA');
      expect(o.distanceKm, 50);
      expect(o.isEmpty, isFalse);
      expect(o.toDoc(), containsPair('state_code', 'LA'));
      expect(o.toDoc(), containsPair('distance_km', 50));
      expect(AdvancedOptions.fromDoc({'state_code': '  '}).stateCode, isNull);
      expect(AdvancedOptions.fromDoc({'state_code': 'LA'}).stateCode, isNull);
      expect(const AdvancedOptions(distanceKm: 1).isEmpty, isFalse);
      expect(const AdvancedOptions(stateCode: 'LA').isEmpty, isFalse);
      for (final bad in [0, 301, 12.5, '50', null]) {
        expect(AdvancedOptions.fromDoc({'distance_km': bad}).distanceKm, isNull, reason: '$bad');
      }
      expect(AdvancedOptions.fromDoc({'distance_km': 300}).distanceKm, 300);
      expect(AdvancedOptions.fromDoc({'distance_km': 1}).distanceKm, 1);
    });

    test('matches the state they live in', () {
      const o = AdvancedOptions(countryCode: 'NG', stateCode: 'LA');
      final lagos = woman({'country_of_residence': 'NG', 'state_of_residence': 'LA'});
      expect(matches(ExploreFilter.advancedSearch, lagos, advanced: o), isTrue);
      expect(matches(ExploreFilter.advancedSearch, {...lagos, 'state_of_residence': 'OY'}, advanced: o), isFalse);
      expect(matches(ExploreFilter.advancedSearch, woman({'country_of_residence': 'NG'}), advanced: o), isFalse);
    });
  });

  group('Advanced Search with Distance', () {
    // Lagos, and points roughly 10, 30 and 100 km east of it.
    const lat = 6.5244, lng = 3.3792;
    double east(double km) => lng + km / (111.32 * 0.99352);
    final viewer = ExploreContext.fromDocs(
      uid: 'me',
      user: {'gender': 'Male', 'meet': 1, 'latitude': lat, 'longitude': lng},
      filters: null,
      hiddenIds: [],
    );
    const within50 = AdvancedOptions(distanceKm: 50);
    Map<String, dynamic> at(String uid, double km, DateTime created) =>
        woman({'uid': uid, 'latitude': lat, 'longitude': east(km), 'created_at': Timestamp.fromDate(created)});

    test('needs the viewer location', () {
      final noLocation = ExploreContext.fromDocs(uid: 'me', user: {'gender': 'Male'}, filters: null, hiddenIds: []);
      expect(emptyReasonFor(ExploreFilter.advancedSearch, noLocation, advanced: within50), ExploreEmptyReason.noLocation);
      expect(emptyReasonFor(ExploreFilter.advancedSearch, noLocation), isNull);
      expect(emptyReasonFor(ExploreFilter.advancedSearch, viewer, advanced: within50), isNull);
      expect(nearestWithin(noLocation, within50, [at('a', 10, DateTime(2026))]), isEmpty);
    });

    test('keeps people within the distance who match, nearest first', () {
      final people = [
        at('far', 100, DateTime(2026, 5)),
        at('thirty', 30, DateTime(2026, 5)),
        at('ten', 10, DateTime(2026, 1)),
        woman({'uid': 'nowhere'}),
        {...at('notMutual', 5, DateTime(2026, 5)), 'meet': 1},
      ];
      expect(nearestWithin(viewer, within50, people, now: now).map((p) => p['uid']), ['ten', 'thirty']);
    });

    test('newest first at the same distance', () {
      final people = [
        at('older', 10, DateTime(2026, 1)),
        at('newer', 10, DateTime(2026, 3)),
      ];
      expect(nearestWithin(viewer, within50, people, now: now).map((p) => p['uid']), ['newer', 'older']);
    });

    test('applies the other options too', () {
      const o = AdvancedOptions(distanceKm: 50, smoke: 1);
      final people = [
        {...at('smokes', 10, DateTime(2026)), 'smoke': 1},
        {...at('doesNot', 5, DateTime(2026)), 'smoke': 0},
      ];
      expect(nearestWithin(viewer, o, people, now: now).map((p) => p['uid']), ['smokes']);
    });

    test('measures distance the way the web does', () {
      expect(distanceKmBetween(lat, lng, lat, east(30)), closeTo(30, 0.5));
      expect(distanceKmBetween(0, 0, 0, 1), closeTo(111.195, 0.01));
    });
  });
}
