import 'dart:developer';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:provider/provider.dart';

import '../../../../../../../../common/components/components.dart';
import '../../../../../../../../common/utils/router/router.gr.dart';
import '../../../../../../../../common/utils/utils.dart';
import '../../../../../../../../constants/index.dart';
import '../../../../data/state/explore_notifier.dart';
import '../../../../data/state/scroll_visibility_notifier.dart';
import '../../../../model/explore_rules.dart';
import '../../../../model/liked_user_profile.dart';
import 'like_icon.dart';
import 'user_details.dart';
import 'user_tags.dart';

class DataGrid extends StatefulWidget {
  final List<LikedUserProfile> tileData;

  const DataGrid({super.key, required this.tileData});

  @override
  State<DataGrid> createState() => _DataGridState();
}

class _DataGridState extends State<DataGrid> {
  final String pageName = 'Explore';
  final List<double> predefinedHeights = [180.h, 220.h, 240.h];

  late ScrollController _scrollController;
  late ScrollVisibilityNotifier _scrollNotifier;

  double _previousOffset = 0;
  DateTime _lastScrollTime = DateTime.now();
  bool _isAppBarHidden = false; // Tracks app bar visibility state

  @override
  void initState() {
    super.initState();
    _scrollNotifier = context.read<ScrollVisibilityNotifier>();
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  void _onScroll() {
    final currentOffset = _scrollController.offset;
    final currentTime = DateTime.now();

    final timeDiff =
        currentTime.difference(_lastScrollTime).inMilliseconds.abs();
    if (timeDiff == 0) return; // Prevent division by zero

    final speed = (currentOffset - _previousOffset) / timeDiff;

    _previousOffset = currentOffset;
    _lastScrollTime = currentTime;

    // If user is scrolling down fast, hide the app bar
    if (speed > 0.5 && !_isAppBarHidden) {
      _isAppBarHidden = true;
      _scrollNotifier.updateVisibility(false);
    }
    // If user scrolls up fast, show the app bar
    else if (speed < -0.5 && _isAppBarHidden) {
      _isAppBarHidden = false;
      _scrollNotifier.updateVisibility(true);
    }

    // Load the next page before the grid runs dry.
    if (_scrollController.position.extentAfter < 400) {
      context.read<ExploreNotifier>().loadMoreProfiles();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int columns = (MediaQuery.sizeOf(context).width ~/ 160.r).toInt();

    final explore = context.watch<ExploreNotifier>();
    final showShared = explore.filter == ExploreFilter.similarInterest;

    // Pull down to load the list again. It doesn't reshuffle by itself while
    // someone is scrolling.
    return RefreshIndicator(
      onRefresh: explore.refresh,
      child: CustomScrollView(
        controller: _scrollController,
        key: const ValueKey('data'),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverMasonryGrid.count(
            crossAxisCount: columns,
            crossAxisSpacing: 7.w,
            childCount: widget.tileData.length,
            itemBuilder: (context, index) => _tile(context, index, columns, showShared, explore),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 16.h),
              child: Center(
                child: explore.loadingMore
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, int index, int columns, bool showShared, ExploreNotifier explore) {
        final item = widget.tileData[index];
        final height = predefinedHeights[index % predefinedHeights.length];
        final shared = showShared ? explore.sharedInterestsOf(item.profile.user.uid) : 0;

        return Hero(
          tag: '${item.profile.user.uid!}$pageName',
          child: GestureDetector(
            onTap: () => Nav.push(
              context,
              MatchingProfilePreview(
                index: 0,
                userProfile: item.profile,
                pageName: pageName,
                isLiked: item.isLiked,
                usePageView: true,
              ),
            ),
            child: Container(
              margin: EdgeInsets.only(bottom: 7.h),
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16.r),
              ),
              height: height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  (item.profile.preferences.profilePics?.isEmpty ?? true)
                      ? offline(size: 24)
                      : CachedNetworkImage(
                          imageUrl: item.profile.preferences.profilePics![0],
                          imageBuilder: (_, imageProvider) {
                            return Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.rectangle,
                                image: DecorationImage(
                                  image: imageProvider,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            );
                          },
                          placeholder: (_, __) =>
                              const ShimmerWidget.rectangular(),
                          errorWidget: (context, url, error) {
                            log('Error loading image: ${error.toString()}');
                            return offline(size: 24);
                          },
                        ),
                  ProfileShade(
                    heightFactor: 0.35,
                    gradient: AppColors.likesAndMatchShade,
                  ),
                  UserTags(userProfile: item.profile),
                  if (item.isLiked) const LikeIcon(),
                  UserDetails(
                    userProfile: item.profile,
                    columnCount: columns,
                    subtitle: shared > 0
                        ? '$shared shared interest${shared == 1 ? '' : 's'}'
                        : null,
                  ),
                ],
              ),
            ),
          ),
        );
  }
}
