import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/widgets/transient_snack_bar.dart';
import '../data/video_import.dart';

Future<void> addLessonVideos(
  BuildContext context,
  WidgetRef ref, {
  required String lessonId,
}) async {
  final db = ref.read(databaseProvider);
  final navigator = Navigator.of(context, rootNavigator: true);
  final progress = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text('Adding videos…'),
        content: LinearProgressIndicator(),
      ),
    ),
  );
  unawaited(navigator.push(progress));
  String message;
  FilePickerResult? result;
  try {
    result = await FilePicker.platform.pickFiles(
      type: FileType.video,
      allowMultiple: true,
      withData: false,
      allowCompression: false,
      dialogTitle: 'Add videos',
    );
    if (!context.mounted || result == null) return;
    if (result.files.isEmpty) {
      throw const FormatException('Could not read the selected videos.');
    }
    if (result.files.any((file) => file.size > 256 * 1024 * 1024)) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Add large videos?'),
          content: const Text(
            'This selection includes a video over 256 MiB. You can watch it '
            'offline, but cloud sync for this library will fail while it contains '
            'files over that limit.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add anyway'),
            ),
          ],
        ),
      );
      if (proceed != true || !context.mounted) return;
    }
    await importLessonVideos(db, lessonId: lessonId, files: result.files);
    message = result.count == 1
        ? 'Video added'
        : '${result.count} videos added';
    result = null;
  } on FormatException catch (error) {
    message = error.message;
  } on FileSystemException {
    message = 'Could not save the videos. Check file access and free storage.';
  } catch (_) {
    message = 'Could not add videos. Please select the files again.';
  } finally {
    if (progress.isActive) navigator.removeRoute(progress);
    if (result != null) await discardVideoCache(result.files);
  }
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(TransientSnackBar(content: Text(message)));
  }
}
