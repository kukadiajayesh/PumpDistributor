import 'package:flutter/material.dart';
import '../../models/product_type.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';

/// Admin's product-type catalogue: list, add, edit and delete. Every serial
/// range in a sale is tagged with one of these.
class AdminProductTypesScreen extends StatelessWidget with PinnedHeaderScreen {
  const AdminProductTypesScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final types = state.productTypes;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(
        title: 'Product types',
        subtitle: '${types.length} ${types.length == 1 ? 'type' : 'types'}',
        onBack: state.back,
      ),
      body: Column(
        children: [
          Expanded(
            child: types.isEmpty
                ? const EmptyState(
                    icon: AppIcons.package,
                    title: 'No product types yet',
                    body:
                        'Add a product type before sending stock — every '
                        'serial range needs one.',
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    children: [
                      for (final (i, t) in types.indexed)
                        EntranceIn(
                          key: ValueKey(t.code),
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _TypeRow(
                              type: t,
                              onEdit: () => _openForm(context, existing: t),
                              onDelete: () => _confirmDelete(context, t),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: PrimaryPillButton(
              label: 'Add product type',
              onPressed: () => _openForm(context),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openForm(BuildContext context, {ProductType? existing}) {
    return showDialog<void>(
      context: context,
      builder: (_) => _TypeFormDialog(state: state, existing: existing),
    );
  }

  Future<void> _confirmDelete(BuildContext context, ProductType type) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete product type?'),
        content: Text(
          '“${type.label}” will be removed. A type that is already used by '
          'pumps or sales cannot be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.red),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await state.deleteProductType(type.code);
  }
}

class _TypeRow extends StatelessWidget {
  const _TypeRow({
    required this.type,
    required this.onEdit,
    required this.onDelete,
  });

  final ProductType type;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.pageBackground,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.forest.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const AppIcon(
              AppIcons.package,
              size: 18,
              color: AppColors.forest,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  type.label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (type.specLabel.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    type.specLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 20),
            color: AppColors.forest,
          ),
          IconButton(
            tooltip: 'Delete',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline, size: 20),
            color: AppColors.red,
          ),
        ],
      ),
    );
  }
}

class _TypeFormDialog extends StatefulWidget {
  const _TypeFormDialog({required this.state, this.existing});
  final AppState state;
  final ProductType? existing;

  @override
  State<_TypeFormDialog> createState() => _TypeFormDialogState();
}

class _TypeFormDialogState extends State<_TypeFormDialog> {
  late final TextEditingController _label, _hp, _stages;
  String _error = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    _label = TextEditingController(text: t?.label ?? '');
    final hp = t?.hp;
    _hp = TextEditingController(
      text: hp == null
          ? ''
          : (hp == hp.roundToDouble() ? hp.toInt().toString() : '$hp'),
    );
    _stages = TextEditingController(text: t?.stages?.toString() ?? '');
  }

  @override
  void dispose() {
    _label.dispose();
    _hp.dispose();
    _stages.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final label = _label.text.trim();
    final hpText = _hp.text.trim();
    final stagesText = _stages.text.trim();
    final hp = hpText.isEmpty ? null : double.tryParse(hpText);
    final stages = stagesText.isEmpty ? null : int.tryParse(stagesText);
    if (label.isEmpty) {
      setState(() => _error = 'Enter a name for the product type.');
      return;
    }
    if (hpText.isNotEmpty && hp == null) {
      setState(() => _error = 'HP must be a number, e.g. 1.5');
      return;
    }
    if (stagesText.isNotEmpty && stages == null) {
      setState(() => _error = 'Stages must be a whole number.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final err = await widget.state.saveProductType(
      code: widget.existing?.code,
      label: label,
      hp: hp,
      stages: stages,
    );
    if (!mounted) return;
    if (err == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return AlertDialog(
      backgroundColor: Colors.white,
      title: Text(editing ? 'Edit product type' : 'New product type'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LabeledField(
                label: 'Name',
                controller: _label,
                placeholder: 'V4 · 1.5 HP · 12 stage',
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: LabeledField(
                      label: 'HP · optional',
                      controller: _hp,
                      placeholder: '1.5',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LabeledField(
                      label: 'Stages · optional',
                      controller: _stages,
                      placeholder: '12',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              if (_error.isNotEmpty) ...[
                const SizedBox(height: 12),
                ErrorBanner(message: _error),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}
