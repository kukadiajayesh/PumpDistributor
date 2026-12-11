import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/debug_autofill_button.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../theme/app_motion.dart';

class AdminDistributorNewScreen extends StatefulWidget with PinnedHeaderScreen {
  const AdminDistributorNewScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminDistributorNewScreen> createState() =>
      _AdminDistributorNewScreenState();
}

class _AdminDistributorNewScreenState extends State<AdminDistributorNewScreen> {
  late final TextEditingController _name, _mobile, _email, _place, _gst;

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _name = TextEditingController(text: s.ndName);
    _mobile = TextEditingController(text: s.ndMobile);
    _email = TextEditingController(text: s.ndEmail);
    _place = TextEditingController(text: s.ndPlace);
    _gst = TextEditingController(text: s.ndGst);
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
    s.fillDemoDistributor();
    _name.text = s.ndName;
    _mobile.text = s.ndMobile;
    _email.text = s.ndEmail;
    _place.text = s.ndPlace;
    _gst.text = s.ndGst;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(title: 'New distributor', onBack: s.back),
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
                    label: 'Business name',
                    controller: _name,
                    placeholder: 'Krishna Agri Distributors',
                    onChanged: s.setNdName,
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'Mobile number',
                    controller: _mobile,
                    placeholder: '98220 41185',
                    error: s.ndMobileError,
                    onChanged: s.setNdMobile,
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'Email',
                    controller: _email,
                    placeholder: 'owner@krishnaagri.in',
                    keyboardType: TextInputType.emailAddress,
                    error: s.ndEmailError,
                    onChanged: s.setNdEmail,
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'Place',
                    controller: _place,
                    placeholder: 'Nashik, Maharashtra',
                    onChanged: s.setNdPlace,
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'GST number · optional',
                    controller: _gst,
                    placeholder: 'Leave blank if unregistered',
                    textCapitalization: TextCapitalization.characters,
                    onChanged: s.setNdGst,
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pageBackground,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        EyebrowLabel('Login & ID'),
                        SizedBox(height: 6),
                        Text(
                          'A distributor ID is generated automatically. No password '
                          'is set for them — the address above gets a link to '
                          'choose their own, and the account cannot be signed into '
                          'until they do.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Pinned to the bottom rather than sitting at the end of the scroll:
          // the form is taller than the viewport, so the button was only
          // reachable after scrolling past every field. The error travels with
          // it — left in the scroll it would fire off-screen and go unseen.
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
                if (s.ndErr.isNotEmpty) ...[
                  ErrorBanner(message: s.ndErr),
                  const SizedBox(height: 12),
                ],
                PrimaryPillButton(
                  label: s.savingOrg ? 'Creating…' : 'Create distributor',
                  loading: s.savingOrg,
                  onPressed: s.savingOrg ? null : s.saveDist,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
