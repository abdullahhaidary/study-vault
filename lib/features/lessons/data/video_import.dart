import 'dart:io';

import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/storage/material_storage.dart';
import 'material_mime.dart';

Future<String?> _androidPickerCache() async {
  if (!Platform.isAndroid) return null;
  return p.join((await getTemporaryDirectory()).path, 'file_picker');
}

/// Drop only the picker's private copies after a cancelled or failed import.
Future<void> discardVideoCache(List<PlatformFile> files) async {
  final cache = await _androidPickerCache();
  if (cache == null) return;
  for (final picked in files) {
    final path = picked.path;
    if (path == null || !p.isWithin(cache, p.normalize(path))) continue;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Android can reclaim any remaining cache files.
    }
  }
}

/// Save an ordered selection together. Copy before opening a write transaction
/// so a large video doesn't hold the database lock.
Future<void> importLessonVideos(
  AppDatabase db, {
  required String lessonId,
  required List<PlatformFile> files,
}) async {
  if (files.isEmpty) return;
  if (await db.getLessonById(lessonId) == null) {
    throw const FormatException('This lesson no longer exists.');
  }
  final directory = await MaterialStorage.lessonDir(lessonId);
  final pickerCache = await _androidPickerCache();
  final targets = <File>[];
  final rows = <LessonMaterialsCompanion>[];
  try {
    for (final picked in files) {
      final name = p.basename(picked.name).trim();
      final extension = p.extension(name).toLowerCase();
      final mime = videoMimeTypes[extension];
      if (mime == null) {
        throw FormatException(
          'Unsupported video format for “$name”. Try MP4 or WebM.',
        );
      }
      final path = picked.path;
      if (path == null || picked.size == 0) {
        throw FormatException('Cannot read “$name”. Select a nonempty video.');
      }
      final id = const Uuid().v4();
      final storedName = '$id$extension';
      final source = File(path);
      final target = File(p.join(directory.path, storedName));
      targets.add(target);
      // Android's picker already copied the original to our private cache.
      // Moving just that copy avoids holding two large copies on the phone.
      if (pickerCache != null && p.isWithin(pickerCache, p.normalize(path))) {
        await source.rename(target.path);
      } else {
        await source.copy(target.path);
      }
      if (await target.length() != picked.size) {
        throw FormatException(
          'The size of “$name” changed. Please select it again.',
        );
      }
      final now = DateTime.now();
      rows.add(
        LessonMaterialsCompanion.insert(
          id: id,
          lessonId: lessonId,
          title: name,
          originalFileName: name,
          storedFileName: storedName,
          mimeType: Value(mime),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    await db.transaction(() async {
      if (await db.getLessonById(lessonId) == null) {
        throw const FormatException('This lesson no longer exists.');
      }
      var order = await db.nextMaterialSortOrder(lessonId);
      for (final row in rows) {
        await db.insertLessonMaterial(row.copyWith(sortOrder: Value(order++)));
      }
    });
  } catch (_) {
    for (final target in targets) {
      try {
        if (await target.exists()) await target.delete();
      } on FileSystemException {
        // Continue cleaning the other files and report the original failure.
      }
    }
    rethrow;
  }
}
