import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geoflutterfire2/geoflutterfire2.dart';

import '../../../../../../common/utils/units.dart';
import '../../../../../../constants/index.dart';
import '../../../../../auth/sign_up/model/user_status.dart';
import '../../model/explore_rules.dart';

/// Explore's lists (spec: "Explore Filter Cleanup" in the Whossy vault).
///
/// Profiles are read newest first in batches, using Firestore's automatic
/// single-field index on created_at, and each filter's rules
/// (model/explore_rules.dart) are checked in code. No filter needs a
/// composite index, so no combination of options can fail with a
/// missing-index error. The web app (src/hooks/useProfileFetcher.tsx) reads
/// and checks the same way, with the same batch sizes, so both apps show the
/// same people in the same order.
///
/// Similar interest, Online and Popular in my area sort on something other
/// than sign-up date, so they read their whole candidate list first and page
/// through it here.
const _kPageSize = 24;
const _kScanBatch = 150;
// Most profiles read for one page of a newest-first list.
const _kMaxScanPerPage = 600;
// Most profiles read for a list that has to be sorted as a whole.
const _kMaxFullScan = 3000;
const _kDefaultRadiusMiles = 50;

/// One Explore list being paged through.
class ExploreList {
  final ExploreFilter filter;
  final ExploreContext ctx;
  final AdvancedOptions advanced;
  final ExploreEmptyReason? emptyReason;

  Query<Map<String, dynamic>>? _source;
  DocumentSnapshot? _cursor;
  bool _done = false;
  final List<Map<String, dynamic>> _buffer = [];

  ExploreList._(this.filter, this.ctx, this.advanced, this.emptyReason);

  bool get hasMore => _buffer.isNotEmpty || !_done;
}

class ExploreRepository {
  final _db = FirebaseFirestore.instance;
  final _geo = GeoFlutterFire();

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  /// Starts [filter] for the signed-in viewer [uid]: reads their profile,
  /// age filter and Advanced Search options, then the first page.
  Future<(ExploreList, List<Map<String, dynamic>>)> start(
    ExploreFilter filter, {
    required String uid,
    required List<String> hiddenIds,
  }) async {
    final results = await Future.wait([
      _users.doc(uid).get(),
      _db.collection('filters').doc(uid).get(),
      _db.collection('advancedSearchPreferences').doc(uid).get(),
    ]);
    final me = results[0].data();
    final filters = results[1].data();
    final ctx = ExploreContext.fromDocs(
      uid: uid,
      user: me,
      filters: filters,
      hiddenIds: hiddenIds,
    );
    final advanced = AdvancedOptions.fromDoc(results[2].data());
    final list = ExploreList._(
      filter,
      ctx,
      advanced,
      emptyReasonFor(filter, ctx, advanced: advanced),
    );

    if (list.emptyReason != null) {
      list._done = true;
      return (list, <Map<String, dynamic>>[]);
    }

    // Advanced Search with Distance: everyone in the area, nearest first.
    if (filter == ExploreFilter.advancedSearch && advanced.distanceKm != null) {
      list._buffer.addAll(await _readWithinDistance(list));
      list._done = true;
      return (list, await nextPage(list));
    }

    switch (filter) {
      case ExploreFilter.online:
      case ExploreFilter.popularInMyArea:
      case ExploreFilter.similarInterest:
        list._source = _usersByNewest();
        list._buffer.addAll(await _readWholeList(list, me, filters));
        list._done = true;
      case ExploreFilter.newMembers:
        final cutoff = DateTime.now().subtract(kNewMemberWindow);
        list._source = _users
            .where('created_at', isGreaterThanOrEqualTo: Timestamp.fromDate(cutoff))
            .orderBy('created_at', descending: true);
      default:
        list._source = _usersByNewest();
    }
    return (list, await nextPage(list));
  }

  /// The next page of [list].
  Future<List<Map<String, dynamic>>> nextPage(ExploreList list) async {
    await _scan(list, _kPageSize, _kMaxScanPerPage);
    final take = math.min(_kPageSize, list._buffer.length);
    final page = list._buffer.sublist(0, take);
    list._buffer.removeRange(0, take);
    return page;
  }

  Query<Map<String, dynamic>> _usersByNewest() =>
      _users.orderBy('created_at', descending: true);

  bool _keep(ExploreList list, Map<String, dynamic> c) =>
      matchesFilter(list.filter, list.ctx, c, advanced: list.advanced);

