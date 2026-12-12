import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../styles/component_style.dart';
import '../../styles/text_style.dart';
import '../../utils/residence.dart';
import '../../utils/utils.dart';
import '../BottomSheet/app_sheet_scaffold.dart';
import '../TextField/app_text_field.dart';

/// Picks one of a country's states from assets/data/states.json. Picked from
/// the list only (the search box just narrows it), so it's always a real
/// state code. Used at sign-up, in Edit Profile, by the "Where do you live?"
/// prompt and by Advanced Search.
class StateSheet extends StatefulWidget {
  const StateSheet({
    super.key,
    required this.title,
    required this.countryCode,
    this.selected,
  });

  final String title;
  final String countryCode;
  final String? selected;

  @override
  State<StateSheet> createState() => _StateSheetState();
}

class _StateSheetState extends State<StateSheet> {
  final searchController = TextEditingController();
  final searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    searchController.dispose();
    searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = statesFor(widget.countryCode);
    final query = searchController.text.trim().toLowerCase();
    final shown = query.isEmpty
        ? all
        : [
            for (final s in all)
              if (s.name.toLowerCase().contains(query)) s
          ];

    return AppSheetScaffold(
      useBottomInsets: true,
      title: widget.title,
      topPadding: 12,
      bottomPadding: 0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (all.length > 10)
              Padding(
                padding: pagePadding.copyWith(bottom: 8.h),
                child: AppTextField(
                  focusNode: searchFocusNode,
                  textController: searchController,
                  hintText: 'Search',
                  prefixIcon: search(),
                  padding: 13,
                  curvierEdges: true,
                  action: TextInputAction.search,
                ),
              ),
            Flexible(
              child: SafeArea(
                top: false,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final s in shown)
                      ListTile(
                        title: Text(s.name, style: TextStyles.prefText),
                        trailing: s.code == widget.selected
                            ? const Icon(Icons.check)
                            : null,
                        onTap: () => Navigator.of(context).pop(s),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows [StateSheet]; null when it was closed without picking.
Future<StateOption?> showStateSheet({
  required BuildContext context,
  required String countryCode,
  String? selected,
  String title = 'Which state or region?',
}) async {
  await loadStates();
  if (!context.mounted) return null;
  return showModalBottomSheet<StateOption?>(
    isScrollControlled: true,
    clipBehavior: Clip.hardEdge,
    context: context,
    shape: roundedTop,
    builder: (_) => StateSheet(
      title: title,
      countryCode: countryCode,
      selected: selected,
    ),
  );
}
