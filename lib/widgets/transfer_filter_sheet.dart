import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'inputs.dart';
import 'radio_option_tile.dart';

/// Filter sheet for the admin "Stock transfers" list — date range,
/// distributor (multi-select), and serial range. Follows `OrgPickerSheet`:
/// the scrim, alignment, and slide belong to `BottomSheetPresence` in the
/// router, this builds the panel only.
///
/// Every field here only edits `AppState`'s transfer-filter *draft* — the
/// list underneath (`AppState.transfersFiltered`) doesn't move until `Done`
/// calls `AppState.applyTransferFilter`.
class TransferFilterSheet extends StatefulWidget {
  const TransferFilterSheet({super.key, required this.state});
  final AppState state;

  @override
  State<TransferFilterSheet> createState() => _TransferFilterSheetState();
}

class _TransferFilterSheetState extends State<TransferFilterSheet> {
  late final TextEditingController _serialStart;
  late final TextEditingController _serialEnd;

  @override
  void initState() {
    super.initState();
    _serialStart = TextEditingController(
      text: widget.state.transferFilterDraftSerialStart,
    );
    _serialEnd = TextEditingController(
      text: widget.state.transferFilterDraftSerialEnd,
    );
  }

  @override
  void dispose() {
    _serialStart.dispose();
    _serialEnd.dispose();
    super.dispose();
  }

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
    final s = widget.state;

    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.md),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          // Lifts the sheet clear of the keyboard while a serial-range field
          // has focus, so the Done button can still be reached.
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight:
                  (MediaQuery.sizeOf(context).height -
                      MediaQuery.viewInsetsOf(context).bottom) *
                  0.85,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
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
                        'Filter transfers',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (s.transferFilterDraftActive)
                        TextButton(
                          onPressed: () {
                            s.clearTransferFilters();
                            _serialStart.clear();
                            _serialEnd.clear();
                          },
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
                          value: s.transferFilterDraftFrom,
                          onTap: () => _pickDate(
                            context: context,
                            initial: s.transferFilterDraftFrom,
                            onPicked: s.setTransferFilterDraftFrom,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DateField(
                          label: 'To',
                          value: s.transferFilterDraftTo,
                          onTap: () => _pickDate(
                            context: context,
                            initial: s.transferFilterDraftTo,
                            onPicked: s.setTransferFilterDraftTo,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const EyebrowLabel('Serial number range'),
                  const SizedBox(height: 9),
                  PlainField(
                    controller: _serialStart,
                    placeholder: 'From 06260001',
                    mono: true,
                    height: 46,
                    fontSize: 15,
                    keyboardType: TextInputType.number,
                    onChanged: s.setTransferFilterDraftSerialStart,
                  ),
                  const SizedBox(height: 8),
                  PlainField(
                    controller: _serialEnd,
                    placeholder: 'To 06260100',
                    mono: true,
                    height: 46,
                    fontSize: 15,
                    keyboardType: TextInputType.number,
                    onChanged: s.setTransferFilterDraftSerialEnd,
                  ),
                  const SizedBox(height: 18),
                  const EyebrowLabel('Distributor'),
                  const SizedBox(height: 9),
                  if (s.distributors.isEmpty)
                    const Text(
                      'No distributors yet.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    )
                  else
                    for (final o in s.distributors) ...[
                      RadioOptionTile(
                        square: true,
                        title: o.name,
                        subtitle: '${o.place} · ${o.stockCount} in stock',
                        selected: s.transferFilterDraftOrgIds.contains(o.id),
                        onTap: () => s.toggleTransferFilterDraftOrg(o.id),
                      ),
                      const SizedBox(height: 8),
                    ],
                  const SizedBox(height: 10),
                  PrimaryPillButton(
                    label: 'Done',
                    onPressed: s.applyTransferFilter,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
