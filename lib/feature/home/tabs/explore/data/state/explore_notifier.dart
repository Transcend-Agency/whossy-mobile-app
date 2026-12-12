import 'dart:async';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../../edit_profile/model/core_profile.dart';
import '../../../matching/model/user_profile.dart';
import '../../model/explore_rules.dart';
import '../../model/liked_user_profile.dart';
import '../repository/explore_repository.dart';

/// One card in an Explore list.
class ExploreItem {
  final UserProfile profile;

  /// Interests shared with the viewer (shown on Similar interest cards).
  final int sharedInterests;

  const ExploreItem(this.profile, this.sharedInterests);
}

/// Explore's selected filter and the list it shows. Lists load when a filter
/// is picked, on pull to refresh and when the viewer's settings change; they
/// don't reshuffle while someone scrolls.
class ExploreNotifier extends ChangeNotifier {
  final _repository = ExploreRepository();

  CoreProfile? _profileData;
  ExploreFilter _filter = ExploreFilter.discover;
  ExploreList? _list;
  List<ExploreItem> _items = [];
  bool _loading = false;
  bool _loadingMore = false;
  Object? _error;
  int _request = 0;

  Set<String> _likedIds = {};
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _likesSub;
  String? _likesUid;

  ExploreFilter get filter => _filter;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  Object? get error => _error;
  bool get hasMore => _list?.hasMore ?? false;
  ExploreEmptyReason? get emptyReason => _list?.emptyReason;
  bool get started => _list != null || _loading;

  List<LikedUserProfile> get profiles => [
        for (final i in _items)
          LikedUserProfile(
            profile: i.profile,
            isLiked: _likedIds.contains(i.profile.user.uid),
          ),
      ];

  /// Interests [uid] shares with the viewer, for Similar interest cards.
  int sharedInterestsOf(String? uid) {
    for (final i in _items) {
      if (i.profile.user.uid == uid) return i.sharedInterests;
    }
    return 0;
  }

  /// Keeps the viewer's profile; reloads the list if something that changes
  /// who appears was edited (who they want to meet, interests, blocks).
  void saveProfile(CoreProfile? data) {
    final before = _profileData;
    _profileData = data;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (data != null && uid != null && uid != _likesUid) _listenToLikes(uid);
    if (before == null || data == null) {
      // Called from a provider update during build: load after it.
      if (data != null && !started) scheduleMicrotask(refresh);
      return;
    }
    final changed = before.meet != data.meet ||
        before.gender != data.gender ||
        !listEquals(before.interests, data.interests) ||
        !listEquals(before.blockedIds, data.blockedIds);
    if (changed) scheduleMicrotask(refresh);
  }

  Object? _settingsKey;

  /// Reloads the list when a setting that changes who appears is saved: the
  /// age filter, who they want to meet or the Advanced Search options.
  void saveSettings(Object? key) {
    final before = _settingsKey;
    _settingsKey = key;
    if (before != null && before != key && started) scheduleMicrotask(refresh);
  }

  void _listenToLikes(String uid) {
    _likesSub?.cancel();
    _likesUid = uid;
    _likesSub = FirebaseFirestore.instance
        .collection('likes')
        .where('liker_id', isEqualTo: uid)
        .snapshots()
        .listen((snap) {
      _likedIds = {for (final d in snap.docs) d['liked_id'] as String};
      notifyListeners();
    }, onError: (e) => log('Explore likes: $e'));
  }

  void select(ExploreFilter filter) {
    if (_filter == filter && _list != null && _error == null) return;
    _filter = filter;
    refresh();
  }

  /// Loads the selected filter's first page.
  Future<void> refresh() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || _profileData == null) return;
    final request = ++_request;
    _loading = true;
    _error = null;
    _list = null;
    _items = [];
    notifyListeners();
    try {
      final (list, page) = await _repository.start(
        _filter,
        uid: uid,
        hiddenIds: _profileData?.blockedIds ?? const [],
      );
      if (request != _request) return;
      _list = list;
      _items = _toItems(list, page);
    } catch (e, s) {
      log('Explore: $e', stackTrace: s);
      if (request == _request) _error = e;
    } finally {
      if (request == _request) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Loads the next page, if there is one.
  Future<void> loadMoreProfiles() async {
    final list = _list;
    if (list == null || !list.hasMore || _loading || _loadingMore) return;
    final request = _request;
    _loadingMore = true;
    notifyListeners();
    try {
      final page = await _repository.nextPage(list);
      if (request != _request) return;
      _items = [..._items, ..._toItems(list, page)];
    } catch (e, s) {
      log('Explore load more: $e', stackTrace: s);
    } finally {
      if (request == _request) {
        _loadingMore = false;
        notifyListeners();
      }
    }
  }

  List<ExploreItem> _toItems(ExploreList list, List<Map<String, dynamic>> page) => [
        for (final data in page)
          ExploreItem(
            UserProfile.fromJson(data),
            sharedInterestCount(list.ctx.interests, data['interests']),
          ),
      ];

  /// Reset all stored values to their defaults (on sign-out).
  void reset() {
    _likesSub?.cancel();
    _likesSub = null;
    _likesUid = null;
    _likedIds = {};
    _profileData = null;
    _settingsKey = null;
    _filter = ExploreFilter.discover;
    _list = null;
    _items = [];
    _loading = false;
    _loadingMore = false;
    _error = null;
    _request++;
    notifyListeners();
  }

  @override
  void dispose() {
    _likesSub?.cancel();
    super.dispose();
  }
}
