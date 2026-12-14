import '../../search/presentation/search_screen.dart';
import '../../search/domain/study_search_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../../classes/data/classes_providers.dart';
import '../../course_review/presentation/course_review_entry_card.dart';
import '../../favorites/presentation/favorite_star_button.dart';
import '../../reference_books/presentation/subject_books_section.dart';
import '../../lessons/data/lesson_groups_providers.dart';
import '../../lessons/data/lessons_providers.dart';
import '../../lessons/domain/lesson_progress.dart';
import '../../lessons/presentation/create_lesson_dialog.dart';
import '../../lessons/presentation/lesson_group_dialog.dart';
import '../../study_review/domain/review_models.dart';
import '../../study_review/presentation/review_entry_button.dart';
import '../../study_schedule/domain/schedule_day.dart';
import '../../study_schedule/presentation/schedule_actions.dart';
import '../../notes/presentation/notes_list_section.dart';
import '../data/subjects_providers.dart';

/// Subject page with lessons organized by optional lesson groups.
class SubjectDetailsScreen extends ConsumerWidget {
  const SubjectDetailsScreen({super.key, required this.subjectId});

  final String subjectId;

  Future<void> _confirmDeleteGroup(
    BuildContext context,
    WidgetRef ref,
    LessonGroup group,
  ) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Delete group?',
      message:
          '"${group.name}" will be deleted. Lessons inside it will become '
          'ungrouped — they will not be deleted.',
    );
    if (confirmed) await deleteLessonGroup(ref, group.id);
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
          '"${lesson.name}" and all of its PDFs, images, notes, pins, '
          'flashcards, and quizzes will be permanently deleted.',
    );
    if (confirmed) await deleteLesson(ref, lessonId: lesson.id);
  }

  Future<void> _confirmDeleteSubject(
    BuildContext context,
    WidgetRef ref,
    Subject subject,
  ) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Delete subject?',
      message:
          '"${subject.name}" and every lesson, attachment, note, pin, '
          'flashcard, quiz, and course review under it will be permanently '
          'deleted.',
    );
    if (!confirmed || !context.mounted) return;
    Navigator.of(context).pop();
    await deleteSubject(ref, subjectId: subject.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjectAsync = ref.watch(subjectByIdProvider(subjectId));
    final lessonsAsync = ref.watch(lessonsForSubjectProvider(subjectId));
    final groupsAsync = ref.watch(lessonGroupsForSubjectProvider(subjectId));
    final desktop = AppSpacing.isDesktopLayout(context);

    return subjectAsync.when(
      loading: () => const Scaffold(body: AppLoading()),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: const AppErrorState(message: 'Could not load this subject.'),
      ),
      data: (subject) {
        if (subject == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const AppErrorState(message: 'Subject not found'),
          );
        }

        final classItem = desktop
            ? ref.watch(classByIdProvider(subject.classId)).valueOrNull
            : null;
        void addLesson() =>
            CreateLessonDialog.show(context, subjectId: subjectId);
        final lessonContent = _buildLessonContent(
          context,
          ref,
          desktop: desktop,
          lessonsAsync: lessonsAsync,
          groupsAsync: groupsAsync,
        );
        final review = ReviewEntryButton(
          scope: ReviewScope(
            type: ReviewScopeType.subject,
            id: subjectId,
            title: subject.name,
          ),
        );

        return DetailScaffold(
          title: subject.name,
          description: subject.description,
          libraryAncestors: [
            if (classItem != null)
              (
                title: classItem.name,
                route: AppRoutes.classDetails,
                id: classItem.id,
              ),
          ],
          showCurrentCrumb: true,
          desktopTitleSize: 49,
          desktopAction: FilledButton.icon(
            onPressed: addLesson,
            style: FilledButton.styleFrom(textStyle: librarySerif(17)),
            icon: const Icon(Icons.add),
            label: const Text('Add Lesson'),
          ),
          actions: [
            IconButton(
              tooltip: 'Search this subject',
              icon: const Icon(Icons.search),
              onPressed: () => SearchScreen.open(
                context,
                scope: StudySearchScope.subject(
                  id: subjectId,
                  title: subject.name,
                ),
              ),
            ),
            FavoriteStarButton(
              entityType: FavoriteEntityType.subject,
              entityId: subjectId,
            ),
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (value) {
                if (value == 'group') {
                  LessonGroupDialog.show(context, subjectId: subjectId);
                } else if (value == 'exam') {
                  editExamDate(
                    context,
                    ref,
                    subjectId: subjectId,
                    subjectName: subject.name,
                    current: ScheduleDay.tryParse(subject.examDate),
                  );
                } else if (value == 'delete') {
                  _confirmDeleteSubject(context, ref, subject);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'group',
                  child: Text('Add Lesson Group'),
                ),
                PopupMenuItem(
                  value: 'exam',
                  child: Text(switch (ScheduleDay.tryParse(subject.examDate)) {
                    null => 'Set exam date…',
                    final exam => 'Exam date: ${ScheduleDay.short(exam)}',
                  }),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete subject',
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
                  onPressed: addLesson,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Lesson'),
                ),
          bodySlivers: desktop
              ? [
                  SliverToBoxAdapter(
                    child: DetailContent(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 7,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const LibraryHeading('Main Syllabus'),
                                ...lessonContent,
                                const SizedBox(height: AppSpacing.md),
                                review,
                                const SizedBox(height: AppSpacing.xl),
                                NotesListSection.subject(subjectId: subjectId),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.lg),
                          Expanded(
                            flex: 3,
                            child: Container(
                              decoration: BoxDecoration(
                                border: BorderDirectional(
                                  start: BorderSide(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.outlineVariant,
                                  ),
                                ),
                              ),
                              padding: const EdgeInsetsDirectional.only(
                                start: AppSpacing.lg,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SubjectBooksSection(
                                    subjectId: subjectId,
                                    showCover: true,
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  const Divider(),
                                  const SizedBox(height: AppSpacing.md),
                                  CourseReviewEntryCard(
                                    subjectId: subjectId,
                                    prominent: true,
                                  ),
                                ],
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
                    child: DetailContent(bottom: AppSpacing.md, child: review),
                  ),
                  SliverToBoxAdapter(
                    child: DetailContent(
                      bottom: AppSpacing.md,
                      child: CourseReviewEntryCard(subjectId: subjectId),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: DetailContent(
                      bottom: AppSpacing.md,
                      child: SubjectBooksSection(subjectId: subjectId),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: DetailContent(
                      bottom: 0,
                      child: const SectionHeader(title: 'Lessons'),
                    ),
                  ),
                  SliverList.builder(
                    itemCount: lessonContent.length,
                    itemBuilder: (_, index) =>
                        DetailContent(bottom: 0, child: lessonContent[index]),
                  ),
                  SliverToBoxAdapter(
                    child: DetailContent(
                      bottom: 88,
                      // The notes list brings its own "Notes" heading.
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.lg),
                        child: NotesListSection.subject(subjectId: subjectId),
                      ),
                    ),
                  ),
                ],
        );
      },
    );
  }

  List<Widget> _buildLessonContent(
    BuildContext context,
    WidgetRef ref, {
    required bool desktop,
    required AsyncValue<List<Lesson>> lessonsAsync,
    required AsyncValue<List<LessonGroup>> groupsAsync,
  }) {
    if (lessonsAsync.isLoading || groupsAsync.isLoading) {
      return [
        const Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: AppLoading(),
        ),
      ];
    }

    if (lessonsAsync.hasError) {
      return [const AppErrorState(message: 'Could not load lessons.')];
    }
    if (groupsAsync.hasError) {
      return [const AppErrorState(message: 'Could not load lesson groups.')];
    }

    final lessonList = lessonsAsync.requireValue;
    final groupList = groupsAsync.requireValue;

    if (lessonList.isEmpty && groupList.isEmpty) {
      return [
        const SizedBox(
          height: 180,
          child: EmptyState(
            icon: Icons.auto_stories_outlined,
            title: 'No lessons yet',
            message:
                'Add a lesson or lesson group to start organizing content.',
          ),
        ),
      ];
    }

    final groups = <({String? id, String title, List<Widget> children})>[];
    final theme = Theme.of(context);
    final lessonsByGroup = <String?, List<Lesson>>{};
    for (final lesson in lessonList) {
      lessonsByGroup.putIfAbsent(lesson.lessonGroupId, () => []).add(lesson);
    }
    Widget lessonTile(Lesson lesson, List<Lesson> siblings) {
      final index = siblings.indexWhere((item) => item.id == lesson.id);
      return GroupedItemTile(
        title: lesson.name,
        subtitle: desktop ? lesson.description : _lessonSubtitle(lesson),
        icon: Icons.auto_stories_outlined,
        libraryRow: desktop,
        number: desktop ? index + 1 : null,
        trailing: desktop
            ? _SyllabusStatus(
                LessonProgressStatus.fromStorage(lesson.progressStatus),
              )
            : null,
        onTap: () => Navigator.of(
          context,
        ).pushNamed(AppRoutes.lessonDetails, arguments: lesson.id),
        onMoveToStart: index <= 0
            ? null
            : () => moveLesson(
                ref,
                lessons: siblings,
                lessonId: lesson.id,
                destination: ReorderDestination.start,
              ),
        onMoveUp: index <= 0
            ? null
            : () => moveLesson(
                ref,
                lessons: siblings,
                lessonId: lesson.id,
                destination: ReorderDestination.previous,
              ),
        onMoveDown: index < 0 || index == siblings.length - 1
            ? null
            : () => moveLesson(
                ref,
                lessons: siblings,
                lessonId: lesson.id,
                destination: ReorderDestination.next,
              ),
        onMoveToEnd: index < 0 || index == siblings.length - 1
            ? null
            : () => moveLesson(
                ref,
                lessons: siblings,
                lessonId: lesson.id,
                destination: ReorderDestination.end,
              ),
        onEdit: () => CreateLessonDialog.show(
          context,
          subjectId: subjectId,
          existing: lesson,
        ),
        onDelete: () => _confirmDeleteLesson(context, ref, lesson),
      );
    }

    for (final (groupIndex, group) in groupList.indexed) {
      final inGroup = lessonsByGroup[group.id] ?? const <Lesson>[];
      final heading = GroupSectionHeader(
        title: group.name,
        subtitle: group.description,
        showTitle: !desktop,
        onEdit: () => LessonGroupDialog.show(
          context,
          subjectId: subjectId,
          existing: group,
        ),
        onDelete: () => _confirmDeleteGroup(context, ref, group),
        onMoveToStart: groupIndex == 0
            ? null
            : () => moveLessonGroup(
                ref,
                groups: groupList,
                groupId: group.id,
                destination: ReorderDestination.start,
              ),
        onMoveUp: groupIndex == 0
            ? null
            : () => moveLessonGroup(
                ref,
                groups: groupList,
                groupId: group.id,
                destination: ReorderDestination.previous,
              ),
        onMoveDown: groupIndex == groupList.length - 1
            ? null
            : () => moveLessonGroup(
                ref,
                groups: groupList,
                groupId: group.id,
                destination: ReorderDestination.next,
              ),
        onMoveToEnd: groupIndex == groupList.length - 1
            ? null
            : () => moveLessonGroup(
                ref,
                groups: groupList,
                groupId: group.id,
                destination: ReorderDestination.end,
              ),
      );
      groups.add((
        id: group.id,
        title: group.name,
        children: [
          heading,
          if (inGroup.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                'No lessons in this group',
                style: theme.textTheme.bodySmall,
              ),
            )
          else
            ..._lessonRows([
              for (final lesson in inGroup) lessonTile(lesson, inGroup),
            ]),
          const SizedBox(height: AppSpacing.xs),
        ],
      ));
    }

    final ungrouped = lessonsByGroup[null] ?? const <Lesson>[];
    if (ungrouped.isNotEmpty || (groupList.isNotEmpty && !desktop)) {
      groups.add((
        id: null,
        title: 'Ungrouped',
        children: [
          if (!desktop && groupList.isNotEmpty)
            const GroupSectionHeader(title: 'Ungrouped'),
          if (ungrouped.isEmpty)
            Text('No ungrouped lessons', style: theme.textTheme.bodySmall)
          else
            ..._lessonRows([
              for (final lesson in ungrouped) lessonTile(lesson, ungrouped),
            ]),
        ],
      ));
    }

    if (desktop && groupList.isNotEmpty) return [_SyllabusTabs(groups: groups)];
    return [for (final group in groups) ...group.children];
  }

  Iterable<Widget> _lessonRows(List<Widget> rows) => rows.map(
    (row) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: row,
    ),
  );

  String? _lessonSubtitle(Lesson lesson) {
    final progress = LessonProgressStatus.fromStorage(lesson.progressStatus);
    final last = lesson.lastStudiedAt;
    final studied = last == null
        ? null
        : 'Last studied ${last.year}/${last.month.toString().padLeft(2, '0')}/${last.day.toString().padLeft(2, '0')}';
    return [
      lesson.description,
      progress.label,
      studied,
    ].whereType<String>().where((value) => value.isNotEmpty).join(' · ');
  }
}

