import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../theme/app_motion.dart';

class ForgotScreen extends StatefulWidget with PinnedHeaderScreen {
  const ForgotScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  late final TextEditingController _email;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.state.fpEmail);
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(title: 'Reset password', onBack: s.back),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Forgot your password?',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Enter your registered email. We\'ll send a secure reset link — it expires in 60 minutes.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 24),
                  LabeledField(
                    label: 'Registered email',
                    controller: _email,
                    placeholder: 'you@example.com',
                    error: s.fpErr.isNotEmpty,
                    onChanged: s.setFpEmail,
                  ),
                  if (s.fpErr.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      s.fpErr,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  PrimaryPillButton(
                    label: s.sendingReset ? 'Sending…' : 'Send reset link',
                    loading: s.sendingReset,
                    onPressed: s.sendingReset ? null : s.sendReset,
                  ),
                  const SizedBox(height: 22),
                  const InfoCard(
                    body:
                        'No SMS or OTP is used. Reset is handled entirely over email.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
