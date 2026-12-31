import 'package:flutter/material.dart';
import '../models/product_type.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'inputs.dart';

/// Faulty units the selected buyer returned and is still owed, each with a
/// place for its like-for-like replacements: serial boxes for Admin, and a
/// pick list of the units Admin sent for a distributor.
class OwedReplacementsPanel extends StatelessWidget {
  const OwedReplacementsPanel({
    super.key,
    required this.state,
    required this.form,
    required this.recipientId,
    this.error = false,
  });

  final AppState state;
  final SaleForm form;
  final String recipientId;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final owed = state.owedTo(recipientId);
    if (owed.isEmpty) return const SizedBox.shrink();
    final total = state.replacementsTotal(form);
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
                ? 'This dealer returned faulty units. Pick from the '
                      'replacement units Admin sent you. You can send some now '
                      'and the rest later.'
                : 'This buyer returned faulty units. Send back units of the '
                      'same product type. You can send some now and the rest '
                      'later.',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          for (final o in owed) ...[
            const SizedBox(height: 10),
            _OwedHeader(state: state, form: form, owed: o),
            if (state.waitsForAdminReplacements)
              _ReplacementPicker(state: state, form: form, owed: o)
            else
              _ReplacementBoxes(
                key: ValueKey('$recipientId|${o.modelCode ?? ''}'),
                state: state,
                form: form,
                owed: o,
                error: error,
              ),
          ],
          if (total > 0) ...[
            const SizedBox(height: 12),
            _TotalRow(
              label: total == 1
                  ? 'Replacement in this sale'
                  : 'Replacements in this sale',
              total: total,
              background: Colors.white,
            ),
          ],
        ],
      ),
    );
  }
}

/// A labelled unit count closing off a section of the sale form.
class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.total,
    required this.background,
  });
  final String label;
  final int total;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(AppRadii.sm),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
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
  );
}

/// One product type on the owed panel: what is owed, what has arrived from
/// Admin (for a distributor), and how many are on this sale.
class _OwedHeader extends StatelessWidget {
  const _OwedHeader({
    required this.state,
    required this.form,
    required this.owed,
  });
  final AppState state;
  final SaleForm form;
  final FaultyOwed owed;

  @override
  Widget build(BuildContext context) {
    final onForm = state.replacementOnForm(form, owed);
    final waits = state.waitsForAdminReplacements;
    final ready = state.replacementsAvailable(owed.modelCode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          owed.typeLabel,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          [
            '${owed.owed} owed',
            if (waits) '$ready ready from Admin',
            if (onForm > 0) '$onForm in this sale',
          ].join(' · '),
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// A distributor's replacements for one product type: the serials Admin sent
/// that are still in stock, tapped to pick. Nothing is typed.
class _ReplacementPicker extends StatefulWidget {
  const _ReplacementPicker({
    required this.state,
    required this.form,
    required this.owed,
  });
  final AppState state;
  final SaleForm form;
  final FaultyOwed owed;

  @override
  State<_ReplacementPicker> createState() => _ReplacementPickerState();
}

class _ReplacementPickerState extends State<_ReplacementPicker> {
  /// How many serials show before "Show all".
  static const _shown = 12;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final form = widget.form;
    final o = widget.owed;
    final limit = state.replacementLimit(o);
    final units = state.replacementChoices(o);
    final picked = {for (final r in state.replacementSerials(form, o)) r.start};
    if (units.isEmpty || (limit == 0 && picked.isEmpty)) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          limit == 0
              ? 'Waiting for Admin to send replacements'
              : state.replacementUnits == null
              ? 'The units Admin sent have not loaded yet'
              : 'None of the units Admin sent are in your stock any more',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.orangeDark,
          ),
        ),
      );
    }
    final conflicts = {
      for (final serial in picked) ?state.replacementConflict(form, serial),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            // Picked ones always show, even past the first few.
            for (final (i, u) in units.indexed)
              if (_all || i < _shown || picked.contains(u.serial))
                _chip(u, picked, limit),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          limit == 0
              ? 'Admin has no more ready for this type. Tap a picked serial to '
                    'take it off.'
              : limit == 1
              ? 'Tap the serial to send.'
              : 'Tap the serials to send, up to $limit.',
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        for (final conflict in conflicts) ...[
          const SizedBox(height: 6),
          Text(
            conflict,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.red,
            ),
          ),
        ],
        if (units.length > _shown)
          TextButton(
            onPressed: () => setState(() => _all = !_all),
            child: Text(
              _all ? 'Show fewer' : 'Show all ${units.length} serials',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.gold,
              ),
            ),
          ),
      ],
    );
  }

  /// Filled in while picked; faded once no more can go.
  Widget _chip(ReplacementUnit unit, Set<String> picked, int limit) {
    final on = picked.contains(unit.serial);
    final canTap = on || limit == 1 || picked.length < limit;
    return Semantics(
      button: true,
      selected: on,
      enabled: canTap,
      child: SerialChip(
        text: unit.serial,
        onTap: canTap
            ? () => widget.state.toggleReplacementUnit(
                widget.form,
                widget.owed,
                unit,
              )
            : null,
        background: on ? AppColors.forest : Colors.white,
        foreground: on
            ? Colors.white
            : canTap
            ? AppColors.textPrimary
            : AppColors.textSecondary,
        borderColor: on ? AppColors.forest : const Color(0xFFE7E5EB),
      ),
    );
  }
}

