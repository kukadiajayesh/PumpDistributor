import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'inputs.dart';

/// The three account editors reachable from the profile screen: the person's
/// own name, the company's name, and a password change.
///
/// One widget rather than three because they are the same panel with a
/// different set of fields — and because they share a slot in the router, so
/// only ever one is built. Follows `OrgManageSheet`: the scrim, the alignment
/// and the slide belong to `BottomSheetPresence`, and this builds the panel
/// only, so it can still animate out after [AppState.accountSheet] is cleared.
class AccountSheetPanel extends StatefulWidget {
  const AccountSheetPanel({
    super.key,
    required this.state,
    required this.sheet,
  });

  final AppState state;
  final AccountSheet sheet;

  @override
  State<AccountSheetPanel> createState() => _AccountSheetPanelState();
}

class _AccountSheetPanelState extends State<AccountSheetPanel> {
  late final TextEditingController _name, _current, _next, _confirm;

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _name = TextEditingController(
      text: widget.sheet == AccountSheet.company ? s.acName : s.anName,
    );
    _current = TextEditingController(text: s.cpCurrent);
    _next = TextEditingController(text: s.cpNew);
    _confirm = TextEditingController(text: s.cpConfirm);
  }

  @override
  void dispose() {
    _name.dispose();
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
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
          // Lifts the sheet clear of the keyboard when a field has focus.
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
                  const SizedBox(height: 16),
                  ...switch (widget.sheet) {
                    AccountSheet.name => _nameFields(s),
                    AccountSheet.company => _companyFields(s),
                    AccountSheet.password => _passwordFields(s),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _nameFields(AppState s) => [
    const _Title('Your name', 'Shown at the top of this screen and on the '
        'records you create.'),
    const SizedBox(height: 18),
    LabeledField(
      label: 'Full name',
      controller: _name,
      placeholder: 'Harvi Kukadia',
      error: s.anErr.isNotEmpty,
      textCapitalization: TextCapitalization.words,
      onChanged: s.setAnName,
    ),
    ..._footer(
      error: s.anErr,
      label: s.savingName ? 'Saving…' : 'Save name',
      loading: s.savingName,
      onSave: s.saveDisplayName,
      s: s,
    ),
  ];

  List<Widget> _companyFields(AppState s) => [
    const _Title('Company details', 'The name shown on every record this '
        'company appears in, including ones already recorded.'),
    const SizedBox(height: 18),
    LabeledField(
      label: 'Company name',
      controller: _name,
      placeholder: 'Sai Pumps Manufacturing',
      error: s.acErr.isNotEmpty,
      textCapitalization: TextCapitalization.words,
      onChanged: s.setAcName,
    ),
    if (s.myOrg != null) ...[
      const SizedBox(height: 14),
      _ReadOnlyDetails(
        rows: {
          'ID': s.myOrg!.id,
          if (s.myOrg!.contactLine.isNotEmpty) 'Contact': s.myOrg!.contactLine,
          if (s.myOrg!.gst?.isNotEmpty == true) 'GST': s.myOrg!.gst!,
        },
      ),
    ],
    ..._footer(
      error: s.acErr,
      label: s.savingCompany ? 'Saving…' : 'Save company name',
      loading: s.savingCompany,
      onSave: s.saveCompanyName,
      s: s,
    ),
  ];

  List<Widget> _passwordFields(AppState s) => [
    const _Title('Change password', 'You stay signed in on this device. Any '
        'other device will need the new password.'),
    const SizedBox(height: 18),
    LabeledField(
      label: 'Current password',
      controller: _current,
      placeholder: 'Your password now',
      obscure: true,
      error: s.cpErr.isNotEmpty,
      onChanged: s.setCpCurrent,
    ),
    const SizedBox(height: 14),
    LabeledField(
      label: 'New password',
      controller: _next,
      placeholder: 'At least ${AppState.minPasswordLength} characters',
      obscure: true,
      error: s.cpErr.isNotEmpty,
      onChanged: s.setCpNew,
    ),
    const SizedBox(height: 14),
    LabeledField(
      label: 'Confirm new password',
      controller: _confirm,
      placeholder: 'Type it again',
      obscure: true,
      error: s.cpErr.isNotEmpty,
      onChanged: s.setCpConfirm,
    ),
    ..._footer(
      error: s.cpErr,
      label: s.savingChangePw ? 'Saving…' : 'Change password',
      loading: s.savingChangePw,
      onSave: s.submitChangePassword,
      s: s,
    ),
  ];

  /// The error banner, the save button and Cancel — identical for all three,
  /// so they are built once rather than repeated per sheet.
  List<Widget> _footer({
    required String error,
    required String label,
    required bool loading,
    required VoidCallback onSave,
    required AppState s,
  }) => [
    if (error.isNotEmpty) ...[
      const SizedBox(height: 14),
      ErrorBanner(message: error),
    ],
    const SizedBox(height: 20),
    PrimaryPillButton(
      label: label,
      loading: loading,
      onPressed: loading ? null : onSave,
    ),
    const SizedBox(height: 10),
    Center(
      child: TextButton(
        onPressed: s.busyOnAccountSheet ? null : s.closeAccountSheet,
        child: const Text(
          'Cancel',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    ),
  ];
}

class _Title extends StatelessWidget {
  const _Title(this.title, this.body);
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        body,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.textSecondary,
          height: 1.5,
        ),
      ),
    ],
  );
}

/// The parts of the company record that are not editable here — shown so the
/// sheet is recognisably about this organization and not some other one.
class _ReadOnlyDetails extends StatelessWidget {
  const _ReadOnlyDetails({required this.rows});
  final Map<String, String> rows;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.pageBackground,
      borderRadius: BorderRadius.circular(AppRadii.sm),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in rows.entries) ...[
          if (entry.key != rows.keys.first) const SizedBox(height: 8),
          KeyValueRow(label: entry.key, value: entry.value),
        ],
      ],
    ),
  );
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
