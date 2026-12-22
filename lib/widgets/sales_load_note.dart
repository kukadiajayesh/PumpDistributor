import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

/// Sits under the search field of a sales list and says when the list is not
/// complete: older sales are still loading, or could not be loaded. Without
/// it a search over half the sales reads as a final "no matches".
class SalesLoadNote extends StatelessWidget {
  const SalesLoadNote({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final narrowed = state.q.trim().isNotEmpty || state.salesFiltersActive;
    final failed = state.olderSalesFailed && !state.loadingAllSales;
    if (!failed && !(narrowed && state.loadingAllSales)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              failed
                  ? 'Older sales could not be loaded, so some may be missing.'
                  : 'Still looking through older sales…',
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: failed ? AppColors.redDark : AppColors.textSecondary,
              ),
            ),
          ),
          if (failed)
            TextButton(
              onPressed: state.loadAllSales,
              child: const Text(
                'Try again',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.gold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
