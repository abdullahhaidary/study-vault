import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/theme/app_spacing.dart';
import '../../pdf_ai_materials/domain/pdf_ai_material_models.dart';
import '../../pdf_ai_materials/presentation/pdf_ai_material_reader_screen.dart';
import '../data/materials_providers.dart';
import 'lesson_summary_screen.dart';
import 'pdf_study_screen.dart';

/// What the video player should overlay on top of itself.
sealed class VideoCompanionTarget {
  const VideoCompanionTarget();
}

final class VideoCompanionPdf extends VideoCompanionTarget {
  const VideoCompanionPdf({
    required this.materialId,
    required this.title,
    required this.filePath,
  });

  final String materialId;
  final String title;
  final String filePath;
}

final class VideoCompanionAi extends VideoCompanionTarget {
  const VideoCompanionAi({
    required this.materialId,
    required this.pdfTitle,
    required this.filePath,
    required this.type,
  });

  final String materialId;
  final String pdfTitle;
  final String filePath;
  final PdfAiMaterialType type;
}

final class VideoCompanionLessonSummary extends VideoCompanionTarget {
  const VideoCompanionLessonSummary({
    required this.lessonId,
    required this.lessonName,
  });

  final String lessonId;
  final String lessonName;
}

/// Pick a lesson PDF, AI study material, or the lesson summary without leaving
/// the video route (so playback can pause and resume underneath).
Future<VideoCompanionTarget?> pickVideoLessonCompanion(
  BuildContext context, {
  required String lessonId,
}) {
  return showModalBottomSheet<VideoCompanionTarget>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _VideoLessonCompanionSheet(lessonId: lessonId),
  );
}

Widget buildVideoCompanionPage(VideoCompanionTarget target) {
  return switch (target) {
    VideoCompanionPdf(
      :final materialId,
      :final title,
      :final filePath,
    ) =>
      PdfStudyScreen(
        resourceId: materialId,
        title: title,
        filePath: filePath,
      ),
    VideoCompanionAi(
      :final materialId,
      :final pdfTitle,
      :final filePath,
      :final type,
    ) =>
      PdfAiMaterialReaderScreen(
        materialId: materialId,
        pdfTitle: pdfTitle,
        filePath: filePath,
        type: type,
      ),
    VideoCompanionLessonSummary(:final lessonId, :final lessonName) =>
      LessonSummaryScreen(
        args: LessonSummaryArgs(lessonId: lessonId, lessonName: lessonName),
      ),
  };
}

/// Tests can swap this for a stub page so pause/resume is checked without
/// spinning up the real PDF reader.
@visibleForTesting
Widget Function(VideoCompanionTarget target)? debugVideoCompanionPageBuilder;

Widget resolveVideoCompanionPage(VideoCompanionTarget target) {
  return (debugVideoCompanionPageBuilder ?? buildVideoCompanionPage)(target);
}

class _VideoLessonCompanionSheet extends ConsumerWidget {
  const _VideoLessonCompanionSheet({required this.lessonId});

  final String lessonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final materialsAsync = ref.watch(materialsForLessonProvider(lessonId));

    return materialsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Text('Could not load lesson materials.'),
      ),
      data: (materials) {
        final pdfs = [
          for (final material in materials)
            if (isPdfMimeType(material.mimeType)) material,
        ];
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(
                title: Text('While watching'),
                subtitle: Text(
                  'Opens on top of the video. Close with × to keep watching.',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.summarize_outlined),
                title: const Text('Lesson Summary'),
                subtitle: const Text('Editable summary for the whole lesson'),
                onTap: () async {
                  final lesson =
                      await ref.read(databaseProvider).getLessonById(lessonId);
                  if (!context.mounted) return;
                  Navigator.pop(
                    context,
                    VideoCompanionLessonSummary(
                      lessonId: lessonId,
                      lessonName: lesson?.name ?? 'Lesson',
                    ),
                  );
                },
              ),
              if (pdfs.isEmpty)
                const ListTile(
                  title: Text('No PDFs in this lesson yet'),
                  subtitle: Text('Attach a PDF from the lesson page.'),
                )
              else
                for (final pdf in pdfs) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.picture_as_pdf_outlined),
                    title: Text(pdf.title),
                    subtitle: const Text('Open the PDF'),
                    onTap: () async {
                      final path = await materialAbsolutePath(pdf);
                      if (!context.mounted) return;
                      Navigator.pop(
                        context,
                        VideoCompanionPdf(
                          materialId: pdf.id,
                          title: pdf.title,
                          filePath: path,
                        ),
                      );
                    },
                  ),
                  for (final type in PdfAiMaterialType.values)
                    ListTile(
                      contentPadding: const EdgeInsetsDirectional.only(
                        start: 72,
                        end: 16,
                      ),
                      leading: const Icon(Icons.auto_stories_outlined),
                      title: Text(type.shortName),
                      subtitle: Text(type.description),
                      onTap: () async {
                        final path = await materialAbsolutePath(pdf);
                        if (!context.mounted) return;
                        Navigator.pop(
                          context,
                          VideoCompanionAi(
                            materialId: pdf.id,
                            pdfTitle: pdf.title,
                            filePath: path,
                            type: type,
                          ),
                        );
                      },
                    ),
                ],
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}
