import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Copies picked shop-front photos into durable app storage so they survive restarts.
class PhotoStorage {
  Future<String> persistPickedPhoto(XFile source, String visitId) async {
    if (kIsWeb) {
      return source.path;
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(docsDir.path, 'visit_photos'));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }

    final ext = p.extension(source.path).isNotEmpty ? p.extension(source.path) : '.jpg';
    final targetPath = p.join(photosDir.path, '$visitId$ext');
    final bytes = await source.readAsBytes();
    await File(targetPath).writeAsBytes(bytes, flush: true);
    return targetPath;
  }
}