  /// Reads the list's source from its cursor until [wanted] people match, or
  /// it runs out.
  Future<void> _scan(ExploreList list, int wanted, int maxRead) async {
    var read = 0;
    while (!list._done && list._buffer.length < wanted && read < maxRead) {
      var q = list._source!.limit(_kScanBatch);
      if (list._cursor != null) q = q.startAfterDocument(list._cursor!);
      final snap = await q.get();
      read += snap.docs.length;
      for (final d in snap.docs) {
        final data = d.data();
        if (_keep(list, data)) list._buffer.add(data);
      }
      if (snap.docs.isNotEmpty) list._cursor = snap.docs.last;
      if (snap.docs.length < _kScanBatch) list._done = true;
    }
  }

  /// Lists sorted by something other than sign-up date: read them whole.
  Future<List<Map<String, dynamic>>> _readWholeList(
    ExploreList list,
    Map<String, dynamic>? me,
    Map<String, dynamic>? filters,
  ) async {
    switch (list.filter) {
      case ExploreFilter.online:
        // Seen in the last few minutes, most recent first. People who hide
        // their online status have no lastSeen (functions/src/presence.ts).
        final cutoff = DateTime.now()
            .subtract(UserStatus.recencyWindow)
            .millisecondsSinceEpoch;
        final snap = await _users
            .where('status.lastSeen', isGreaterThanOrEqualTo: cutoff)
            .orderBy('status.lastSeen', descending: true)
            .limit(_kMaxFullScan)
            .get();
        return [
          for (final d in snap.docs)
            if (_keep(list, d.data())) d.data()
        ];

      case ExploreFilter.popularInMyArea:
        final lat = me?['latitude'];
        final lng = me?['longitude'];
        if (lat is! num || lng is! num) return [];
        final radius = filters?['distance'] is num && (filters!['distance'] as num) > 0
            ? (filters['distance'] as num).toDouble()
            : (me?['distance'] is num && (me!['distance'] as num) > 0
                ? (me['distance'] as num).toDouble()
                : _kDefaultRadiusMiles.toDouble());
        final center = _geo.point(latitude: lat.toDouble(), longitude: lng.toDouble());
        final docs = await _geo
            .collection(collectionRef: _users)
            .withinAsSingleStreamSubscription(
              center: center,
              radius: milesToKm(radius),
              field: 'geography',
              strictMode: true,
            )
            .first;
        final found = <(Map<String, dynamic>, double)>[];
        for (final d in docs) {
          final data = d.data() as Map<String, dynamic>?;
          if (data == null || !_keep(list, data)) continue;
          final la = data['latitude'];
          final lo = data['longitude'];
          final km = la is num && lo is num
              ? _distanceKm(lat.toDouble(), lng.toDouble(), la.toDouble(), lo.toDouble())
              : double.infinity;
          found.add((data, km));
        }
        found.sort((a, b) {
          final pa = (a.$1['popularity_score_30d'] as num?) ?? 0;
          final pb = (b.$1['popularity_score_30d'] as num?) ?? 0;
          final byScore = pb.compareTo(pa);
          return byScore != 0 ? byScore : a.$2.compareTo(b.$2);
        });
        return [for (final f in found) f.$1];

      default:
        // Similar interest: everyone who shares one, most shared first.
        await _scan(list, 1 << 30, _kMaxFullScan);
        final all = List<Map<String, dynamic>>.of(list._buffer);
        list._buffer.clear();
        return sortBySharedInterests(list.ctx, all);
    }
  }

  /// Everyone within Advanced Search's distance of the viewer who matches its
  /// other options, nearest first (model/explore_rules.dart nearestWithin).
  /// The area query is the geohash one on `geography`; the web runs the same
  /// on its top-level `geohash`.
  Future<List<Map<String, dynamic>>> _readWithinDistance(ExploreList list) async {
    final ctx = list.ctx;
    final docs = await _geo
        .collection(collectionRef: _users)
        .withinAsSingleStreamSubscription(
          center: _geo.point(latitude: ctx.latitude!, longitude: ctx.longitude!),
          radius: list.advanced.distanceKm!.toDouble(),
          field: 'geography',
          strictMode: true,
        )
        .first;
    return nearestWithin(ctx, list.advanced, [
      for (final d in docs)
        if (d.data() case final Map<String, dynamic> data) data,
    ]);
  }

  static double _distanceKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLng = rad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLng / 2) * math.sin(dLng / 2);
    return 2 * r * math.asin(math.sqrt(a));
  }
}
