import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.state});
  final AppState state;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final TextEditingController _email;
  late final TextEditingController _pw;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.state.email);
    _pw = TextEditingController(text: widget.state.pw);
  }

  @override
  void didUpdateWidget(covariant LoginScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_email.text != widget.state.email) _email.text = widget.state.email;
    if (_pw.text != widget.state.pw) _pw.text = widget.state.pw;
  }

  @override
  void dispose() {
    _email.dispose();
    _pw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Container(
      color: AppColors.forest,
      width: double.infinity,
      height: double.infinity,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.of(context).size.height,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sign-in is the first thing anyone sees, and it is reached from
              // a cold start rather than from another screen — so it settles
              // in on its own, wordmark first, instead of being there already.
              const EntranceIn(
                offset: 18,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 30),
                    child: Image(
                      image: AssetImage('assets/vedarya-logo-alpha.png'),
                      width: 216,
                      fit: BoxFit.contain,
                      semanticLabel: 'Vedarya Submersible Pumps',
                    ),
                  ),
                ),
              ),
              const EntranceIn(
                index: 1,
                child: Text(
                  'Sign in',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.25,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              EntranceIn(
                index: 2,
                child: Text(
                  'Use the email registered to your account.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              EntranceIn(
                index: 3,
                child: DarkLabeledField(
                  label: 'Email address',
                  controller: _email,
                  placeholder: 'dealer@example.com',
                  error: s.authErr.isNotEmpty,
                  onChanged: s.setEmail,
                ),
              ),
              const SizedBox(height: 14),
              EntranceIn(
                index: 4,
                child: DarkLabeledField(
                  label: 'Password',
                  controller: _pw,
                  placeholder: '••••••••',
                  obscure: true,
                  error: s.authErr.isNotEmpty,
                  onChanged: s.setPw,
                ),
              ),
              if (s.authErr.isNotEmpty) ...[
                const SizedBox(height: 14),
                ErrorBanner(message: s.authErr, solid: true),
              ],
              const SizedBox(height: 24),
              EntranceIn(
                index: 5,
                child: PrimaryPillButton(
                  label: s.busy ? 'Signing in…' : 'Sign in',
                  background: AppColors.goldFill,
                  foreground: AppColors.forest,
                  loading: s.busy,
                  onPressed: s.busy ? null : s.doLogin,
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: () => s.go('forgot'),
                  child: Text(
                    'Forgot password?',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.8),
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                ),
                padding: const EdgeInsets.only(top: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DEMO ACCOUNTS · TAP TO FILL',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.3,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _demoButton('Admin', () {
                            s.fillDemo('admin@pumpco.in');
                            _email.text = s.email;
                            _pw.text = s.pw;
                          }),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _demoButton('Distributor', () {
                            s.fillDemo('distributor@krishnaagri.in');
                            _email.text = s.email;
                            _pw.text = s.pw;
                          }),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _demoButton('Dealer', () {
                            s.fillDemo('dealer@saipump.in');
                            _email.text = s.email;
                            _pw.text = s.pw;
                          }),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _demoButton(String label, VoidCallback onTap) {
    return SizedBox(
      height: 38,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.sm),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
