import '../../search/presentation/search_screen.dart';
import '../../search/domain/study_search_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/transient_snack_bar.dart';
import '../../../app/routes.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/built_in_data.dart';
import '../../../core/navigation/library_reorder.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/confirm_delete_dialog.dart';
import '../../../core/widgets/detail_scaffold.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/group_section.dart';
import '../../../core/widgets/library_design.dart';
import '../../../core/widgets/section_header.dart';
import '../../ai_chat/domain/ai_chat_models.dart';
import '../../ai_chat/presentation/widgets/ai_discussions_section.dart';
import '../../ai_questions/presentation/question_sets_screen.dart';
import '../../classes/data/classes_providers.dart';
import '../../favorites/presentation/favorite_star_button.dart';
import '../../flashcards/data/flashcards_providers.dart';
import '../../flashcards/presentation/flashcards_list_screen.dart';
import '../../interactive_html/data/interactive_html_repository.dart';
import '../../interactive_html/presentation/add_html_page.dart';
import '../../notes/presentation/notes_list_section.dart';
import '../../pdf_ai_materials/presentation/pdf_ai_materials_sheet.dart';
import '../data/bookmarks_providers.dart';
import '../data/lesson_progress_providers.dart';
import '../domain/lesson_progress.dart';
import '../../study_review/domain/review_models.dart';
import '../../study_review/presentation/review_entry_button.dart';
import '../../study_schedule/data/study_schedule_providers.dart';
import '../../study_schedule/domain/schedule_day.dart';
import '../../study_schedule/presentation/lesson_schedule_tile.dart';
import '../../study_schedule/presentation/study_schedule_screen.dart';
import '../../subjects/data/subjects_providers.dart';
import '../../../core/navigation/study_navigator.dart';
import '../data/lessons_providers.dart';
import '../data/materials_providers.dart';
import 'add_lesson_videos.dart';
import 'create_lesson_dialog.dart';
import 'create_markdown_material_dialog.dart';
import 'download_lesson_material.dart';
import 'lesson_images_screen.dart';
import 'lesson_summary_screen.dart';
import 'widgets/lesson_pdf_preview.dart';

/// Lesson page for attaching and opening local study materials.
class LessonDetailsScreen extends ConsumerWidget {
  const LessonDetailsScreen({super.key, required this.lessonId});

  final String lessonId;

  Future<void> _attachPdf(BuildContext context, WidgetRef ref) async {
    try {
      final material = await attachPdfToLesson(ref, lessonId: lessonId);
      if (material != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          TransientSnackBar(content: Text('Attached ${material.title}')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          TransientSnackBar(content: Text('Could not attach PDF: $error')),
        );
      }
    }
  }

  Future<void> _attachMarkdown(BuildContext context, WidgetRef ref) async {
    try {
      final material = await showCreateMarkdownMaterialDialog(
        context,
        lessonId: lessonId,
      );
      if (material != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          TransientSnackBar(content: Text('Added ${material.title}')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          TransientSnackBar(
            content: Text('Could not add text document: $error'),
          ),
        );
      }
    }
  }

