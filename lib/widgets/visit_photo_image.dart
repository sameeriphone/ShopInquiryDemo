import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Renders a persisted shop-front photo safely across mobile, desktop, web, and tests.
class VisitPhotoImage extends StatelessWidget {
  const VisitPhotoImage({
    super.key,
    required this.photoPath,
    this.fit = BoxFit.cover,
  });

  final String photoPath;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb ||
        photoPath.startsWith('http://') ||
        photoPath.startsWith('https://') ||
        photoPath.startsWith('blob:')) {
      return Image.network(
        photoPath,
        fit: fit,
        errorBuilder: (_, _, _) => const _PhotoFallback(),
      );
    }

    final file = File(photoPath);
    if (!file.existsSync()) {
      return const _PhotoFallback();
    }

    return Image.file(
      file,
      fit: fit,
      errorBuilder: (_, _, _) => const _PhotoFallback(),
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF3F4F6),
      alignment: Alignment.center,
      child: const Icon(
        Icons.storefront_outlined,
        color: Color(0xFF9CA3AF),
        size: 28,
      ),
    );
  }
}

