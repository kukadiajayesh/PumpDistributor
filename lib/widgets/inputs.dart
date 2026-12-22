import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import '../util/dates.dart';
import 'common.dart';

/// Text field with an uppercase eyebrow label above it — the standard
/// form field used across the app. Pass [mono] for serial-number entry.
///
/// With [obscure] the text is hidden behind an eye button the user can tap
/// to show it, so a password can be checked before it is submitted.
class LabeledField extends StatefulWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.placeholder,
    this.error = false,
    this.mono = false,
    this.fontSize = 15,
    this.height = 50,
    this.keyboardType,
    this.obscure = false,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.maxLines = 1,
  });

  final String label;
  final TextEditingController controller;
  final String? placeholder;
  final bool error;
  final bool mono;
  final double fontSize;
  final double height;
  final TextInputType? keyboardType;
  final bool obscure;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final int maxLines;

  @override
  State<LabeledField> createState() => _LabeledFieldState();
}

class _LabeledFieldState extends State<LabeledField> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final controller = widget.controller;
    final placeholder = widget.placeholder;
    final error = widget.error;
    final mono = widget.mono;
    final fontSize = widget.fontSize;
    final height = widget.height;
    final keyboardType = widget.keyboardType;
    final obscure = widget.obscure;
    final textCapitalization = widget.textCapitalization;
    final onChanged = widget.onChanged;
    final maxLines = widget.maxLines;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EyebrowLabel(label),
        const SizedBox(height: 7),
        SizedBox(
          height: maxLines > 1 ? null : height,
          child: TextField(
            controller: controller,
            obscureText: obscure && !_revealed,
            keyboardType: keyboardType,
            maxLines: maxLines,
            textCapitalization: textCapitalization,
            onChanged: onChanged,
            style: mono
                ? monoStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  )
                : TextStyle(fontSize: fontSize, color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: placeholder,
              hintStyle: const TextStyle(color: Color(0xFFB0B0B0)),
              suffixIcon: obscure
                  ? _RevealButton(
                      revealed: _revealed,
                      color: AppColors.textSecondary,
                      onTap: () => setState(() => _revealed = !_revealed),
                    )
                  : null,
              filled: true,
              fillColor: AppColors.fieldFill,
              contentPadding: maxLines > 1
                  ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                  : const EdgeInsets.symmetric(horizontal: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                borderSide: BorderSide(
                  color: error
                      ? AppColors.red.withValues(alpha: 0.7)
                      : AppColors.border,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                borderSide: BorderSide(
                  color: error
                      ? AppColors.red.withValues(alpha: 0.7)
                      : AppColors.border,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                borderSide: BorderSide(
                  color: error
                      ? AppColors.red.withValues(alpha: 0.7)
                      : AppColors.gold,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A bare text field (no eyebrow label) — used when several fields share
/// one label above them, e.g. the from/to serial range pairs.
class PlainField extends StatelessWidget {
  const PlainField({
    super.key,
    required this.controller,
    this.placeholder,
    this.error = false,
    this.mono = false,
    this.fontSize = 15,
    this.height = 50,
    this.keyboardType,
    this.onChanged,
    this.fillColor = AppColors.fieldFill,
  });

  final TextEditingController controller;
  final String? placeholder;
  final bool error;
  final bool mono;
  final double fontSize;
  final double height;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  /// The default off-white reads as a field on a white screen. On the grey
  /// page background it all but disappears — pass [Colors.white] there.
  final Color fillColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        onChanged: onChanged,
        style: mono
            ? monoStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              )
            : TextStyle(fontSize: fontSize, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: placeholder,
          hintStyle: const TextStyle(color: Color(0xFFB0B0B0)),
          filled: true,
          fillColor: fillColor,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 16,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadii.sm),
            borderSide: BorderSide(
              color: error
                  ? AppColors.red.withValues(alpha: 0.7)
                  : AppColors.border,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadii.sm),
            borderSide: BorderSide(
              color: error
                  ? AppColors.red.withValues(alpha: 0.7)
                  : AppColors.border,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadii.sm),
            borderSide: BorderSide(
              color: error
                  ? AppColors.red.withValues(alpha: 0.7)
                  : AppColors.gold,
            ),
          ),
        ),
      ),
    );
  }
}

/// Serial entry field with its search button — the pair reads as one control,
/// so the button is a square of exactly the field's height and shares its
/// corner radius.
class SerialLookupField extends StatelessWidget {
  const SerialLookupField({
    super.key,
    required this.controller,
    required this.onSearch,
    this.placeholder = '06260014',
    this.height = 52,
    this.fontSize = 18,
    this.onChanged,
    this.fillColor = AppColors.fieldFill,
  });

  final TextEditingController controller;
  final VoidCallback onSearch;
  final String placeholder;
  final double height;
  final double fontSize;
  final ValueChanged<String>? onChanged;
  final Color fillColor;

  /// Pump serials are always 8 digits.
  static const serialLength = 8;