class _SyllabusTabs extends StatefulWidget {
  const _SyllabusTabs({required this.groups});

  final List<({String? id, String title, List<Widget> children})> groups;

  @override
  State<_SyllabusTabs> createState() => _SyllabusTabsState();
}

class _SyllabusTabsState extends State<_SyllabusTabs> {
  late String? _groupId = widget.groups.first.id;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final group =
        widget.groups.where((group) => group.id == _groupId).firstOrNull ??
        widget.groups.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.xs,
          children: [
            for (final item in widget.groups)
              ChoiceChip(
                label: Text(item.title),
                selected: item.id == group.id,
                onSelected: (selected) {
                  if (selected) setState(() => _groupId = item.id);
                },
                selectedColor: colors.primary,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(9)),
                ),
                labelStyle: librarySerif(
                  16,
                  color: item.id == group.id
                      ? colors.onPrimary
                      : colors.onSurface,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
              ),
          ],
        ),
        const Divider(),
        ...group.children,
      ],
    );
  }
}

class _SyllabusStatus extends StatelessWidget {
  const _SyllabusStatus(this.status);

  final LessonProgressStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final neutral = status == LessonProgressStatus.notStarted;
    final (icon, color, background) = switch (status) {
      LessonProgressStatus.notStarted => (
        Icons.circle_outlined,
        colors.onSurfaceVariant,
        colors.surfaceContainer,
      ),
      LessonProgressStatus.studying => (
        Icons.play_arrow_outlined,
        colors.onPrimaryContainer,
        colors.primaryContainer,
      ),
      LessonProgressStatus.reviewed => (
        Icons.task_alt,
        colors.onTertiaryContainer,
        colors.tertiaryContainer,
      ),
      LessonProgressStatus.mastered => (
        Icons.workspace_premium_outlined,
        colors.onPrimaryContainer,
        colors.primaryContainer,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        border: Border.all(
          color: neutral ? colors.outlineVariant : color.withValues(alpha: 0.3),
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 5),
            Text(status.label, style: TextStyle(color: color, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
