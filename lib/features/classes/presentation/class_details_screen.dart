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
import '../../../core/widgets/desktop_frame.dart';
import '../../../core/widgets/detail_scaffold.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/group_section.dart';
import '../../../core/widgets/library_design.dart';
import '../../../core/widgets/section_header.dart';
import '../../class_roadmap/presentation/class_roadmap_screen.dart';
import '../../favorites/presentation/favorite_star_button.dart';
import '../../subjects/data/subject_groups_providers.dart';
import '../../subjects/data/subjects_providers.dart';
import '../../subjects/presentation/create_subject_dialog.dart';
import '../../subjects/presentation/subject_group_dialog.dart';
import '../data/classes_providers.dart';

/// Shows a Class and its Subjects, organized by optional subject groups.
class ClassDetailsScreen extends ConsumerWidget {
  const ClassDetailsScreen({super.key, required this.classId});

  final String classId;

  Future<void> _confirmDeleteGroup(
    BuildContext context,
    WidgetRef ref,
    SubjectGroup group,
  ) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Delete group?',
      message:
          '"${group.name}" will be deleted. Subjects inside it will become '
          'ungrouped — they will not be deleted.',
    );
    if (confirmed) await deleteSubjectGroup(ref, group.id);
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
    if (confirmed) await deleteSubject(ref, subjectId: subject.id);
  }

  Future<void> _confirmDeleteClass(
    BuildContext context,
    WidgetRef ref,
    StudyClass classItem,
  ) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Delete class?',
      message:
          '"${classItem.name}" and every subject, lesson, and attachment '
          'inside it will be permanently deleted.',
    );
    if (!confirmed || !context.mounted) return;
    Navigator.of(context).pop();
    await deleteClass(ref, classId: classItem.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classAsync = ref.watch(classByIdProvider(classId));
    final subjectsAsync = ref.watch(subjectsForClassProvider(classId));
    final groupsAsync = ref.watch(subjectGroupsForClassProvider(classId));
    final desktop = AppSpacing.isDesktopLayout(context);

    return classAsync.when(
      loading: () => const Scaffold(body: AppLoading()),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: const AppErrorState(message: 'Could not load this class.'),
      ),
      data: (classItem) {
        if (classItem == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const AppErrorState(message: 'Class not found'),
          );
        }

        return DetailScaffold(
          title: classItem.name,
          description: classItem.description,
          libraryAncestors: const [],
          showCurrentCrumb: true,
          desktopTitleSize: 56,
          actions: [
            IconButton(
              tooltip: 'Search this class',
              icon: const Icon(Icons.search),
              onPressed: () => SearchScreen.open(
                context,
                scope: StudySearchScope.class_(
                  id: classId,
                  title: classItem.name,
                ),
              ),
            ),
            FavoriteStarButton(
              entityType: FavoriteEntityType.class_,
              entityId: classId,
            ),
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (value) {
                if (value == 'roadmap') {
                  ClassRoadmapScreen.open(context, classId);
                } else if (value == 'group') {
                  SubjectGroupDialog.show(context, classId: classId);
                } else if (value == 'delete') {
                  _confirmDeleteClass(context, ref, classItem);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'roadmap',
                  child: Text('Class Roadmap'),
                ),
                const PopupMenuItem(
                  value: 'group',
                  child: Text('Add Subject Group'),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete class',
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
                  onPressed: () =>
                      CreateSubjectDialog.show(context, classId: classId),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Subject'),
                ),
          bodySlivers: [
            SliverToBoxAdapter(
              child: DetailContent(
                bottom: 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (desktop) ...[
                      _RoadmapBanner(
                        className: classItem.name,
                        onOpen: () => ClassRoadmapScreen.open(context, classId),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      LibraryHeading(
                        'Subjects',
                        trailing: FilledButton.icon(
                          onPressed: () => CreateSubjectDialog.show(
                            context,
                            classId: classId,
                          ),
                          style: FilledButton.styleFrom(
                            textStyle: librarySerif(17),
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('Add subject'),
                        ),
                      ),
                    ] else ...[
                      OutlinedButton.icon(
                        onPressed: () =>
                            ClassRoadmapScreen.open(context, classId),
                        icon: const Icon(Icons.route_outlined),
                        label: const Text('Class Roadmap'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const SectionHeader(title: 'Subjects'),
                    ],
                  ],
                ),
              ),
            ),
            ..._buildSubjectContent(
              context,
              ref,
              subjectsAsync: subjectsAsync,
              groupsAsync: groupsAsync,
            ),
          ],
        );
      },
    );
  }

  List<Widget> _buildSubjectContent(
    BuildContext context,
    WidgetRef ref, {
    required AsyncValue<List<Subject>> subjectsAsync,
    required AsyncValue<List<SubjectGroup>> groupsAsync,
  }) {
    if (subjectsAsync.isLoading || groupsAsync.isLoading) {
      return [const SliverFillRemaining(child: AppLoading())];
    }

    if (subjectsAsync.hasError) {
      return [
        const SliverFillRemaining(
          child: AppErrorState(message: 'Could not load subjects.'),
        ),
      ];
    }
    if (groupsAsync.hasError) {
      return [
        const SliverFillRemaining(
          child: AppErrorState(message: 'Could not load subject groups.'),
        ),
      ];
    }

    final subjectList = subjectsAsync.requireValue;
    final groupList = groupsAsync.requireValue;

    if (subjectList.isEmpty && groupList.isEmpty) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Icons.menu_book_outlined,
            title: 'No subjects yet',
            message:
                'Add a subject or subject group to start organizing lessons.',
          ),
        ),
      ];
    }

    final children = <Widget>[];
    final theme = Theme.of(context);
    final desktop = AppSpacing.isDesktopLayout(context);
    Widget subjectTile(Subject subject, List<Subject> siblings) {
      final index = siblings.indexWhere((item) => item.id == subject.id);
      return GroupedItemTile(
        title: subject.name,
        subtitle: subject.description,
        icon: desktop ? _subjectIcon(subject.name) : Icons.menu_book_outlined,
        libraryRow: desktop,
        onTap: () => Navigator.of(
          context,
        ).pushNamed(AppRoutes.subjectDetails, arguments: subject.id),
        onMoveToStart: index <= 0
            ? null
            : () => moveSubject(
                ref,
                subjects: siblings,
                subjectId: subject.id,
                destination: ReorderDestination.start,
              ),
        onMoveUp: index <= 0
            ? null
            : () => moveSubject(
                ref,
                subjects: siblings,
                subjectId: subject.id,
                destination: ReorderDestination.previous,
              ),
        onMoveDown: index < 0 || index == siblings.length - 1
            ? null
            : () => moveSubject(
                ref,
                subjects: siblings,
                subjectId: subject.id,
                destination: ReorderDestination.next,
              ),
        onMoveToEnd: index < 0 || index == siblings.length - 1
            ? null
            : () => moveSubject(
                ref,
                subjects: siblings,
                subjectId: subject.id,
                destination: ReorderDestination.end,
              ),
        onEdit: () => CreateSubjectDialog.show(
          context,
          classId: classId,
          existing: subject,
        ),
        onDelete: () => _confirmDeleteSubject(context, ref, subject),
      );
    }

    for (final (groupIndex, group) in groupList.indexed) {
      final inGroup = subjectList
          .where((s) => s.subjectGroupId == group.id)
          .toList();
      children.add(
        GroupSectionHeader(
          title: group.name,
          subtitle: group.description,
          onEdit: () => SubjectGroupDialog.show(
            context,
            classId: classId,
            existing: group,
          ),
          onDelete: () => _confirmDeleteGroup(context, ref, group),
          onMoveToStart: groupIndex == 0
              ? null
              : () => moveSubjectGroup(
                  ref,
                  groups: groupList,
                  groupId: group.id,
                  destination: ReorderDestination.start,
                ),
          onMoveUp: groupIndex == 0
              ? null
              : () => moveSubjectGroup(
                  ref,
                  groups: groupList,
                  groupId: group.id,
                  destination: ReorderDestination.previous,
                ),
          onMoveDown: groupIndex == groupList.length - 1
              ? null
              : () => moveSubjectGroup(
                  ref,
                  groups: groupList,
                  groupId: group.id,
                  destination: ReorderDestination.next,
                ),
          onMoveToEnd: groupIndex == groupList.length - 1
              ? null
              : () => moveSubjectGroup(
                  ref,
                  groups: groupList,
                  groupId: group.id,
                  destination: ReorderDestination.end,
                ),
        ),
      );
      if (inGroup.isEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              'No subjects in this group',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ),
        );
      } else {
        children.add(
          AdaptiveItemList(
            minItemWidth: AppSpacing.contentMaxWidthWide,
            children: [for (final s in inGroup) subjectTile(s, inGroup)],
          ),
        );
      }
      children.add(const SizedBox(height: AppSpacing.xs));
    }

    final ungrouped = subjectList
        .where((s) => s.subjectGroupId == null)
        .toList();
    if (ungrouped.isNotEmpty || groupList.isNotEmpty) {
      if (groupList.isNotEmpty) {
        children.add(const GroupSectionHeader(title: 'Ungrouped'));
      }
      if (ungrouped.isEmpty && groupList.isNotEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              'No ungrouped subjects',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ),
        );
      }
      children.add(
        AdaptiveItemList(
          minItemWidth: AppSpacing.contentMaxWidthWide,
          children: [for (final s in ungrouped) subjectTile(s, ungrouped)],
        ),
      );
    }

    return [
      SliverToBoxAdapter(
        child: DetailContent(
          bottom: desktop ? AppSpacing.xl : 88,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ];
  }
}

