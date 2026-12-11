import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/radio_option_tile.dart';
import '../../widgets/upload_toggle.dart';
import '../../theme/app_motion.dart';

class DealerReturnNewScreen extends StatefulWidget with PinnedHeaderScreen {
  const DealerReturnNewScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DealerReturnNewScreen> createState() => _DealerReturnNewScreenState();
}

class _DealerReturnNewScreenState extends State<DealerReturnNewScreen> {
  late final TextEditingController _reason;

  @override
  void initState() {
    super.initState();
    _reason = TextEditingController(text: widget.state.eReason);
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(title: 'Escalate to Admin', onBack: s.back),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const InfoCard(
                    body:
                        'Escalating sends the damaged unit up to Admin and issues a credit note immediately.',
                  ),
                  const SizedBox(height: 18),
                  const EyebrowLabel('Damaged units held by you'),
                  const SizedBox(height: 9),
                  if (s.damagedHeld.isEmpty)
                    const Text(
                      'You are not holding any swapped-out units. Replace a '
                      'faulty pump first, then escalate it from here.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  for (final d in s.damagedHeld) ...[
                    RadioOptionTile(
                      title: d.serial,
                      // An already-escalated unit stays visible but is called
                      // out, so the dealer is not left wondering where it went.
                      subtitle: d.escalated
                          ? '${d.note} · already escalated'
                          : d.note,
                      selected: s.eSerial == d.serial,
                      onTap: () {
                        // Already with Admin — tapping it would be a no-op.
                        if (!d.escalated) s.pickDamagedHeld(d.serial);
                      },
                      mono: true,
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 10),
                  LabeledField(
                    label: 'Fault description',
                    controller: _reason,
                    placeholder:
                        'Motor winding burnt within 3 weeks of install',
                    maxLines: 3,
                    onChanged: s.setEReason,
                  ),
                  const SizedBox(height: 16),
                  const EyebrowLabel('Photo evidence · required'),
                  const SizedBox(height: 9),
                  UploadTile(
                    icon: const AppIcon(AppIcons.receipt, size: 16),
                    label: s.eEvidence ? 'PHOTO ATTACHED' : 'TAKE PHOTO',
                    onTap: s.attachEvidence,
                  ),
                ],
              ),
            ),
          ),
          // Pinned to the bottom rather than sitting at the end of the
          // scroll: a full damaged-units list can push the button off
          // screen.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (s.eErr.isNotEmpty) ...[
                  ErrorBanner(message: s.eErr),
                  const SizedBox(height: 12),
                ],
                PrimaryPillButton(
                  label: s.escalating ? 'Sending…' : 'Send to Admin',
                  loading: s.escalating,
                  onPressed: s.escalating ? null : s.submitEscalation,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
