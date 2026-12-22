import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// A labelled field that opens a searchable list — used for the farmer's
/// state and city. With [allowCustom], whatever was typed can be used when
/// it is not in the list (a village the list does not know).
class PlacePickerField extends StatelessWidget {
  const PlacePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.options,
    required this.onSelected,
    this.enabled = true,
    this.allowCustom = false,
  });

  final String label;
  final String value;
  final String placeholder;
  final List<String> options;
  final ValueChanged<String> onSelected;
  final bool enabled;
  final bool allowCustom;

  @override
  Widget build(BuildContext context) {
    final empty = value.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EyebrowLabel(label),
        const SizedBox(height: 7),
        Material(
          color: enabled ? AppColors.fieldFill : AppColors.pageBackground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.sm),
            side: const BorderSide(color: AppColors.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.sm),
            onTap: enabled ? () => _open(context) : null,
            child: SizedBox(
              height: 50,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        empty ? placeholder : value,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          color: empty
                              ? const Color(0xFFB0B0B0)
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.expand_more,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      // With the keyboard up the sheet fills the screen; this keeps its title
      // below the status bar.
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlaceSheet(
        title: label,
        options: options,
        allowCustom: allowCustom,
      ),
    );
    if (picked != null) onSelected(picked);
  }
}

class _PlaceSheet extends StatefulWidget {
  const _PlaceSheet({
    required this.title,
    required this.options,
    required this.allowCustom,
  });

  final String title;
  final List<String> options;
  final bool allowCustom;

  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final matches = widget.options
        .where((o) => q.isEmpty || o.toLowerCase().contains(q))
        .toList();
    final exact = widget.options.any((o) => o.toLowerCase() == q);
    final height = MediaQuery.sizeOf(context).height * 0.75;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.md),
        ),
        child: SizedBox(
          height: height,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SheetDragHandle(),
                    const SizedBox(height: 12),
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      autofocus: true,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Search',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        filled: true,
                        fillColor: AppColors.fieldFill,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                          borderSide: const BorderSide(
                            color: AppColors.border,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 20),
                  children: [
                    for (final o in matches)
                      ListTile(
                        title: Text(o),
                        onTap: () => Navigator.of(context).pop(o),
                      ),
                    // After the list's own matches: typing "pun" should
                    // offer Pune first, not the half-typed word.
                    if (widget.allowCustom && q.isNotEmpty && !exact)
                      ListTile(
                        leading: const Icon(Icons.add, color: AppColors.forest),
                        title: Text(
                          'Use “${_query.trim()}”',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.forest,
                          ),
                        ),
                        onTap: () => Navigator.of(context).pop(_query.trim()),
                      ),
                    if (matches.isEmpty && !widget.allowCustom)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'No match.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
