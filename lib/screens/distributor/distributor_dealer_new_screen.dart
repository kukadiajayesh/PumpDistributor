import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/debug_autofill_button.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../theme/app_motion.dart';

class DistributorDealerNewScreen extends StatefulWidget
    with PinnedHeaderScreen {
  const DistributorDealerNewScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DistributorDealerNewScreen> createState() =>
      _DistributorDealerNewScreenState();
}

class _DistributorDealerNewScreenState
    extends State<DistributorDealerNewScreen> {
  late final TextEditingController _name, _mobile, _email, _place, _gst;

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _name = TextEditingController(text: s.ddName);
    _mobile = TextEditingController(text: s.ddMobile);
    _email = TextEditingController(text: s.ddEmail);
    _place = TextEditingController(text: s.ddPlace);
    _gst = TextEditingController(text: s.ddGst);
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

  /// Debug builds only. The state generates the sample; the controllers are
  /// local to this screen, so they have to be pushed the new values by hand.
  void _autofill() {
    final s = widget.state;
    s.fillDemoDealer();
    _name.text = s.ddName;
    _mobile.text = s.ddMobile;
    _email.text = s.ddEmail;
    _place.text = s.ddPlace;
    _gst.text = s.ddGst;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(title: 'New dealer', onBack: s.back),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DebugAutofillButton(onPressed: _autofill),
                  LabeledField(
                    label: 'Shop name',
                    controller: _name,
                    placeholder: 'Sai Pump Center',
                    onChanged: s.setDdName,
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'Mobile number',
                    controller: _mobile,
                    placeholder: '99700 12238',
                    error: s.ddErr.isNotEmpty,
                    onChanged: s.setDdMobile,
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'Email',
                    controller: _email,
                    placeholder: 'owner@saipump.in',
                    keyboardType: TextInputType.emailAddress,
                    error: s.ddEmailError,
                    onChanged: s.setDdEmail,
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'Place',
                    controller: _place,
                    placeholder: 'Sinnar, Nashik',
                    onChanged: s.setDdPlace,
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'GST number · optional',
                    controller: _gst,
                    placeholder: 'Leave blank if unregistered',
                    onChanged: s.setDdGst,
                  ),
                  const SizedBox(height: 16),
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.55,
                      ),
                      children: [
                        const TextSpan(text: 'This dealer is created under '),
                        TextSpan(
                          // The signed-in distributor becomes the parent.
                          text: s.myOrg?.name ?? s.orgId,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const TextSpan(
                          text:
                              '. They will only see stock and sales from your '
                              'network. The address above gets a link to choose '
                              'their own password — none is set for them.',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Pinned to the bottom rather than sitting at the end of the
          // scroll: the form is taller than the viewport, so the button was
          // only reachable after scrolling past every field. The error
          // travels with it — left in the scroll it would fire off-screen
          // and go unseen.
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
                if (s.ddErr.isNotEmpty) ...[
                  ErrorBanner(message: s.ddErr),
                  const SizedBox(height: 12),
                ],
                PrimaryPillButton(
                  label: s.savingOrg ? 'Creating…' : 'Create dealer',
                  loading: s.savingOrg,
                  onPressed: s.savingOrg ? null : s.saveDealer,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