  /// The number pad has no Done key on iOS and would cover the result.
  void _search() {
    FocusManager.instance.primaryFocus?.unfocus();
    onSearch();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: PlainField(
            controller: controller,
            placeholder: placeholder,
            mono: true,
            height: height,
            fontSize: fontSize,
            fillColor: fillColor,
            keyboardType: TextInputType.number,
            onChanged: (v) {
              onChanged?.call(v);
              // A full serial is all the search needs, so run it without
              // making the user tap the button.
              if (v.trim().length == serialLength) _search();
            },
          ),
        ),
        const SizedBox(width: 10),
        TapScale(
          scale: 0.92,
          child: SizedBox(
            width: height,
            height: height,
            child: Material(
              color: AppColors.forest,
              borderRadius: BorderRadius.circular(AppRadii.sm),
              child: Semantics(
                button: true,
                label: 'Search',
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                  onTap: _search,
                  child: const AppIcon(
                    AppIcons.search,
                    size: 22,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The dark, translucent field variant used on the brand-green Sign-in screen.
/// With [obscure] it gets the same show/hide eye button as [LabeledField].
class DarkLabeledField extends StatefulWidget {
  const DarkLabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.placeholder,
    this.error = false,
    this.obscure = false,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String? placeholder;
  final bool error;
  final bool obscure;
  final ValueChanged<String>? onChanged;

  @override
  State<DarkLabeledField> createState() => _DarkLabeledFieldState();
}

class _DarkLabeledFieldState extends State<DarkLabeledField> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final controller = widget.controller;
    final placeholder = widget.placeholder;
    final error = widget.error;
    final obscure = widget.obscure;
    final onChanged = widget.onChanged;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3,
            color: Colors.white.withValues(alpha: 0.66),
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          height: 50,
          child: TextField(
            controller: controller,
            obscureText: obscure && !_revealed,
            onChanged: onChanged,
            style: const TextStyle(fontSize: 15, color: Colors.white),
            decoration: InputDecoration(
              hintText: placeholder,
              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
              suffixIcon: obscure
                  ? _RevealButton(
                      revealed: _revealed,
                      color: Colors.white.withValues(alpha: 0.7),
                      onTap: () => setState(() => _revealed = !_revealed),
                    )
                  : null,
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.08),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 16,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                borderSide: BorderSide(
                  color: error
                      ? AppColors.red.withValues(alpha: 0.8)
                      : Colors.white.withValues(alpha: 0.28),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                borderSide: BorderSide(
                  color: error
                      ? AppColors.red.withValues(alpha: 0.8)
                      : Colors.white.withValues(alpha: 0.28),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                borderSide: BorderSide(
                  color: error
                      ? AppColors.red.withValues(alpha: 0.8)
                      : Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Search / plain input pill used at the top of list screens.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.placeholder,
    this.onChanged,
  });
  final TextEditingController controller;
  final String placeholder;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: placeholder,
          hintStyle: const TextStyle(color: Color(0xFFB0B0B0)),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 16,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadii.sm),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadii.sm),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadii.sm),
            borderSide: const BorderSide(color: AppColors.gold),
          ),
        ),
      ),
    );
  }
}

/// Looks like [SearchField] but opens a picker sheet instead of accepting
/// text directly — used where the full list to search (eg. every
/// distributor) is too long to browse inline on the page it's chosen from.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.placeholder,
    required this.onTap,
    this.title,
    this.subtitle,
    this.onClear,
  });

  final String placeholder;
  final String? title;
  final String? subtitle;
  final VoidCallback onTap;

  /// Shows a trailing clear button in place of the chevron once a selection
  /// is made. Omit for pickers where a value is required (the transfer
  /// "send to" fields), so there is nothing to clear back to.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final hasSelection = title != null && title!.isNotEmpty;
    return TapScale(
      scale: 0.98,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: Row(
              children: [
                const AppIcon(
                  AppIcons.search,
                  size: 16,
                  color: AppColors.textFaint,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: hasSelection
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title!,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (subtitle != null && subtitle!.isNotEmpty)
                              Text(
                                subtitle!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        )
                      : Text(
                          placeholder,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFFB0B0B0),
                          ),
                        ),
                ),
                if (hasSelection && onClear != null)
                  Semantics(
                    // Its own node, or it merges into the field's.
                    container: true,
                    button: true,
                    label: 'Clear',
                    child: GestureDetector(
                      onTap: onClear,
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: AppIcon(
                          AppIcons.close,
                          size: 16,
                          color: AppColors.textFaint,
                        ),
                      ),
                    ),
                  )
                else
                  const AppIcon(
                    AppIcons.chevronRight,
                    size: 18,
                    color: AppColors.textFaint,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bordered tap target that opens a date picker — the filter sheets' "From" /
/// "To" fields. Shows [label] as a placeholder until [value] is set, then the
/// short date in its place.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    return TapScale(
      scale: 0.98,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    hasValue ? formatShortDate(value!) : label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: hasValue ? FontWeight.w700 : FontWeight.w500,
                      color: hasValue
                          ? AppColors.textPrimary
                          : const Color(0xFFB0B0B0),
                    ),
                  ),
                ),
                const AppIcon(
                  AppIcons.chevronRight,
                  size: 14,
                  color: AppColors.textFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The eye button at the end of a password field: shows the password while
/// it is "revealed", hides it again on the next tap.
class _RevealButton extends StatelessWidget {
  const _RevealButton({
    required this.revealed,
    required this.color,
    required this.onTap,
  });

  final bool revealed;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: revealed ? 'Hide password' : 'Show password',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AppIcon(
              revealed ? AppIcons.eyeOff : AppIcons.eye,
              size: 20,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}
