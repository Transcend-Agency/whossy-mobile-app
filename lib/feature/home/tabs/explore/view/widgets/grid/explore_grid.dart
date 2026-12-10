import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../../../common/components/components.dart';
import '../../../../../../../provider/provider.dart';
import 'helpers/index.dart';

class ExploreGrid extends StatelessWidget {
  const ExploreGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final explore = context.watch<ExploreNotifier>();
    final Widget child;
    if (explore.loading || !explore.started) {
      child = const LoadingGrid();
    } else if (explore.error != null) {
      child = ErrorGrid(error: explore.error);
    } else if (explore.profiles.isEmpty) {
      child = const EmptyDataGrid();
    } else {
      child = DataGrid(tileData: explore.profiles);
    }
    return AppAnimatedSwitcher(child: child);
  }
}
