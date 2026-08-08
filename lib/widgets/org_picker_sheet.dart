import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'inputs.dart';
import 'radio_option_tile.dart';

/// Full-list, searchable picker opened from a transfer screen's "send to"
/// field. Follows `OrgManageSheet`: the scrim, the alignment and the slide
/// belong to `BottomSheetPresence` in the router, and this builds the panel
/// only, so it can still animate out after [AppState.orgPicker] is cleared.
///
/// Tapping a row both applies the pick and closes the sheet — there's no
/// separate confirm step, matching how the demo account chips on sign-in work.
class OrgPickerSheet extends StatefulWidget {
  const OrgPickerSheet({super.key, required this.state});
  final AppState state;

  @override
  State<OrgPickerSheet> createState() => _OrgPickerSheetState();
}

class _OrgPickerSheetState extends State<OrgPickerSheet> {
  late final TextEditingController _query;

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: widget.state.orgPickerQuery);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final target = s.orgPicker;
    if (target == null) return const SizedBox.shrink();

    final isDealer = target == OrgPickerTarget.dealer;
    final noun = isDealer ? 'dealer' : 'distributor';
    final selectedId = isDealer ? s.dtTo : s.tTo;
    final results = s.orgPickerResults;

    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.md),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          // Lifts the sheet clear of the keyboard when the search field has
          // focus.
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.85,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _DragHandle(),
                  const SizedBox(height: 14),
                  Text(
                    isDealer ? 'Select dealer' : 'Select distributor',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SearchField(
                    controller: _query,
                    placeholder: 'Type a $noun name',
                    onChanged: s.setOrgPickerQuery,
                  ),
                  const SizedBox(height: 12),
                  if (results.isEmpty)
                    EmptyState(
                      icon: AppIcons.search,
                      title: 'No matches',
                      body: 'No $noun name matches that search.',
                    )
                  else
                    for (final o in results) ...[
                      RadioOptionTile(
                        title: o.name,
                        subtitle: '${o.place} · ${o.stockCount} in stock',
                        selected: o.id == selectedId,
                        onTap: () => s.pickOrg(o.id),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DragHandle extends StatelessWidget {
  const _DragHandle();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 38,
      height: 4,
      decoration: BoxDecoration(
        color: AppColors.chipGrey,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}
