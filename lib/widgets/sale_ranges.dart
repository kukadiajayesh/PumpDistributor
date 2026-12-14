import 'package:flutter/material.dart';
import '../models/product_type.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'inputs.dart';

/// Faulty units the selected buyer returned and is still owed, each with a
/// button that adds a like-for-like replacement range to the sale.
class OwedReplacementsPanel extends StatelessWidget {
  const OwedReplacementsPanel({
    super.key,
    required this.state,
    required this.form,
    required this.recipientId,
  });

  final AppState state;
  final SaleForm form;
  final String recipientId;

  @override
  Widget build(BuildContext context) {
    final owed = state.owedTo(recipientId);
    if (owed.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.orange.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.orange.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Faulty units to replace',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.orangeDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            state.waitsForAdminReplacements
                ? 'This dealer returned faulty units. Pass on the replacement '
                      'units Admin sent you, of the same product type, with '
                      'this sale.'
                : 'This buyer returned faulty units. Send the same number '
                      'back, of the same product type, with this sale.',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          for (final o in owed) ...[
            const SizedBox(height: 10),
            _OwedRow(state: state, form: form, owed: o),
          ],
        ],
      ),
    );
  }
}

/// One product type on the owed panel: what is owed, what has arrived from
/// Admin (for a distributor), what is on this sale, and the add button.
class _OwedRow extends StatelessWidget {
  const _OwedRow({required this.state, required this.form, required this.owed});
  final AppState state;
  final SaleForm form;
  final FaultyOwed owed;

