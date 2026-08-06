import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';

class AdminDistributorNewScreen extends StatefulWidget {
  const AdminDistributorNewScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminDistributorNewScreen> createState() =>
      _AdminDistributorNewScreenState();
}

class _AdminDistributorNewScreenState extends State<AdminDistributorNewScreen> {
  late final TextEditingController _name, _mobile, _place, _gst;

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _name = TextEditingController(text: s.ndName);
    _mobile = TextEditingController(text: s.ndMobile);
    _place = TextEditingController(text: s.ndPlace);
    _gst = TextEditingController(text: s.ndGst);
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _place.dispose();
    _gst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          BackTitleBar(title: 'New distributor', onBack: () => s.go('aDist')),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                    label: 'Place',
                    controller: _place,
                    placeholder: 'Nashik, Maharashtra',
                    onChanged: s.setNdPlace,
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'GST number',
                    controller: _gst,
                    placeholder: '27AABCK1234M1Z5',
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
                          'A distributor ID is generated automatically and an invite email is sent so they can set their own password.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.55,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Next ID · DST-019',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (s.ndErr.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    ErrorBanner(message: s.ndErr),
                  ],
                  const SizedBox(height: 20),
                  PrimaryPillButton(
                    label: s.savingOrg ? 'Creating…' : 'Create distributor',
                    loading: s.savingOrg,
                    onPressed: s.savingOrg ? null : s.saveDist,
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
