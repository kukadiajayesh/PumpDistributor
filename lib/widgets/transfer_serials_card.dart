import 'package:flutter/material.dart';
import '../models/transfer.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'inputs.dart';

/// Every serial in a transfer, with a search box that narrows the list as the
/// user types. Long lists are shown a page at a time so a transfer of
/// thousands of units stays smooth.
class TransferSerialsCard extends StatefulWidget {
  const TransferSerialsCard({super.key, required this.transfer});
  final TransferRecord transfer;

  @override
  State<TransferSerialsCard> createState() => _TransferSerialsCardState();
}

class _TransferSerialsCardState extends State<TransferSerialsCard> {
  static const _page = 300;

  final _search = TextEditingController();
  late List<String> _all = widget.transfer.allSerials();
  String _query = '';
  int _shown = _page;

  @override
  void didUpdateWidget(TransferSerialsCard old) {
    super.didUpdateWidget(old);
    if (old.transfer.id != widget.transfer.id) {
      _all = widget.transfer.allSerials();
      _search.clear();
      _query = '';
      _shown = _page;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = _query.isEmpty
        ? _all
        : [
            for (final s in _all)
              if (s.contains(_query)) s,
          ];
    final visible = matches.length > _shown
        ? matches.sublist(0, _shown)
        : matches;
    final hidden = matches.length - visible.length;
    return SizedBox(
      width: double.infinity,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PlainField(
              controller: _search,
              placeholder: 'Search serial number',
              mono: true,
              height: 46,
              keyboardType: TextInputType.number,
              onChanged: (v) => setState(() {
                _query = v.trim();
                _shown = _page;
              }),
            ),
            const SizedBox(height: 10),
            Text(
              _query.isEmpty
                  ? '${_all.length} serials'
                  : '${matches.length} of ${_all.length} serials match',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            if (matches.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No serial in this transfer matches.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in visible)
                    SerialChip(text: s, borderColor: Colors.transparent),
                ],
              ),
            if (hidden > 0) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => setState(() => _shown += _page),
                child: Text(
                  'Show ${hidden < _page ? hidden : _page} more '
                  '($hidden not shown)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.gold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