IconData _subjectIcon(String name) {
  final title = name.toLowerCase();
  if (title.contains('security')) return Icons.gpp_good_outlined;
  if (title.contains('machine learning')) return Icons.memory_outlined;
  if (title.contains('islam')) return Icons.mosque_outlined;
  if (title.contains('process')) return Icons.account_tree_outlined;
  if (title.contains('project')) return Icons.assignment_outlined;
  return Icons.menu_book_outlined;
}

class _RoadmapBanner extends StatelessWidget {
  const _RoadmapBanner({required this.className, required this.onOpen});

  final String className;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF624827);
    final radius = BorderRadius.circular(13);
    return ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFF3E4CA), Color(0xFFECD2AA)],
          ),
          borderRadius: radius,
          border: Border.all(color: const Color(0xFFAE8C58)),
        ),
        child: CustomPaint(
          painter: const PaperGrain(ink),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 16),
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Class Roadmap',
                          style: librarySerif(
                            32,
                            color: const Color(0xFF2C271B),
                            style: FontStyle.italic,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Follow the lessons and milestones for $className.',
                          style: librarySerif(
                            16,
                            color: const Color(0xFF443822),
                            weight: FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (constraints.maxWidth >= 590)
                    const Expanded(
                      flex: 5,
                      child: SizedBox(
                        height: 119,
                        child: LibraryIllustration.roadmap(color: ink),
                      ),
                    ),
                  const SizedBox(width: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: onOpen,
                    style: FilledButton.styleFrom(textStyle: librarySerif(17)),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Open roadmap'),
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
