import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';

class TimelineStepData {
  const TimelineStepData({
    required this.title,
    required this.when,
    required this.done,
  });
  final String title;
  final String when;
  final bool done;
}

/// Vertical timeline with a check-dot per step and a connecting line —
/// used for transfer status and chain-of-custody.
class TimelineList extends StatelessWidget {
  const TimelineList({super.key, required this.steps});
  final List<TimelineStepData> steps;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Steps arrive in the order they happened, which is the point of a
        // timeline — it reads as the chain being walked rather than a list
        // that was already sitting there.
        for (var i = 0; i < steps.length; i++)
          EntranceIn(
            index: i,
            offset: 10,
            child: _buildStep(steps[i], isLast: i == steps.length - 1),
          ),
      ],
    );
  }

  Widget _buildStep(TimelineStepData step, {required bool isLast}) {
    final color = step.done ? AppColors.green : AppColors.forest;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 2),
                ),
                child: const Center(
                  child: AppIcon(
                    AppIcons.check,
                    size: 12,
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                ),
              ),
              if (!isLast) Expanded(child: Container(width: 2, color: color)),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    step.when,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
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

class ChainStepData {
  const ChainStepData({
    required this.stage,
    required this.who,
    required this.when,
  });
  final String stage;
  final String who;
  final String when;
}

/// Simpler dot timeline used for the serial "chain of custody" lookup.
class ChainTimeline extends StatelessWidget {
  const ChainTimeline({super.key, required this.steps});
  final List<ChainStepData> steps;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Steps arrive in the order they happened, which is the point of a
        // timeline — it reads as the chain being walked rather than a list
        // that was already sitting there.
        for (var i = 0; i < steps.length; i++)
          EntranceIn(
            index: i,
            offset: 10,
            child: _buildStep(steps[i], isLast: i == steps.length - 1),
          ),
      ],
    );
  }

  Widget _buildStep(ChainStepData step, {required bool isLast}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 5),
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: AppColors.forest,
                  shape: BoxShape.circle,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(width: 2, color: const Color(0xFFD6D3DA)),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.stage.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    step.who,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    step.when,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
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