/// Admin's replacements for one product type: a box per serial.
class _ReplacementBoxes extends StatefulWidget {
  const _ReplacementBoxes({
    super.key,
    required this.state,
    required this.form,
    required this.owed,
    required this.error,
  });
  final AppState state;
  final SaleForm form;
  final FaultyOwed owed;
  final bool error;

  @override
  State<_ReplacementBoxes> createState() => _ReplacementBoxesState();
}

class _ReplacementBoxesState extends State<_ReplacementBoxes> {
  /// One per box, empty ones included; only the filled ones reach the sale.
  /// Starts with a single box, and "Add another unit" adds the rest.
  final _boxes = <TextEditingController>[];
  String? _model;

  @override
  void initState() {
    super.initState();
    final rows = widget.state.replacementSerials(widget.form, widget.owed);
    _model = rows.firstOrNull?.modelCode;
    for (final r in rows) {
      _boxes.add(TextEditingController(text: r.start));
    }
    final limit = widget.state.replacementLimit(widget.owed);
    if (_boxes.isEmpty && limit > 0) _boxes.add(TextEditingController());
  }

  @override
  void didUpdateWidget(_ReplacementBoxes old) {
    super.didUpdateWidget(old);
    // Fewer units can go than before: drop spare empty boxes, never a serial.
    final limit = widget.state.replacementLimit(widget.owed);
    while (_boxes.length > limit && _boxes.last.text.isEmpty) {
      _boxes.removeLast().dispose();
    }
  }

  @override
  void dispose() {
    for (final c in _boxes) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() => widget.state.setReplacementSerials(
    widget.form,
    widget.owed,
    _boxes.map((c) => c.text),
    model: _model,
  );

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final form = widget.form;
    final o = widget.owed;
    final limit = state.replacementLimit(o);
    final filled = _boxes.any((c) => c.text.trim().isNotEmpty);
    final conflicts = {
      for (final c in _boxes) ?state.replacementConflict(form, c.text.trim()),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The type is the faulty units' own. Only units returned without one
        // need it picked.
        if ((o.modelCode ?? '').isEmpty && _boxes.isNotEmpty) ...[
          const SizedBox(height: 8),
          _TypeDropdown(
            types: state.productTypes,
            value: _model,
            error: widget.error && filled && _model == null,
            onChanged: (code) {
              _model = code;
              _save();
            },
          ),
        ],
        if (_boxes.isNotEmpty) ...[
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, c) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, box) in _boxes.indexed)
                  SizedBox(
                    // Two to a row, once there are two.
                    width: _boxes.length == 1
                        ? c.maxWidth
                        : (c.maxWidth - 8) / 2,
                    child: PlainField(
                      controller: box,
                      placeholder: 'Serial ${i + 1}',
                      mono: true,
                      height: 50,
                      fontSize: 15,
                      error: _hasProblem(box.text.trim()),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _save(),
                    ),
                  ),
              ],
            ),
          ),
          for (final conflict in conflicts) ...[
            const SizedBox(height: 6),
            Text(
              conflict,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.red,
              ),
            ),
          ],
          if (_boxes.length > 1) ...[
            const SizedBox(height: 6),
            const Text(
              'Fill only the units you are sending now. Empty boxes are '
              'skipped.',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ],
        if (_boxes.length < limit)
          TextButton(
            onPressed: () =>
                setState(() => _boxes.add(TextEditingController())),
            child: const Text(
              '+ Add another unit',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.forest,
              ),
            ),
          ),
      ],
    );
  }

  /// Marks a box red: a serial that cannot go, or one left half typed when
  /// the sale was refused.
  bool _hasProblem(String serial) =>
      widget.state.replacementConflict(widget.form, serial) != null ||
      (widget.error && serial.isNotEmpty && serial.length < 8);
}

/// Every ordinary serial range on a sale form, each with its own product type,
/// plus the "add another range" control and the running total. Replacements
/// are entered in [OwedReplacementsPanel].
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
    final ranges = state.saleRangesFor(form);
    // Replacements are totalled in their own panel.
    final total = state.rangesTotal(form) - state.replacementsTotal(form);
    final replacing = state.rangesFor(form).any((r) => r.replacement);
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
            removable: ranges.length > 1,
            // An empty row is skipped when replacements are being sent, so
            // it is not what the error is about.
            error: error && !(range.isBlank && replacing),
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
          _TotalRow(
            label: ranges.length > 1
                ? 'Total units in ${ranges.length} ranges'
                : 'Units in this range',
            total: total,
            background: AppColors.pageBackground,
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
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Range ${widget.index + 1}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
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
    required this.error,
    required this.onChanged,
  });

  final List<ProductType> types;
  final String? value;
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
          fillColor: AppColors.fieldFill,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
          hintStyle: const TextStyle(fontSize: 15, color: Color(0xFFB0B0B0)),
          border: border,
          enabledBorder: border,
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
