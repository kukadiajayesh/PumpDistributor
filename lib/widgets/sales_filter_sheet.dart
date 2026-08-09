import 'package:flutter/material.dart';
import '../models/organization.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'inputs.dart';

/// Filter sheet shared by every "sales" list (admin, distributor, dealer).
/// Follows `OrgPickerSheet`/`TransferFilterSheet`: the scrim, alignment, and
/// slide belong to `BottomSheetPresence` in the router, this builds the
/// panel only.
///
/// Which sections show depends on [AppState.orgRole] — a dealer only ever
/// sees their own sales, so there's no dealer/distributor picker for them;
/// a distributor sees just their own dealers, so no distributor picker
/// either.
///
/// Every field here only edits [AppState]'s sales-filter *draft* — the list
/// underneath doesn't move until `Done` calls [AppState.applySalesFilter].
///
/// The distributor and dealer fields each pick at most one org, through the
/// same searchable [OrgPickerSheet] the transfer screens' "send to" field
/// uses, rather than an inline multi-select list — see
/// `AppState.openSalesFilterDistributorPicker` / `...DealerPicker`.
class SalesFilterSheet extends StatelessWidget {
  const SalesFilterSheet({super.key, required this.state});
  final AppState state;

  Future<void> _pickDate({
    required BuildContext context,
    required DateTime? initial,
    required ValueChanged<DateTime?> onPicked,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: AppColors.forest,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) onPicked(picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = state;
    final role = s.orgRole;
    final showDealers = role != OrgRole.dealer;
    final showDistributors = role == OrgRole.admin;

    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.md),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          // The list can grow past the sheet's max height (long date pickers
          // plus both org fields), so only the fields scroll — Done stays
          // reachable at a fixed spot rather than sliding off with them.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SheetDragHandle(),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Filter sales',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (s.salesFilterDraftActive)
                            TextButton(
                              onPressed: s.clearSalesFilters,
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Clear filters',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const EyebrowLabel('Date range'),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Expanded(
                            child: DateField(
                              label: 'From',
                              value: s.salesFilterDraftFrom,
                              onTap: () => _pickDate(
                                context: context,
                                initial: s.salesFilterDraftFrom,
                                onPicked: s.setSalesFilterDraftFrom,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DateField(
                              label: 'To',
                              value: s.salesFilterDraftTo,
                              onTap: () => _pickDate(
                                context: context,
                                initial: s.salesFilterDraftTo,
                                onPicked: s.setSalesFilterDraftTo,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (showDistributors) ...[
                        const SizedBox(height: 18),
                        const EyebrowLabel('Distributor'),
                        const SizedBox(height: 9),
                        PickerField(
                          placeholder: 'Any distributor',
                          title: s.salesFilterDistributorOrg?.name,
                          subtitle: s.salesFilterDistributorOrg?.place,
                          onTap: s.openSalesFilterDistributorPicker,
                          onClear: () => s.setSalesFilterDraftDistributor(null),
                        ),
                      ],
                      if (showDealers) ...[
                        const SizedBox(height: 18),
                        const EyebrowLabel('Dealer'),
                        const SizedBox(height: 9),
                        PickerField(
                          placeholder: 'Any dealer',
                          title: s.salesFilterDealerOrg?.name,
                          subtitle: s.salesFilterDealerOrg?.place,
                          onTap: s.openSalesFilterDealerPicker,
                          onClear: () => s.setSalesFilterDraftDealer(null),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: PrimaryPillButton(
                  label: 'Done',
                  onPressed: s.applySalesFilter,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
