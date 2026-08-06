import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';

class DistributorDealerNewScreen extends StatefulWidget {
  const DistributorDealerNewScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DistributorDealerNewScreen> createState() =>
      _DistributorDealerNewScreenState();
}

class _DistributorDealerNewScreenState
    extends State<DistributorDealerNewScreen> {
  late final TextEditingController _name, _mobile, _place, _gst;

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _name = TextEditingController(text: s.ddName);
    _mobile = TextEditingController(text: s.ddMobile);
    _place = TextEditingController(text: s.ddPlace);
    _gst = TextEditingController(text: s.ddGst);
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
          BackTitleBar(title: 'New dealer', onBack: () => s.go('dDealers')),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                              '. They will only see stock and sales from your network.',
                        ),
                      ],
                    ),
                  ),
                  if (s.ddErr.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      s.ddErr,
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
                    label: s.savingOrg ? 'Creating…' : 'Create dealer',
                    loading: s.savingOrg,
                    onPressed: s.savingOrg ? null : s.saveDealer,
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
