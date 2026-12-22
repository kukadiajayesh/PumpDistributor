import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'fullscreen_image_viewer.dart';

/// Dashed-border upload tile (TAKE PHOTO / UPLOAD FILE / photo evidence).
///
/// [icon] is a widget because the design's badge is not always a glyph — the
/// "UPLOAD FILE" tile puts the literal text "PDF" in the same 30px square.
class UploadTile extends StatelessWidget {
  const UploadTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor = AppColors.gold,
    this.iconBg,
  });

  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;
  final Color? iconBg;

  @override
  Widget build(BuildContext context) {
    return TapScale(
      child: Material(
        color: AppColors.fieldFill,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.md),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            height: 104,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(
                color: const Color(0xFFC7C7C7),
                style: BorderStyle.solid,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: iconBg ?? iconColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Center(
                    child: IconTheme(
                      data: IconThemeData(color: iconColor),
                      child: icon,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Attached-file preview row with a clear (X) button.
class AttachedFileTile extends StatelessWidget {
  const AttachedFileTile({
    super.key,
    required this.name,
    required this.meta,
    required this.onClear,
    this.previewBytes,
  });
  final String name;
  final String meta;
  final VoidCallback onClear;

  /// Real image bytes to show as the thumbnail instead of the empty grey
  /// box — used by the transfer invoice attach flow, which (unlike the
  /// sales flow's mocked filename) has an actual picked/compressed photo
  /// on hand.
  final Uint8List? previewBytes;

  @override
  Widget build(BuildContext context) {
    // The tile appears the moment a file is picked, in place of the two upload
    // squares — it should arrive rather than simply be there.
    return EntranceIn(
      offset: 10,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Material(
                color: AppColors.pageBackground,
                child: InkWell(
                  onTap: previewBytes == null
                      ? null
                      : () => showFullScreenImage(context, previewBytes!),
                  child: SizedBox(
                    width: 48,
                    height: 56,
                    child: previewBytes == null
                        ? null
                        : Image.memory(
                            previewBytes!,
                            // Keyed on the bytes: a new photo is never shown
                            // as the one picked before it.
                            key: ObjectKey(previewBytes),
                            fit: BoxFit.cover,
                            gaplessPlayback: false,
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            TapScale(
              scale: 0.9,
              child: Material(
                color: AppColors.pageBackground,
                shape: const CircleBorder(),
                child: Semantics(
                  button: true,
                  label: 'Remove photo',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onClear,
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: AppIcon(
                        AppIcons.close,
                        size: 16,
                        color: AppColors.red,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Take a photo of the invoice" section shared by the two new-transfer
/// screens (admin -> distributor, distributor -> dealer). Unlike the sales
/// flow's mocked `UploadTile`s, [onTakePhoto]/[onChoosePhoto] do a real
/// pick/capture + compress + upload (see `AppState._pickCompressAndUpload`),
/// so this also renders a busy state and surfaces upload errors.
class InvoiceAttachSection extends StatelessWidget {
  const InvoiceAttachSection({
    super.key,
    required this.invoiceBytes,
    required this.invoiceMeta,
    required this.attaching,
    required this.error,
    required this.onTakePhoto,
    required this.onChoosePhoto,
    required this.onClear,
    this.photoName = 'Invoice photo',
  });

  /// What the photo is, for the attached tile and the source sheet title.
  final String photoName;

  /// The cropped, compressed photo, held locally — nothing is uploaded to
  /// the `transfer-invoices` bucket until the transfer itself is submitted,
  /// so this is also exactly what's available for the preview below with no
  /// round trip needed.
  final Uint8List? invoiceBytes;
  final String invoiceMeta;
  final bool attaching;
  final String error;
  final VoidCallback onTakePhoto;
  final VoidCallback onChoosePhoto;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final bytes = invoiceBytes;
    if (bytes != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AttachedFileTile(
            name: photoName,
            meta: invoiceMeta,
            onClear: onClear,
            previewBytes: bytes,
          ),
          if (error.isNotEmpty) ...[
            const SizedBox(height: 10),
            ErrorBanner(message: error),
          ],
        ],
      );
    }

    if (attaching) {
      return Container(
        height: 104,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.fieldFill,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: const Color(0xFFC7C7C7)),
        ),
        child: const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            valueColor: AlwaysStoppedAnimation(AppColors.gold),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UploadTile(
          icon: const AppIcon(AppIcons.receipt, size: 16),
          label: 'ADD PHOTO',
          onTap: () => _showSourceSheet(context),
        ),
        if (error.isNotEmpty) ...[
          const SizedBox(height: 10),
          ErrorBanner(message: error),
        ],
      ],
    );
  }

  Future<void> _showSourceSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.md),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SheetDragHandle(),
                const SizedBox(height: 14),
                Text(
                  'Add ${photoName.toLowerCase()}',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                _SheetOption(
                  icon: AppIcons.receipt,
                  label: 'Take photo',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onTakePhoto();
                  },
                ),
                const SizedBox(height: 8),
                _SheetOption(
                  icon: AppIcons.image,
                  label: 'Choose from gallery',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onChoosePhoto();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final LucideGlyph icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TapScale(
      child: Material(
        color: AppColors.fieldFill,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Center(
                    child: AppIcon(icon, size: 15, color: AppColors.gold),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Read-only "Attached invoice" card for a transfer's detail screen — the
/// sender's own (`admin_transfer_detail_screen.dart`) and the receiver's
/// (`incoming_transfer_detail_screen.dart`), both. Renders nothing when
/// there's no invoice on the transfer.
class InvoiceImageCard extends StatelessWidget {
  const InvoiceImageCard({
    super.key,
    required this.invoicePath,
    required this.loadImage,
    this.title = 'Attached invoice',
  });

  final String title;
  final String? invoicePath;
  final Future<Uint8List?> Function(String path) loadImage;

  @override
  Widget build(BuildContext context) {
    final path = invoicePath;
    if (path == null || path.isEmpty) return const SizedBox.shrink();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EyebrowLabel(title),
          const SizedBox(height: 10),
          FutureBuilder<Uint8List?>(
            future: loadImage(path),
            builder: (context, snapshot) {
              final bytes = snapshot.data;
              return ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                child: Material(
                  color: const Color(0xFFF2F0F4),
                  child: InkWell(
                    onTap: bytes == null
                        ? null
                        : () => showFullScreenImage(context, bytes),
                    child: Container(
                      height: 180,
                      width: double.infinity,
                      alignment: Alignment.center,
                      child: snapshot.connectionState != ConnectionState.done
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                              ),
                            )
                          : bytes == null
                          ? const Text(
                              "Couldn't load the invoice.",
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            )
                          : Image.memory(
                              bytes,
                              key: ObjectKey(bytes),
                              fit: BoxFit.contain,
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// iOS-style toggle switch pill used for the fingerprint sign-in setting.
class TogglePill extends StatelessWidget {
  const TogglePill({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
  });
  final bool value;

  /// What it switches, read out by screen readers.
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      toggled: value,
      label: label,
      child: GestureDetector(
        onTap: onChanged,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 44,
          height: 26,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: value ? AppColors.gold : const Color(0xFFD8D8DC),
            borderRadius: BorderRadius.circular(30),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 180),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
