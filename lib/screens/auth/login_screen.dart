import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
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
              if (s.bioOn) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'OR',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.3,
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Material(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    onTap: s.bioLogin,
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (s.bioBusy) ...[
                            const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation(
                                  Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ] else ...[
                            const AppIcon(
                              AppIcons.fingerprint,
                              color: Colors.white,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                          ],
                          Text(
                            s.bioBusy
                                ? 'Verifying fingerprint…'
                                : 'Sign in with fingerprint',
                            style: actionLabelStyle(size: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    s.bioEmail,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ],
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
