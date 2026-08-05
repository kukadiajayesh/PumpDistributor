import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/timeline.dart';
import '../../data/mock_data.dart';

class AdminLookupScreen extends StatefulWidget {
  const AdminLookupScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminLookupScreen> createState() => _AdminLookupScreenState();
}

class _AdminLookupScreenState extends State<AdminLookupScreen> {
  late final TextEditingController _lookup;

  @override
  void initState() {
    super.initState();
    _lookup = TextEditingController(text: widget.state.lookup);
  }

  @override
  void dispose() {
    _lookup.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Column(
      children: [
        const NavyHeader(eyebrow: 'Admin', title: 'Trace a serial'),
        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: PlainField(
                          controller: _lookup,
                          placeholder: '06260014',
                          mono: true,
                          height: 52,
                          fontSize: 18,
                          keyboardType: TextInputType.number,
                          onChanged: s.setLookup,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 64,
                        height: 52,
                        child: Material(
                          color: AppColors.navy,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                            onTap: s.doLookup,
                            child: const AppIcon(
                              AppIcons.search,
                              size: 22,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (s.lookupFound) ...[
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.pageBackground,
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const EyebrowLabel('Chain of custody'),
                          const SizedBox(height: 14),
                          ChainTimeline(
                            steps: [
                              for (final c in kChain)
                                ChainStepData(
                                  stage: c.stage,
                                  who: c.who,
                                  when: c.when,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.green.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          EyebrowLabel(
                            'Warranty active',
                            color: AppColors.greenDark,
                          ),
                          SizedBox(height: 5),
                          Text(
                            '12 months · ends Jul 12, 2027',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.greenDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (s.lookupMissing) ...[
                    const SizedBox(height: 36),
                    const EmptyState(
                      title: 'Serial not found',
                      body:
                          'No pump with this serial exists in the system. Check the digits on the nameplate.',
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
