import 'package:flutter/material.dart';
import '../models/organization.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'inputs.dart';

/// Edit-and-delete sheet for one organization, shared by the admin's
/// distributor list and the distributor's dealer list.
///
/// Only the contact details are editable. The name and id are shown but fixed:
/// transfers and sales already reference the org under those, so changing them
/// would rewrite recorded history rather than correct a typo.
///
/// Deleting is allowed only when nothing points at the record. Rather than
/// hiding the control, it stays visible and disabled with the blocking counts
/// listed underneath — "you cannot" is only useful alongside "because".
class OrgManageSheet extends StatefulWidget {
  const OrgManageSheet({super.key, required this.state});
  final AppState state;

  @override
  State<OrgManageSheet> createState() => _OrgManageSheetState();
}

class _OrgManageSheetState extends State<OrgManageSheet> {
  late final TextEditingController _mobile, _place, _gst;

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _mobile = TextEditingController(text: s.moMobile);
    _place = TextEditingController(text: s.moPlace);
    _gst = TextEditingController(text: s.moGst);
  }

  @override
  void dispose() {
    _mobile.dispose();
    _place.dispose();
    _gst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final target = s.manageOrg;
    if (target == null) return const SizedBox.shrink();

    final isDistributor = target.org.role == OrgRole.distributor;
    final noun = isDistributor ? 'distributor' : 'dealer';
    final busy = s.savingOrgEdit || s.deletingOrg || s.resendingInvite;

    return Stack(
      children: [
        // Tapping the scrim is the same as pressing back.
        Positioned.fill(
          child: GestureDetector(
            onTap: busy ? null : s.closeManage,
            child: Container(color: Colors.black.withValues(alpha: 0.42)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Material(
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
                        const SizedBox(height: 14),
                        _Header(target: target),
                        const SizedBox(height: 18),
                        LabeledField(
                          label: 'Mobile number',
                          controller: _mobile,
                          placeholder: '99700 12238',
                          keyboardType: TextInputType.phone,
                          error: s.moMobileError,
                          onChanged: s.setMoMobile,
                        ),
                        const SizedBox(height: 14),
                        LabeledField(
                          label: 'Place',
                          controller: _place,
                          placeholder: 'Sinnar, Nashik',
                          onChanged: s.setMoPlace,
                        ),
                        const SizedBox(height: 14),
                        LabeledField(
                          label: isDistributor
                              ? 'GST number'
                              : 'GST number · optional',
                          controller: _gst,
                          placeholder: isDistributor
                              ? '27AABCK1234M1Z5'
                              : 'Leave blank if unregistered',
                          textCapitalization: TextCapitalization.characters,
                          onChanged: s.setMoGst,
                        ),
                        if (s.moErr.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          ErrorBanner(message: s.moErr),
                        ],
                        const SizedBox(height: 18),
                        PrimaryPillButton(
                          label: s.savingOrgEdit ? 'Saving…' : 'Save changes',
                          loading: s.savingOrgEdit,
                          onPressed: busy ? null : s.saveOrgEdits,
                        ),
                        const SizedBox(height: 12),
                        // Set-password links are single-use and expire within
                        // the hour, so re-issuing one is routine rather than
                        // exceptional — it belongs next to the everyday edit,
                        // not down with the destructive action.
                        IgnorePointer(
                          ignoring: busy,
                          child: OutlinePillButton(
                            label: s.resendingInvite
                                ? 'Sending…'
                                : 'Resend password link',
                            height: 48,
                            onPressed: s.resendOrgInvite,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Emails ${target.org.email ?? 'their address'} a new '
                          'link to set a password. Any earlier link stops '
                          'working.',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textFaint,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Divider(height: 1, color: AppColors.divider),
                        const SizedBox(height: 16),
                        _DeleteSection(state: s, noun: noun),
                      ],
                    ),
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

class _Header extends StatelessWidget {
  const _Header({required this.target});
  final OrgSummary target;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EyebrowLabel(target.id),
        const SizedBox(height: 6),
        Text(
          target.name,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${target.stockCount} in stock · ${target.soldCount} sold'
          '${target.dealerCount > 0 ? ' · ${target.dealerCount} dealers' : ''}',
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        const Text(
          'Name and ID cannot be changed — past transfers and sales refer to '
          'this record under them.',
          style: TextStyle(
            fontSize: 11,
            color: AppColors.textFaint,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

class _DeleteSection extends StatelessWidget {
  const _DeleteSection({required this.state, required this.noun});
  final AppState state;
  final String noun;

  @override
  Widget build(BuildContext context) {
    final usage = state.manageUsage;
    final canDelete = state.canDeleteManagedOrg;
    final busy = state.savingOrgEdit || state.deletingOrg;

    if (state.loadingUsage) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 4),
        child: Text(
          'Checking what is linked to this record…',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The button stays in place when blocked rather than disappearing, so
        // the reason listed under it has something to explain. IgnorePointer
        // rather than a no-op callback: a dead press that still ripples reads
        // as the app having missed the tap.
        IgnorePointer(
          ignoring: !canDelete || busy,
          child: OutlinePillButton(
            label: state.deletingOrg ? 'Deleting…' : 'Delete $noun',
            height: 48,
            foreground: canDelete ? AppColors.red : AppColors.textFaint,
            borderColor: canDelete
                ? AppColors.red.withValues(alpha: 0.4)
                : AppColors.border,
            onPressed: state.deleteManagedOrg,
          ),
        ),
        if (!canDelete) ...[
          const SizedBox(height: 10),
          Text(
            usage == null
                ? 'Cannot check what is linked to this record right now, so '
                      'deleting is unavailable.'
                : 'This $noun cannot be deleted yet:',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          if (usage != null) ...[
            const SizedBox(height: 6),
            for (final blocker in usage.blockers)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '· $blocker',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    height: 1.45,
                  ),
                ),
              ),
            const SizedBox(height: 6),
            const Text(
              'Records stay for the audit trail. Move any stock on first; sales '
              'and claims never clear.',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textFaint,
                height: 1.5,
              ),
            ),
          ],
        ],
      ],
    );
  }
}
