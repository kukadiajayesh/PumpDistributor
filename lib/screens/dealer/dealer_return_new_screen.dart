import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/radio_option_tile.dart';
import '../../widgets/upload_toggle.dart';
import '../../data/mock_data.dart';

class DealerReturnNewScreen extends StatefulWidget {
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
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          BackTitleBar(title: 'Escalate to Admin', onBack: () => s.go('lDash')),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const InfoCard(
                    body:
                        'Escalation sends the damaged unit up to Admin for credit. Your distributor can see the status but cannot approve it.',
                  ),
                  const SizedBox(height: 18),
                  const EyebrowLabel('Damaged units held by you'),
                  const SizedBox(height: 9),
                  for (final d in kDamagedHeld) ...[
                    RadioOptionTile(
                      title: d.serial,
                      subtitle: d.note,
                      selected: s.eSerial == d.serial,
                      onTap: () => s.pickDamagedHeld(d.serial),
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
                  if (s.eErr.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      s.eErr,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.red,
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  PrimaryPillButton(
                    label: 'Send to Admin',
                    onPressed: s.submitEscalation,
                  ),
                  if (s.toast.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    ToastBanner(message: s.toast),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