  Future<void> _showAttachOptions(BuildContext context, WidgetRef ref) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Attach PDF'),
              subtitle: const Text('Import a PDF file'),
              onTap: () => Navigator.pop(context, 'pdf'),
            ),
            ListTile(
              leading: const Icon(Icons.video_library_outlined),
              title: const Text('Add videos'),
              subtitle: const Text('Choose one or more videos to save offline'),
              onTap: () => Navigator.pop(context, 'videos'),
            ),
            ListTile(
              leading: const Icon(Icons.article_outlined),
              title: const Text('Add text document'),
              subtitle: const Text('Paste markdown or plain text'),
              onTap: () => Navigator.pop(context, 'markdown'),
            ),
            ListTile(
              leading: const Icon(Icons.web_outlined),
              title: const Text('Import interactive HTML'),
              subtitle: const Text(
                'An .html page, or a .zip with its scripts and images',
              ),
              onTap: () => Navigator.pop(context, 'html-file'),
            ),
            ListTile(
              leading: const Icon(Icons.code),
              title: const Text('Paste interactive HTML'),
              subtitle: const Text('Paste a page generated by ChatGPT'),
              onTap: () => Navigator.pop(context, 'html-paste'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    if (choice == 'pdf') {
      await _attachPdf(context, ref);
    } else if (choice == 'videos') {
      await addLessonVideos(context, ref, lessonId: lessonId);
    } else if (choice == 'markdown') {
      await _attachMarkdown(context, ref);
    } else if (choice == 'html-file' || choice == 'html-paste') {
      await _attachHtml(context, ref, paste: choice == 'html-paste');
    }
  }

  Future<void> _attachHtml(
    BuildContext context,
    WidgetRef ref, {
    required bool paste,
  }) async {
    try {
      final material = paste
          ? await showPasteHtmlDialog(context, lessonId: lessonId)
          : await importInteractiveHtmlFile(ref, lessonId: lessonId);
      if (material != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          TransientSnackBar(content: Text('Added ${material.title}')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          TransientSnackBar(content: Text('Could not add the page: $error')),
        );
      }
    }
  }

  Future<void> _openMaterial(
    BuildContext context,
    LessonMaterial material, {
    int? initialPage,
  }) async {
    final path = await materialAbsolutePath(material);
    if (!context.mounted) return;

    await Navigator.of(context).pushNamed(
      StudyNavigator.studyRouteForMime(material.mimeType),
      arguments: {
        'resourceId': material.id,
        'title': material.title,
        'filePath': path,
        'lessonId': material.lessonId,
        if (initialPage != null) 'initialPage': initialPage.toString(),
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    LessonMaterial material,
  ) async {
    final kind = materialKindLabel(material.mimeType);
    final hasPersian =
        ref.read(materialPersianVariantProvider(material.id)).valueOrNull !=
        null;
    final confirmed = await confirmDelete(
      context,
      title: 'Remove $kind?',
      message: isVideoMimeType(material.mimeType)
          ? 'Remove the saved copy of “${material.title}” from this lesson?'
          : '"${material.title}" will be removed from this lesson and deleted '
                'from local StudyDesk storage. Study Pins, AI materials, and '
                'quizzes for this attachment will also be removed.'
                '${hasPersian ? ' Its Persian PDF companion will be removed too.' : ''}',
      confirmLabel: 'Remove',
    );
    if (!confirmed) return;
    await deleteLessonMaterial(ref, material: material);
    if (isInteractiveHtmlMimeType(material.mimeType)) {
      await ref
          .read(interactiveHtmlRepositoryProvider)
          .files
          .clear(material.id);
    }
  }

  Future<void> _attachPersianPdf(
    BuildContext context,
    WidgetRef ref,
    LessonMaterial material,
  ) async {
    try {
      final persian = await attachPersianPdfToMaterial(ref, original: material);
      if (persian != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const TransientSnackBar(
            content: Text(
              'Persian PDF attached. Open the PDF and use EN | فا to switch.',
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          TransientSnackBar(
            content: Text('Could not attach Persian PDF: $error'),
          ),
        );
      }
    }
  }

  Future<void> _removePersianPdf(
    BuildContext context,
    WidgetRef ref,
    LessonMaterial material,
  ) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Remove Persian PDF?',
      message:
          'The Persian companion for "${material.title}" will be deleted. '
          'The original PDF stays.',
      confirmLabel: 'Remove',
    );
    if (!confirmed) return;
    await deletePersianVariant(ref, original: material);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const TransientSnackBar(content: Text('Persian PDF removed.')),
      );
    }
  }

  Future<void> _confirmDeleteLesson(
    BuildContext context,
    WidgetRef ref,
    Lesson lesson,
  ) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Delete lesson?',
      message:
          '"${lesson.name}" and all of its PDFs, text documents, images, videos, '
          'notes, pins, flashcards, and quizzes will be permanently deleted.',
    );
    if (!confirmed || !context.mounted) return;
    Navigator.of(context).pop();
    await deleteLesson(ref, lessonId: lesson.id);
  }

  Future<void> _openAiStudyMaterials(
    BuildContext context,
    WidgetRef ref,
    List<LessonMaterial> materials,
  ) async {
    final documents = [
      for (final material in materials)
        if (isDocumentMimeType(material.mimeType)) material,
    ];
    if (documents.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const TransientSnackBar(
          content: Text(
            'Attach a PDF or text document to use AI Study Materials.',
          ),
        ),
      );
      return;
    }

    LessonMaterial? selected = documents.length == 1 ? documents.first : null;
    selected ??= await showModalBottomSheet<LessonMaterial>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                'Choose a document',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final doc in documents)
              ListTile(
                leading: Icon(
                  isTextDocumentMimeType(doc.mimeType)
                      ? Icons.article_outlined
                      : Icons.picture_as_pdf_outlined,
                ),
                title: Text(doc.title),
                subtitle: Text(materialKindLabel(doc.mimeType)),
                onTap: () => Navigator.pop(context, doc),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (selected == null || !context.mounted) return;

    final path = await materialAbsolutePath(selected);
    if (!context.mounted) return;
    await showPdfAiMaterialsSheet(
      context,
      materialId: selected.id,
      title: selected.title,
      filePath: path,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessonAsync = ref.watch(lessonByIdProvider(lessonId));
    final materialsAsync = ref.watch(materialsForLessonProvider(lessonId));
    final flashcardCount = ref
        .watch(flashcardCountForLessonProvider(lessonId))
        .valueOrNull;
    final bookmarkCount = ref
        .watch(bookmarkCountForLessonProvider(lessonId))
        .valueOrNull;
    final materials = materialsAsync.valueOrNull ?? const [];
    final imageCount = materials
        .where((m) => isImageMimeType(m.mimeType))
        .length;
    final imageSubtitle = materialsAsync.isLoading
        ? 'Open images'
        : imageCount == 0
        ? 'No images yet'
        : imageCount == 1
        ? '1 image'
        : '$imageCount images';

    return lessonAsync.when(
      loading: () => const Scaffold(body: AppLoading()),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: const AppErrorState(message: 'Could not load this lesson.'),
      ),
      data: (lesson) {
        if (lesson == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const AppErrorState(message: 'Lesson not found'),
          );
        }

        final desktop = AppSpacing.isDesktopLayout(context);
        final subject = desktop
            ? ref.watch(subjectByIdProvider(lesson.subjectId)).valueOrNull
            : null;
        final classItem = subject == null
            ? null
            : ref.watch(classByIdProvider(subject.classId)).valueOrNull;
        final preview = desktop
            ? materials
                  .where((material) => isPdfMimeType(material.mimeType))
                  .firstOrNull
            : null;
        // In the toolbar on desktop; under the lesson name on phones, where
        // the toolbar has no room for it.
        final progressBadge = LessonProgressBadge(
          status: LessonProgressStatus.fromStorage(lesson.progressStatus),
          onSelected: (status) async {
            final added = await setLessonProgress(
              ref,
              lesson: lesson,
              status: status,
            );
            if (!added) return;
            final entry = await ref
                .read(studyScheduleRepositoryProvider)
                .entryFor(lesson.id);
            if (entry == null || !context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              TransientSnackBar(
                content: Text(
                  'Added to your Study Schedule. First review '
                  '${ScheduleDay.relative(entry.dueOn).toLowerCase()} '
                  '(${ScheduleDay.short(entry.dueOn)}).',
                ),
                action: SnackBarAction(
                  label: 'View',
                  onPressed: () => StudyScheduleScreen.open(context),
                ),
              ),
            );
          },
        );
        final materialsBody = _materialsBody(context, ref, materialsAsync);
        final studyTools = _studyTools(
          context,
          ref,
          lesson: lesson,
          materialsAsync: materialsAsync,
          flashcardCount: flashcardCount,
          bookmarkCount: bookmarkCount,
          imageSubtitle: imageSubtitle,
          desktop: desktop,
        );
        final review = ReviewEntryButton(
          scope: ReviewScope(
            type: ReviewScopeType.lesson,
            id: lessonId,
            title: lesson.name,
          ),
        );
        final schedule = LessonScheduleTile(lessonId: lessonId);
        final discussions = AiDiscussionsSection(
          kind: AiContextKind.lesson,
          id: lessonId,
        );

        return DetailScaffold(
          title: lesson.name,
          description: lesson.description,
          libraryAncestors: [
            if (classItem != null)
              (
                title: classItem.name,
                route: AppRoutes.classDetails,
                id: classItem.id,
              ),
            if (subject != null)
              (
                title: subject.name,
                route: AppRoutes.subjectDetails,
                id: subject.id,
              ),
          ],
          actions: [
            IconButton(
              tooltip: 'Search this lesson',
              icon: const Icon(Icons.search),
              onPressed: () => SearchScreen.open(
                context,
                scope: StudySearchScope.lesson(
                  id: lessonId,
                  title: lesson.name,
                ),
              ),
            ),
            if (desktop) progressBadge,
            FavoriteStarButton(
              entityType: FavoriteEntityType.lesson,
              entityId: lessonId,
            ),
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (value) {
                if (value == 'edit') {
                  CreateLessonDialog.show(
                    context,
                    subjectId: lesson.subjectId,
                    existing: lesson,
                  );
                } else if (value == 'import') {
                  Navigator.of(
                    context,
                  ).pushNamed(AppRoutes.manualEntry, arguments: lessonId);
                } else if (value == 'delete') {
                  _confirmDeleteLesson(context, ref, lesson);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit lesson')),
                const PopupMenuItem(
                  value: 'import',
                  child: Text('Import from JSON'),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete lesson',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
          ],
          floatingActionButton: desktop
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _showAttachOptions(context, ref),
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Add attachment'),
                ),
          bodySlivers: desktop
              ? [
                  SliverToBoxAdapter(
                    child: DetailContent(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 64,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (preview != null) ...[
                                  LessonPdfPreview(
                                    key: ValueKey((
                                      preview.id,
                                      preview.storedFileName,
                                    )),
                                    material: preview,
                                    onOpen: (page) => _openMaterial(
                                      context,
                                      preview,
                                      initialPage: page,
                                    ),
                                    onDownload: () => downloadLessonMaterial(
                                      context,
                                      ref,
                                      preview,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                ],
                                const LibraryHeading('Materials', size: 25),
                                materialsBody,
                                const SizedBox(height: AppSpacing.md),
                                review,
                                schedule,
                                discussions,
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            flex: 36,
                            child: Card(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: preview == null
                                      ? 0
                                      : LessonPdfPreview.heightOf(context),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  child: Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            'Study tools',
                                            style: librarySerif(
                                              25,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.onSurface,
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.sm),
                                          studyTools,
                                        ],
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: AppSpacing.xl,
                                        ),
                                        child: FilledButton.icon(
                                          onPressed: () =>
                                              _showAttachOptions(context, ref),
                                          style: FilledButton.styleFrom(
                                            textStyle: librarySerif(16),
                                          ),
                                          icon: const Icon(Icons.attach_file),
                                          label: const Text('Add attachment'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ]
              : [
                  SliverToBoxAdapter(
                    child: DetailContent(
                      bottom: AppSpacing.sm,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: progressBadge,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: DetailContent(bottom: AppSpacing.sm, child: review),
                  ),
                  SliverToBoxAdapter(
                    child: DetailContent(bottom: 0, child: schedule),
                  ),
                  SliverToBoxAdapter(
                    child: DetailContent(
                      bottom: AppSpacing.md,
                      child: discussions,
                    ),
                  ),
                  _ContiguousSliver(
                    children: [
                      const DetailContent(
                        bottom: AppSpacing.xs,
                        child: SectionHeader(title: 'Materials'),
                      ),
                      DetailContent(
                        bottom: AppSpacing.md,
                        child: materialsBody,
                      ),
                    ],
                  ),
                  _ContiguousSliver(
                    children: [
                      const DetailContent(
                        bottom: AppSpacing.xs,
                        child: SectionHeader(title: 'Study tools'),
                      ),
                      DetailContent(bottom: AppSpacing.md, child: studyTools),
                    ],
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 72)),
                ],
        );
      },
    );
  }

  Widget _studyTools(
    BuildContext context,
    WidgetRef ref, {
    required Lesson lesson,
    required AsyncValue<List<LessonMaterial>> materialsAsync,
    required int? flashcardCount,
    required int? bookmarkCount,
    required String imageSubtitle,
    required bool desktop,
  }) {
    return Column(
      children: [
        _StudyToolTile(
          icon: Icons.summarize_outlined,
          title: 'Lesson Summary',
          subtitle: 'An editable summary of the whole lesson',
          onTap: () => LessonSummaryScreen.open(
            context,
            lessonId: lessonId,
            lessonName: lesson.name,
          ),
          trailing: IconButton(
            tooltip: 'Copy summary',
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: () =>
                copyLessonSummary(context, ref, lessonId: lessonId),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        _StudyToolTile(
          icon: Icons.style_outlined,
          title: 'Flashcards',
          subtitle: flashcardCount == null
              ? 'Open flashcards'
              : flashcardCount == 1
              ? '1 card'
              : '$flashcardCount cards',
          onTap: () => Navigator.of(context).pushNamed(
            AppRoutes.flashcardsList,
            arguments: FlashcardsListScope.lesson(
              id: lessonId,
              title: lesson.name,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        _StudyToolTile(
          icon: Icons.image_outlined,
          title: 'Images',
          subtitle: imageSubtitle,
          onTap: () => Navigator.of(context).pushNamed(
            AppRoutes.lessonImages,
            arguments: LessonImagesScope(
              lessonId: lessonId,
              title: lesson.name,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        _StudyToolTile(
          icon: Icons.quiz_outlined,
          title: 'AI Questions',
          subtitle: 'Generated quizzes',
          onTap: () => Navigator.of(context).pushNamed(
            AppRoutes.questionSets,
            arguments: QuestionSetsScope.lesson(
              id: lessonId,
              title: lesson.name,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        _StudyToolTile(
          icon: Icons.library_books_outlined,
          title: 'AI Study Materials',
          subtitle: 'Mental Blueprint · Document Summary · Explanation',
          onTap: () => _openAiStudyMaterials(
            context,
            ref,
            materialsAsync.valueOrNull ?? const [],
          ),
        ),
        SizedBox(height: desktop ? AppSpacing.lg : AppSpacing.xs),
        if (desktop) const Divider(),
        NotesListSection.lesson(lessonId: lessonId, inSidebar: desktop),
        // A count only, so it is shown once there is something to count.
        if (bookmarkCount != null && bookmarkCount > 0) ...[
          const SizedBox(height: AppSpacing.xs),
          _StudyToolTile(
            icon: Icons.bookmark_outline,
            title: 'Bookmarks',
            subtitle: bookmarkCount == 1
                ? '1 bookmark'
                : '$bookmarkCount bookmarks',
            interactive: false,
          ),
        ],
      ],
    );
  }

  Widget _materialsBody(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<LessonMaterial>> materialsAsync,
  ) {
    final theme = Theme.of(context);
    return materialsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: AppLoading(),
      ),
      error: (error, _) =>
          const AppErrorState(message: 'Could not load materials.'),
      data: (materials) {
        final documents = [
          for (final material in materials)
            if (isDocumentMimeType(material.mimeType) ||
                isVideoMimeType(material.mimeType) ||
                isInteractiveHtmlMimeType(material.mimeType))
              material,
        ];
        if (documents.isEmpty) {
          return Text(
            'Add a PDF, video, text document, or interactive HTML page.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (materialIndex, material) in documents.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: _MaterialTile(
                  material: material,
                  onOpen: () => _openMaterial(context, material),
                  onMoveToStart: materialIndex == 0
                      ? null
                      : () => moveLessonMaterial(
                          ref,
                          materials: documents,
                          materialId: material.id,
                          destination: ReorderDestination.start,
                        ),
                  onMoveUp: materialIndex == 0
                      ? null
                      : () => moveLessonMaterial(
                          ref,
                          materials: documents,
                          materialId: material.id,
                          destination: ReorderDestination.previous,
                        ),
                  onMoveDown: materialIndex == documents.length - 1
                      ? null
                      : () => moveLessonMaterial(
                          ref,
                          materials: documents,
                          materialId: material.id,
                          destination: ReorderDestination.next,
                        ),
                  onMoveToEnd: materialIndex == documents.length - 1
                      ? null
                      : () => moveLessonMaterial(
                          ref,
                          materials: documents,
                          materialId: material.id,
                          destination: ReorderDestination.end,
                        ),
                  onDelete: () => _confirmDelete(context, ref, material),
                  onDownload: isDocumentMimeType(material.mimeType)
                      ? () => downloadLessonMaterial(context, ref, material)
                      : null,
                  onAttachPersian: isPdfMimeType(material.mimeType)
                      ? () => _attachPersianPdf(context, ref, material)
                      : null,
                  onRemovePersian: isPdfMimeType(material.mimeType)
                      ? () => _removePersianPdf(context, ref, material)
                      : null,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MaterialTile extends ConsumerWidget {
  const _MaterialTile({
    required this.material,
    required this.onOpen,
    required this.onDelete,
    this.onMoveToStart,
    this.onMoveUp,
    this.onMoveDown,
    this.onMoveToEnd,
    this.onAttachPersian,
    this.onRemovePersian,
    this.onDownload,
  });

  final LessonMaterial material;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  final VoidCallback? onDownload;
  final VoidCallback? onMoveToStart;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onMoveToEnd;
  final VoidCallback? onAttachPersian;
  final VoidCallback? onRemovePersian;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final persian = ref
        .watch(materialPersianVariantProvider(material.id))
        .valueOrNull;
    final kind = materialKindLabel(material.mimeType);
    final isHtml = isInteractiveHtmlMimeType(material.mimeType);
    final usesInternet =
        isHtml &&
        (ref.watch(htmlUsesInternetProvider(material.id)).valueOrNull ?? false);
    final subtitle = persian != null
        ? '$kind · فارسی'
        : usesInternet
        ? '$kind · Uses internet'
        : kind;
    final isPdf = isPdfMimeType(material.mimeType);

    return GroupedItemTile(
      title: material.title,
      subtitle: subtitle,
      icon: isVideoMimeType(material.mimeType)
          ? Icons.play_circle_outline
          : isHtml
          ? Icons.web_outlined
          : isTextDocumentMimeType(material.mimeType)
          ? Icons.article_outlined
          : Icons.picture_as_pdf_outlined,
      onTap: onOpen,
      onMoveToStart: onMoveToStart,
      onMoveUp: onMoveUp,
      onMoveDown: onMoveDown,
      onMoveToEnd: onMoveToEnd,
      onDownload: onDownload,
      onEdit: isPdf
          ? (persian == null ? onAttachPersian : onRemovePersian)
          : null,
      editLabel: persian == null ? 'Add Persian PDF' : 'Remove Persian PDF',
      onDelete: onDelete,
      deleteLabel: 'Remove',
    );
  }
}

class LessonProgressBadge extends StatelessWidget {
  const LessonProgressBadge({
    super.key,
    required this.status,
    required this.onSelected,
  });

  /// Shown with the status choices. Enrollment itself stays in
  /// [setLessonProgress]; this text does not change that behavior.
  static const scheduleExplanation =
      'Reviewed and Mastered add this lesson to your Study Schedule. '
      'Changing progress later won\'t remove an existing schedule.';

  final LessonProgressStatus status;
  final ValueChanged<LessonProgressStatus> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _colorFor(status, theme.colorScheme);
    final prominent =
        AppSpacing.isDesktopLayout(context) &&
        status != LessonProgressStatus.notStarted;
    final foreground = prominent ? theme.colorScheme.onPrimary : color;

    return PopupMenuButton<LessonProgressStatus>(
      tooltip: 'Change progress',
      initialValue: status,
      onSelected: onSelected,
      itemBuilder: (context) => [
        const PopupMenuItem<LessonProgressStatus>(
          enabled: false,
          height: 88,
          child: SizedBox(
            width: 260,
            child: Text(LessonProgressBadge.scheduleExplanation),
          ),
        ),
        for (final option in LessonProgressStatus.values)
          PopupMenuItem(
            value: option,
            child: Row(
              children: [
                Icon(
                  option == status ? Icons.check_circle : Icons.circle_outlined,
                  size: 19,
                  color: _colorFor(option, theme.colorScheme),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(option.label),
              ],
            ),
          ),
      ],
      child: Semantics(
        button: true,
        label: 'Progress: ${status.label}',
        child: Container(
          height: prominent ? 36 : 32,
          margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          decoration: BoxDecoration(
            color: prominent
                ? theme.colorScheme.primary
                : color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(prominent ? 10 : 16),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_iconFor(status), size: 16, color: foreground),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                status.label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.expand_more, size: 18, color: foreground),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconFor(LessonProgressStatus value) => switch (value) {
    LessonProgressStatus.notStarted => Icons.circle_outlined,
    LessonProgressStatus.studying => Icons.menu_book_outlined,
    LessonProgressStatus.reviewed => Icons.task_alt,
    LessonProgressStatus.mastered => Icons.workspace_premium_outlined,
  };

  Color _colorFor(LessonProgressStatus value, ColorScheme colors) =>
      switch (value) {
        LessonProgressStatus.notStarted => colors.onSurfaceVariant,
        LessonProgressStatus.studying => colors.primary,
        LessonProgressStatus.reviewed => colors.tertiary,
        LessonProgressStatus.mastered => const Color(0xFF2E7D32),
      };
}

/// Wraps non-sliver children into a single [SliverToBoxAdapter] column.
class _ContiguousSliver extends StatelessWidget {
  const _ContiguousSliver({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _StudyToolTile extends StatelessWidget {
  const _StudyToolTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.interactive = true,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool interactive;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = interactive && onTap != null;
    final desktop = AppSpacing.isDesktopLayout(context);

    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.mdAll,
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          InkWell(
            onTap: enabled ? onTap : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: desktop ? 55 : AppTouch.min,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: desktop ? 24 : 22,
                      color: enabled
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: desktop
                                ? librarySerif(
                                    15,
                                    color: enabled
                                        ? theme.colorScheme.onSurface
                                        : theme.colorScheme.onSurfaceVariant,
                                  )
                                : theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: enabled
                                        ? theme.colorScheme.onSurface
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                          ),
                          Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (trailing != null)
                      const SizedBox(width: AppTouch.min, height: AppTouch.min),
                    if (enabled)
                      Icon(
                        Icons.chevron_right,
                        color: theme.colorScheme.outline,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (trailing != null)
            PositionedDirectional(
              end: AppSpacing.sm + (enabled ? 24 : 0),
              top: 0,
              bottom: 0,
              child: Center(child: trailing),
            ),
        ],
      ),
    );
  }
}
