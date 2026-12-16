import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'fullscreen_image_viewer.dart';

/// Fetches and remembers profile pictures so every badge in the app can show
/// one without each owning a download. The app state installs [loader] at
/// start-up; pictures are keyed by their storage path, which changes whenever a
/// new one is uploaded, so a cached entry never goes stale.
class AvatarImages {
  AvatarImages._();

  static Future<Uint8List?> Function(String path)? loader;
  static final Map<String, Future<Uint8List?>> _cache = {};

  static Future<Uint8List?> load(String path) {
    final fetch = loader;
    if (fetch == null) return Future.value(null);
    return _cache.putIfAbsent(path, () async {
      final bytes = await fetch(path);
      // A failed download is not remembered, so the next build retries it.
      if (bytes == null) _cache.remove(path);
      return bytes;
    });
  }
}

/// A profile picture clipped to [shape], showing [fallback] (the initials)
/// while it loads, when there is none, and if it cannot be fetched.
class AvatarPhoto extends StatelessWidget {
  const AvatarPhoto({
    super.key,
    required this.path,
    required this.fallback,
    this.circle = false,
    this.radius = 10,
    this.expandable = false,
  });

  /// Tapping the loaded picture opens it full screen.
  final bool expandable;

  final String? path;
  final Widget fallback;
  final bool circle;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = path;
    if (p == null || p.isEmpty) return fallback;
    return FutureBuilder<Uint8List?>(
      future: AvatarImages.load(p),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return fallback;
        final image = Image.memory(
          bytes,
          key: ValueKey(p),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
        );
        final clipped = circle
            ? ClipOval(child: image)
            : ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: image,
              );
        if (!expandable) return clipped;
        return GestureDetector(
          onTap: () => showFullScreenImage(context, bytes),
          child: clipped,
        );
      },
    );
  }
}