  @override
  Widget build(BuildContext context) {
    final o = owed;
    final onForm = state.replacementOnForm(form, o);
    final waits = state.waitsForAdminReplacements;
    final ready = state.replacementsAvailable(o.modelCode);
    final canAdd = onForm < o.owed && onForm < ready;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                o.typeLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                [
                  '${o.owed} owed',
                  if (waits) '$ready ready from Admin',
                  '$onForm added to this sale',
                ].join(' · '),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
              if (waits && ready == 0) ...[
                const SizedBox(height: 2),
                const Text(
                  'Waiting for Admin to send replacements',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.orangeDark,
                  ),
                ),
              ],
            ],
          ),
        ),
        TextButton(
          onPressed: canAdd ? () => state.addReplacementRange(form, o) : null,
          child: Text(
            '+ Replacement range',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: canAdd ? AppColors.forest : AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Every serial range on a sale form, each with its own product type, plus
/// the "add another range" control and the running total.
class SaleRangesEditor extends StatelessWidget {
  const SaleRangesEditor({
    super.key,
    required this.state,
    required this.form,
    this.error = false,
  });

  final AppState state;
  final SaleForm form;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final ranges = state.rangesFor(form);
    final total = state.rangesTotal(form);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, range) in ranges.indexed) ...[
          _RangeCard(
            key: ValueKey(range.id),
            state: state,
            form: form,
            range: range,
            index: i,
            removable: ranges.length > 1 || range.replacement,
            error: error,
          ),
          const SizedBox(height: 10),
        ],
        OutlinePillButton(
          label: '+ Add another range',
          height: 44,
          onPressed: () => state.addRange(form),
        ),
        if (total > 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.pageBackground,
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  ranges.length > 1
                      ? 'Total units in ${ranges.length} ranges'
                      : 'Units in this range',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  '$total',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.forest,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _RangeCard extends StatefulWidget {
  const _RangeCard({
    super.key,
    required this.state,
    required this.form,
    required this.range,
    required this.index,
    required this.removable,
    required this.error,
  });

  final AppState state;
  final SaleForm form;
  final RangeDraft range;
  final int index;
  final bool removable;
  final bool error;

  @override
  State<_RangeCard> createState() => _RangeCardState();
}

class _RangeCardState extends State<_RangeCard> {
  late final TextEditingController _start, _end;

  @override
  void initState() {
    super.initState();
    _start = TextEditingController(text: widget.range.start);
    _end = TextEditingController(text: widget.range.end);
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final range = widget.range;
    final lockedType = range.replacement && (range.replacesModel ?? '') != '';
    final title = range.replacement
        ? 'Replacement for faulty units'
        : 'Range ${widget.index + 1}';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 14),
      decoration: BoxDecoration(
        color: range.replacement
            ? AppColors.orange.withValues(alpha: 0.05)
            : Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(
          color: range.replacement
              ? AppColors.orange.withValues(alpha: 0.35)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: range.replacement
                        ? AppColors.orangeDark
                        : AppColors.textSecondary,
                  ),
                ),
              ),
              if (range.count > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    '${range.count} ${range.count == 1 ? 'unit' : 'units'}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.forest,
                    ),
                  ),
                ),
              if (widget.removable)
                IconButton(
                  tooltip: 'Remove range',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => s.removeRange(widget.form, range.id),
                  icon: const AppIcon(
                    AppIcons.close,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                )
              else
                const SizedBox(height: 40),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Column(
              children: [
                _TypeDropdown(
                  types: s.productTypes,
                  value: range.modelCode,
                  locked: lockedType,
                  error: widget.error && range.modelCode == null,
                  onChanged: (code) =>
                      s.setRangeModel(widget.form, range.id, code),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: PlainField(
                        controller: _start,
                        placeholder: 'From 06260001',
                        mono: true,
                        height: 50,
                        fontSize: 15,
                        error: widget.error,
                        keyboardType: TextInputType.number,
                        onChanged: (v) =>
                            s.setRangeStart(widget.form, range.id, v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PlainField(
                        controller: _end,
                        placeholder: 'To 06260100',
                        mono: true,
                        height: 50,
                        fontSize: 15,
                        error: widget.error,
                        keyboardType: TextInputType.number,
                        onChanged: (v) =>
                            s.setRangeEnd(widget.form, range.id, v),
                      ),
                    ),
                  ],
                ),
                _CountLine(range: range),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Live feedback under the From/To fields: how many units the range holds,
/// or why it does not count yet.
class _CountLine extends StatelessWidget {
  const _CountLine({required this.range});
  final RangeDraft range;

  @override
  Widget build(BuildContext context) {
    final s = int.tryParse(range.start), e = int.tryParse(range.end);
    final String text;
    var color = AppColors.textSecondary;
    if (range.count > 0) {
      text =
          '${range.count} ${range.count == 1 ? 'unit' : 'units'} in this range';
      color = AppColors.forest;
    } else if (range.start.length == 8 &&
        range.end.length == 8 &&
        s != null &&
        e != null &&
        e < s) {
      text = '"To" must not be lower than "From"';
      color = AppColors.red;
    } else if (range.start.isEmpty && range.end.isEmpty) {
      return const SizedBox.shrink();
    } else {
      text = 'Enter both 8-digit serials to see the unit count';
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _TypeDropdown extends StatefulWidget {
  const _TypeDropdown({
    required this.types,
    required this.value,
    required this.locked,
    required this.error,
    required this.onChanged,
  });

  final List<ProductType> types;
  final String? value;
  final bool locked;
  final bool error;
  final ValueChanged<String?> onChanged;

  @override
  State<_TypeDropdown> createState() => _TypeDropdownState();
}

/// A product-type picker the user can type into: the list filters as they
/// type, and tapping an entry selects it.
class _TypeDropdownState extends State<_TypeDropdown> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final types = widget.types;
    final known = types.any((t) => t.code == widget.value);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.sm),
      borderSide: BorderSide(
        color: widget.error
            ? AppColors.red.withValues(alpha: 0.7)
            : AppColors.border,
      ),
    );
    return LayoutBuilder(
      builder: (context, c) => DropdownMenu<String>(
        // Rebuild with the new selection when it changes from outside.
        key: ValueKey('${widget.value}|${types.length}'),
        width: c.maxWidth,
        controller: _controller,
        initialSelection: known ? widget.value : null,
        enabled: !widget.locked,
        enableFilter: true,
        enableSearch: true,
        requestFocusOnTap: true,
        hintText: types.isEmpty
            ? 'No product types yet — Admin adds them'
            : 'Type to search product type',
        textStyle: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
        menuHeight: 280,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: widget.locked
              ? AppColors.pageBackground
              : AppColors.fieldFill,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
          hintStyle: const TextStyle(fontSize: 15, color: Color(0xFFB0B0B0)),
          border: border,
          enabledBorder: border,
          disabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: AppColors.forest),
          ),
        ),
        onSelected: widget.onChanged,
        dropdownMenuEntries: [
          for (final t in types)
            DropdownMenuEntry(value: t.code, label: t.label),
        ],
      ),
    );
  }
}
