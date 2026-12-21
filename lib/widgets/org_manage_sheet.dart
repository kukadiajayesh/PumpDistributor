import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/organization.dart';
import '../state/app_state.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'inputs.dart';

/// Edit-and-delete sheet for one organization, shared by the admin's
/// distributor list and the distributor's dealer list.
///
/// Name and contact details are editable; the id is shown but fixed —
/// transfers and sales already reference the org by id, so changing it would
/// rewrite recorded history rather than correct a typo. A rename is a display
/// change only (see [Organization.copyWith]), so it carries no such risk.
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
  late final TextEditingController _name, _mobile, _email, _place, _gst;

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _name = TextEditingController(text: s.moName);
    _mobile = TextEditingController(text: s.moMobile);
    _email = TextEditingController(text: s.moEmail);
    _place = TextEditingController(text: s.moPlace);
    _gst = TextEditingController(text: s.moGst);
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _email.dispose();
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
    final busy = s.busyManagingOrg;

    // The scrim, the bottom alignment and the slide are the presentation's job
    // (`BottomSheetPresence` in the router) — this builds the panel only, so
    // that it can still be animated out after `manageOrg` has been cleared.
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
                  const SizedBox(height: 14),
                  _Header(target: target),
                  const SizedBox(height: 18),
                  LabeledField(
                    label: '${noun[0].toUpperCase()}${noun.substring(1)} name',
                    controller: _name,
                    placeholder: isDistributor
                        ? 'Krishna Agri Distributors'
                        : 'Ramesh Traders',
                    textCapitalization: TextCapitalization.words,
                    onChanged: s.setMoName,
                  ),
                  if (!target.org.hasDevice) ...[
                    const SizedBox(height: 14),
                    const _NoDeviceNotice(),
                  ],
                  const SizedBox(height: 14),
                  LabeledField(
                    label: 'Mobile number',
                    controller: _mobile,
                    placeholder: '99700 12238',
                    keyboardType: TextInputType.phone,
                    error: s.moMobileError,
                    onChanged: s.setMoMobile,
                  ),
                  const SizedBox(height: 14),
                  // The email is the login. It can be corrected until the
                  // owner sets a password; after that it belongs to them.
                  if (target.org.hasPassword)
                    _LockedEmail(email: target.org.email ?? '—')
                  else ...[
                    LabeledField(
                      label: 'Email · login',
                      controller: _email,
                      placeholder: 'name@example.com',
                      keyboardType: TextInputType.emailAddress,
                      error: s.moEmailError,
                      onChanged: s.setMoEmail,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Can be changed until they set a password. Changing it '
                      'sends a new set-password link to the new address.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textFaint,
                        height: 1.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  LabeledField(
                    label: 'Place',
                    controller: _place,
                    placeholder: 'Sinnar, Nashik',
                    onChanged: s.setMoPlace,
                  ),
                  const SizedBox(height: 14),
                  LabeledField(
                    label: 'GST number · optional',
                    controller: _gst,
                    placeholder: 'Leave blank if unregistered',
                    textCapitalization: TextCapitalization.characters,
                    onChanged: s.setMoGst,
                  ),
                  // The error arrives mid-sheet, so the fields below it have to
                  // move down to make room. Animating the gap rather than
                  // snapping it keeps the button under the user's thumb from
                  // jumping out from under it.
                  AnimatedSize(
                    duration: AppDurations.fast,
                    curve: AppCurves.standard,
                    alignment: Alignment.topCenter,
                    child: s.moErr.isEmpty
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: ErrorBanner(message: s.moErr),
                          ),
                  ),
                  const SizedBox(height: 18),
                  PrimaryPillButton(
                    label: s.savingOrgEdit ? 'Saving…' : 'Save changes',
                    loading: s.savingOrgEdit,
                    onPressed: busy ? null : s.saveOrgEdits,
                  ),
                  // Once the org has chosen a password there is nothing left
                  // to resend — the link is single-use and this org already
                  // used one (or was created with one already set).
                  if (!target.org.hasPassword) ...[
                    const SizedBox(height: 12),
                    // Set-password links are single-use and expire within the
                    // hour, so re-issuing one is routine rather than
                    // exceptional — it belongs next to the everyday edit, not
                    // down with the destructive action.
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
                    Text.rich(
                      TextSpan(
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textFaint,
                          height: 1.5,
                        ),
                        children: [
                          const TextSpan(text: 'Emails '),
                          if (target.org.email case final email?
                              when email.isNotEmpty)
                            WidgetSpan(
                              alignment: PlaceholderAlignment.baseline,
                              baseline: TextBaseline.alphabetic,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => launchUrl(
                                  Uri(scheme: 'mailto', path: email),
                                ),
                                child: Text(
                                  email,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1A73E8),
                                  ),
                                ),
                              ),
                            )
                          else
                            const TextSpan(text: 'their address'),
                          const TextSpan(
                            text:
                                ' a new link to set a password. Any earlier '
                                'link stops working.',
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const Divider(height: 1, color: AppColors.divider),
                  const SizedBox(height: 16),
                  // What is blocking a delete lands a moment after the sheet
                  // opens, once the usage counts come back.
                  AnimatedSize(
                    duration: AppDurations.base,
                    curve: AppCurves.standard,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                      duration: AppDurations.fast,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topLeft,
                        children: [...previous, ?current],
                      ),
                      child: _DeleteSection(
                        key: ValueKey(s.loadingUsage),
                        state: s,
                        noun: noun,
                      ),
                    ),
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

/// The email of an org whose owner has already set a password: shown, not
/// editable, with the reason underneath.
class _LockedEmail extends StatelessWidget {
  const _LockedEmail({required this.email});
  final String email;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Email · login',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.pageBackground,
            borderRadius: BorderRadius.circular(AppRadii.sm),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  email,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const Icon(
                Icons.lock_outline,
                size: 18,
                color: AppColors.textFaint,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Email can’t be changed — this user has already set a password, '
          'so it is now their login.',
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
        EyebrowLabel(target.name),
        const SizedBox(height: 6),
        Text(
          '${target.stockCount} in stock · ${target.soldCount} sold'
          '${target.dealerCount > 0 ? ' · ${target.dealerCount} dealers' : ''}',
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        const Text(
          'ID cannot be changed — past transfers and sales refer to this '
          'record under it.',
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
  const _DeleteSection({super.key, required this.state, required this.noun});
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

/// Shown when nobody has registered a phone for this organization, so a push
/// notification to them would go nowhere.
class _NoDeviceNotice extends StatelessWidget {
  const _NoDeviceNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: const Text(
        'No device registered. They will not get phone notifications until '
        'they open the app and sign in on their phone.',
        style: TextStyle(
          fontSize: 11,
          color: AppColors.orangeDark,
          height: 1.5,
        ),
      ),
    );
  }
}
