import 'package:flutter/material.dart';
import '../models/trace.dart';
import '../theme/app_theme.dart';
import '../util/dates.dart';

/// Explains a warranty swap from whichever side the serial is on:
///
/// * the old (faulty) unit — "already replaced, cover moved to X"
/// * the new unit — "replacement for X"
///
/// The linked serial is tappable so the other unit's details are one tap
/// away.
class ReplacementLinkNote extends StatelessWidget {
  const ReplacementLinkNote({
    super.key,
    required this.trace,
    this.onCheckSerial,
  });

  final SerialTrace trace;
  final ValueChanged<String>? onCheckSerial;

  @override
  Widget build(BuildContext context) {
    final notes = <Widget>[];
    if (trace.isReplaced) {
      final when = trace.replacedOn == null
          ? ''
          : ' on ${formatLongDate(trace.replacedOn!)}';
      notes.add(
        _Note(
          color: AppColors.orange,
          title: 'Already replaced',
          body: trace.replacedBy == null
              ? 'This unit was swapped out under warranty$when, so it cannot '
                    'be replaced again.'
              : 'This unit was swapped for ${trace.replacedBy}$when. The '
                    'warranty below now covers the new unit, so this one '
                    'cannot be replaced again.',
          linkSerial: trace.replacedBy,
          linkLabel: 'View new unit',
          onCheckSerial: onCheckSerial,
        ),
      );
    }
    if (trace.isReplacement) {
      final when = trace.replacedFromOn == null
          ? ''
          : ' on ${formatLongDate(trace.replacedFromOn!)}';
      notes.add(
        _Note(
          color: AppColors.forest,
          title: 'Replacement unit',
          body:
              'Given to the farmer in place of faulty unit '
              '${trace.replacedFrom}$when. It keeps the original warranty.',
          linkSerial: trace.replacedFrom,
          linkLabel: 'View old unit',
          onCheckSerial: onCheckSerial,
        ),
      );
    }
    if (notes.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: [
          for (final (i, n) in notes.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            n,
          ],
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({
    required this.color,
    required this.title,
    required this.body,
    this.linkSerial,
    required this.linkLabel,
    this.onCheckSerial,
  });

  final Color color;
  final String title;
  final String body;
  final String? linkSerial;
  final String linkLabel;
  final ValueChanged<String>? onCheckSerial;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        border: Border.all(color: color.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textPrimary,
              height: 1.5,
            ),
          ),
          if (linkSerial != null && onCheckSerial != null) ...[
            const SizedBox(height: 6),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onCheckSerial!(linkSerial!),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  '$linkLabel · $linkSerial →',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
