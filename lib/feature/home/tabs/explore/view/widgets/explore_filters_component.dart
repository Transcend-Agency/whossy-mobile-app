import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../../../../../common/styles/component_style.dart';
import '../../../../../../common/styles/text_style.dart';
import '../../../../../../common/utils/utils.dart';
import '../../../../../../constants/index.dart';
import '../../../../../../provider/provider.dart';
import '../../../../../../common/utils/router/router.gr.dart';
import '../../model/explore_rules.dart';

/// Explore's filter chips. One is always selected; tapping another switches
/// to it. Same chips, in the same order, as the web app.
class ExploreFiltersComponent extends StatelessWidget {
  const ExploreFiltersComponent({super.key});

  @override
  Widget build(BuildContext context) {
    final selected = context.select<ExploreNotifier, ExploreFilter>((e) => e.filter);
    const filters = ExploreFilter.values;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < filters.length; index++)
            Padding(
              padding: EdgeInsets.only(
                left: index == 0 ? 16.0 : 4.0,
                right: index == filters.length - 1 ? 16.0 : 4.0,
              ),
              child: _chip(context, filters[index], filters[index] == selected),
            ),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, ExploreFilter filter, bool isSelected) {
    final color = isSelected ? Colors.white : AppColors.hintTextColor;
    return ChoiceChip(
      // The app tour points at Advanced Search here.
      key: filter == ExploreFilter.advancedSearch ? GlobalKeys.advancedSearchKey : null,
      padding: const EdgeInsets.all(7),
      label: Text(
        filter.label,
        style: TextStyles.prefText.copyWith(
          color: color,
          fontWeight: FontWeight.w500,
          fontSize: AppUtils.scale(9.5.sp) ?? 12,
        ),
      ),
      avatar: filter == ExploreFilter.advancedSearch
          ? svgIcon(AppAssets.wwSearch, color: color)
          : null,
      selected: isSelected,
      showCheckmark: false,
      backgroundColor: AppColors.listTileColor,
      selectedColor: AppColors.primaryColor,
      shape: chipShape,
      // Advanced Search opens its options; "Show results" there selects it.
      onSelected: (_) => filter == ExploreFilter.advancedSearch
          ? Nav.push(context, const AdvancedSearchRoute())
          : context.read<ExploreNotifier>().select(filter),
    );
  }
}
