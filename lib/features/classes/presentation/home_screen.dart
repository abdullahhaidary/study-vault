import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_info.dart';
import '../../../app/routes.dart';
import '../../../core/database/app_database.dart';
import '../../../core/navigation/library_reorder.dart';
import '../../../core/navigation/shell_tab.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/desktop_frame.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/library_design.dart';
import '../../../core/widgets/responsive_grid.dart';
import '../../../core/widgets/scroll_edge_arrows.dart';
import '../../../core/widgets/section_header.dart';
import '../../lessons/data/lesson_progress_providers.dart';
import '../../library_accounts/presentation/account_switcher.dart';
import '../../study_schedule/data/study_schedule_providers.dart';
import '../../study_schedule/presentation/study_schedule_screen.dart';
import '../data/classes_providers.dart';
import 'create_class_dialog.dart';

/// Home screen — Continue Studying + My Classes.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classesAsync = ref.watch(classesProvider);
    final counts =
        ref.watch(subjectCountsProvider).valueOrNull ?? const <String, int>{};
    final continueAsync = ref.watch(continueStudyingLessonsProvider);
    final plan = ref.watch(schedulePlanProvider).valueOrNull;
    final todayCount = plan?.today.length ?? 0;
    final overflowCount = plan?.overflow.length ?? 0;
    final theme = Theme.of(context);
    final desktop = AppSpacing.isDesktopLayout(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: LibraryPaper(
        enabled: desktop,
        child: ScrollEdgeArrows(
          topPadding:
              MediaQuery.paddingOf(context).top +
              (desktop ? 83 : kToolbarHeight),
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                toolbarHeight: desktop ? 83 : kToolbarHeight,
                titleSpacing: desktop ? 0 : null,
                title: desktop
                    ? ContentHomePadding(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Library',
                                style: librarySerif(
                                  49,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                textStyle: librarySerif(18),
                              ),
                              onPressed: () => CreateClassDialog.show(context),
                              icon: const Icon(Icons.add),
                              label: const Text('Add Class'),
                            ),
                          ],
                        ),
                      )
                    : const Text(AppInfo.name),
                actions: desktop
                    ? null
                    : [
                        const AccountSwitcherButton(),
                        IconButton(
                          tooltip: 'AI Chat',
                          onPressed: () =>
                              Navigator.of(context).pushNamed(AppRoutes.aiChat),
                          icon: const Icon(Icons.auto_awesome_outlined),
                        ),
                        IconButton(
                          tooltip: 'Search',
                          onPressed: () =>
                              Navigator.of(context).pushNamed(AppRoutes.search),
                          icon: const Icon(Icons.search),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'More',
                          onSelected: (value) {
                            switch (value) {
                              case 'add_class':
                                CreateClassDialog.show(context);
                              case 'books':
                                Navigator.of(
                                  context,
                                ).pushNamed(AppRoutes.books);
                              case 'review':
                                Navigator.of(
                                  context,
                                ).pushNamed(AppRoutes.review);
                              case 'favorites':
                                ShellNavigation.openFavorites(context);
                              case 'settings':
                                ShellNavigation.openSettings(context);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'add_class',
                              child: Text('Add Class'),
                            ),
                            PopupMenuItem(
                              value: 'books',
                              child: Text('Reference Books'),
                            ),
                            PopupMenuItem(
                              value: 'review',
                              child: Text('Review'),
                            ),
                            PopupMenuItem(
                              value: 'favorites',
                              child: Text('Favorites'),
                            ),
                            PopupMenuItem(
                              value: 'settings',
                              child: Text('Settings'),
                            ),
                          ],
                        ),
                      ],
              ),
              if (todayCount + overflowCount > 0)
                SliverToBoxAdapter(
                  child: ContentHomePadding(
                    bottom: desktop ? AppSpacing.xl : AppSpacing.md,
                    child: desktop
                        ? _ReviewBanner(
                            title: _reviewCardTitle(
                              todayCount,
                              overflowCount,
                              desktop: true,
                            ),
                            subtitle: _reviewCardSubtitle(overflowCount),
                            onTap: () => StudyScheduleScreen.open(context),
                          )
                        : Card(
                            child: ListTile(
                              leading: Icon(
                                Icons.event_repeat,
                                color: theme.colorScheme.primary,
                              ),
                              title: Text(
                                _reviewCardTitle(todayCount, overflowCount),
                              ),
                              subtitle: Text(
                                _reviewCardSubtitle(overflowCount),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => StudyScheduleScreen.open(context),
                            ),
                          ),
                  ),
                ),
              continueAsync.when(
                loading: () =>
                    const SliverToBoxAdapter(child: SizedBox.shrink()),
                error: (_, _) =>
                    const SliverToBoxAdapter(child: SizedBox.shrink()),
                data: (lessons) {
                  if (lessons.isEmpty) {
                    return const SliverToBoxAdapter(child: SizedBox.shrink());
                  }
                  return SliverToBoxAdapter(
                    child: ContentHomePadding(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (desktop)
                            const LibraryHeading('Continue Studying')
                          else
                            const SectionHeader(title: 'Continue Studying'),
                          AdaptiveItemList(
                            minItemWidth: 300,
                            children: lessons.take(desktop ? 4 : 3).map((
                              lesson,
                            ) {
                              return Card(
                                child: ListTile(
                                  leading: Icon(
                                    Icons.play_circle_outline,
                                    size: desktop ? 25 : null,
                                    color: theme.colorScheme.primary,
                                  ),
                                  title: Text(
                                    lesson.name,
                                    maxLines: desktop ? 1 : null,
                                    overflow: desktop
                                        ? TextOverflow.ellipsis
                                        : null,
                                  ),
                                  subtitle: lesson.lastStudiedAt == null
                                      ? null
                                      : Text(
                                          'Last studied ${lesson.lastStudiedAt!.year}/'
                                          '${lesson.lastStudiedAt!.month.toString().padLeft(2, '0')}/'
                                          '${lesson.lastStudiedAt!.day.toString().padLeft(2, '0')}',
                                        ),
                                  trailing: Icon(
                                    Icons.chevron_right,
                                    color: theme.colorScheme.outline,
                                  ),
                                  onTap: () => Navigator.of(context).pushNamed(
                                    AppRoutes.lessonDetails,
                                    arguments: lesson.id,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ),
                    ),
                  );
                },
              ),
              SliverToBoxAdapter(
                child: ContentHomePadding(
                  child: desktop
                      ? const LibraryHeading('My Classes')
                      : SectionHeader(
                          title: 'My Classes',
                          padding: const EdgeInsets.only(
                            top: AppSpacing.xs,
                            bottom: AppSpacing.sm,
                          ),
                        ),
                ),
              ),
              classesAsync.when(
                loading: () => const SliverFillRemaining(child: AppLoading()),
                error: (error, _) => SliverFillRemaining(
                  child: AppErrorState(message: 'Could not load classes.'),
                ),
                data: (classList) {
                  if (classList.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.school_outlined,
                        title: 'No classes yet',
                        message:
                            'Create your first class to start organizing your lessons.',
                        action: FilledButton.icon(
                          onPressed: () => CreateClassDialog.show(context),
                          icon: const Icon(Icons.add),
                          label: const Text('Add Class'),
                        ),
                      ),
                    );
                  }

                  return SliverToBoxAdapter(
                    child: ContentHomePadding(
                      bottom: AppSpacing.xl,
                      child: ResponsiveGrid(
                        minItemWidth: desktop ? 300 : 260,
                        spacing: desktop ? 24 : 12,
                        runSpacing: desktop ? 20 : 12,
                        children: [
                          for (final (classIndex, classItem)
                              in classList.indexed)
                            _ClassCard(
                              classItem: classItem,
                              subjectCount: counts[classItem.id],
                              folderIndex: desktop ? classIndex : null,
                              onMoveToStart: classIndex == 0
                                  ? null
                                  : () => moveClass(
                                      ref,
                                      classes: classList,
                                      classId: classItem.id,
                                      destination: ReorderDestination.start,
                                    ),
                              onMoveUp: classIndex == 0
                                  ? null
                                  : () => moveClass(
                                      ref,
                                      classes: classList,
                                      classId: classItem.id,
                                      destination: ReorderDestination.previous,
                                    ),
                              onMoveDown: classIndex == classList.length - 1
                                  ? null
                                  : () => moveClass(
                                      ref,
                                      classes: classList,
                                      classId: classItem.id,
                                      destination: ReorderDestination.next,
                                    ),
                              onMoveToEnd: classIndex == classList.length - 1
                                  ? null
                                  : () => moveClass(
                                      ref,
                                      classes: classList,
                                      classId: classItem.id,
                                      destination: ReorderDestination.end,
                                    ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewBanner extends StatelessWidget {
  const _ReviewBanner({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(15);
    return Material(
      color: AppColors.forestDark,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: const PaperGrain(AppColors.ivory),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.ivory.withValues(alpha: 0.8)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    if (constraints.maxWidth >= 710) ...[
                      SizedBox(
                        width: constraints.maxWidth * 0.26,
                        height: 99,
                        child: const LibraryIllustration.books(
                          color: AppColors.ivory,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Container(
                        width: 1,
                        height: 71,
                        color: AppColors.ivory.withValues(alpha: 0.55),
                      ),
                      const SizedBox(width: 22),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: librarySerif(26, color: AppColors.ivory),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 15,
                              color: AppColors.ivory,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    FilledButton.icon(
                      onPressed: onTap,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.ivory,
                        foregroundColor: AppColors.ink,
                        textStyle: librarySerif(17),
                      ),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Start review'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Today's plan is [SchedulePlan.today]. Overflow lessons are still due;
/// the daily limit only keeps them out of today's plan.
String _reviewCardTitle(
  int todayCount,
  int overflowCount, {
  bool desktop = false,
}) {
  if (overflowCount == 0) {
    return todayCount == 1
        ? '1 lesson ready for review'
        : '$todayCount lessons ready for review';
  }
  if (desktop) {
    final lessons = todayCount == 1 ? 'lesson' : 'lessons';
    return '$todayCount $lessons to review in today’s plan';
  }
  return todayCount == 1
      ? "1 lesson review in today's plan"
      : "$todayCount lesson reviews in today's plan";
}

String _reviewCardSubtitle(int overflowCount) {
  if (overflowCount == 0) return 'Open your Study Schedule';
  if (overflowCount == 1) {
    return '1 additional lesson is due beyond your daily limit.';
  }
  return '$overflowCount additional lessons are due beyond your daily limit.';
}

/// Page padding with optional bottom inset and max width.
class ContentHomePadding extends StatelessWidget {
  const ContentHomePadding({super.key, required this.child, this.bottom = 0});

  final Widget child;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final page = AppSpacing.pageInsets(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: AppSpacing.contentWidth(context)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(page.left, 0, page.right, bottom),
          child: child,
        ),
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({
    required this.classItem,
    required this.subjectCount,
    this.folderIndex,
    this.onMoveToStart,
    this.onMoveUp,
    this.onMoveDown,
    this.onMoveToEnd,
  });

  final StudyClass classItem;
  final int? subjectCount;
  final int? folderIndex;
  final VoidCallback? onMoveToStart;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onMoveToEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final folder = folderIndex;
    void onOpen() => Navigator.of(
      context,
    ).pushNamed(AppRoutes.classDetails, arguments: classItem.id);
    final options = PopupMenuButton<_ClassOrderAction>(
      tooltip: 'Class options',
      onSelected: (action) {
        switch (action) {
          case _ClassOrderAction.moveToStart:
            onMoveToStart?.call();
          case _ClassOrderAction.moveUp:
            onMoveUp?.call();
          case _ClassOrderAction.moveDown:
            onMoveDown?.call();
          case _ClassOrderAction.moveToEnd:
            onMoveToEnd?.call();
        }
      },
      itemBuilder: (context) => [
        if (onMoveToStart != null)
          const PopupMenuItem(
            value: _ClassOrderAction.moveToStart,
            child: Text('Move to top'),
          ),
        if (onMoveUp != null)
          const PopupMenuItem(
            value: _ClassOrderAction.moveUp,
            child: Text('Move up'),
          ),
        if (onMoveDown != null)
          const PopupMenuItem(
            value: _ClassOrderAction.moveDown,
            child: Text('Move down'),
          ),
        if (onMoveToEnd != null)
          const PopupMenuItem(
            value: _ClassOrderAction.moveToEnd,
            child: Text('Move to bottom'),
          ),
      ],
      icon: Icon(
        Icons.more_vert,
        color: folder == null ? theme.colorScheme.outline : AppColors.ink,
        size: 19,
      ),
    );
    final description = classItem.description;
    final count = subjectCount == null
        ? null
        : subjectCount == 1
        ? '1 subject'
        : '$subjectCount subjects';
    if (folder != null) {
      return _ClassFolder(
        index: folder,
        title: classItem.name,
        description: description,
        count: count,
        onOpen: onOpen,
        options: options,
      );
    }

    return Card(
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: AppRadii.smAll,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      child: Icon(
                        Icons.class_outlined,
                        size: 20,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      classItem.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  options,
                ],
              ),
              if (description != null && description.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              if (count != null)
                Text(
                  count,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClassFolder extends StatelessWidget {
  const _ClassFolder({
    required this.index,
    required this.title,
    required this.description,
    required this.count,
    required this.onOpen,
    required this.options,
  });

  static const _tabs = [
    Color(0xFF5A7648),
    Color(0xFF547580),
    Color(0xFF94605D),
    Color(0xFFA36D22),
    Color(0xFF7C6374),
    Color(0xFF37624E),
  ];
  static const _edge = Color(0xFFA98252);

  final int index;
  final String title;
  final String? description;
  final String? count;
  final VoidCallback onOpen;
  final Widget options;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Stack(
      children: [
        Positioned(
          top: 8,
          left: 8,
          right: 14,
          height: 35,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFE5C593),
              borderRadius: radius,
              border: Border.all(color: _edge),
            ),
          ),
        ),
        Positioned(
          top: 11,
          left: 23,
          right: 20,
          height: 30,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFF3E2C1),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: _edge.withValues(alpha: 0.7)),
            ),
          ),
        ),
        Positioned(
          left: 27,
          top: 0,
          height: 34,
          width: 118,
          child: Transform(
            alignment: Alignment.bottomLeft,
            transform: Matrix4.skewX(0.18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _tabs[index % _tabs.length],
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
                border: Border.all(color: Colors.white24),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 22),
          child: Material(
            color: const Color(0xFFEBD1A7),
            elevation: 3,
            shadowColor: const Color(0x504B3219),
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: const BorderSide(color: _edge),
            ),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF2DEC0), Color(0xFFE6BF8D)],
                ),
              ),
              child: Stack(
                children: [
                  InkWell(
                    onTap: onOpen,
                    child: CustomPaint(
                      painter: const PaperGrain(Color(0xFF8E5D31)),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(21, 13, 12, 14),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 121),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: AppColors.ivory.withValues(
                                          alpha: 0.52,
                                        ),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: const Color(0xFF6D6851),
                                        ),
                                      ),
                                      child: Container(
                                        margin: const EdgeInsets.all(2),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            3,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFF9B8E70),
                                          ),
                                        ),
                                        child: Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: librarySerif(
                                            23,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const SizedBox(
                                    width: AppTouch.min,
                                    height: AppTouch.min,
                                  ),
                                ],
                              ),
                              if (description != null &&
                                  description!.isNotEmpty)
                                Text(
                                  description!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.ink,
                                    fontSize: 13,
                                    height: 1.25,
                                  ),
                                ),
                              if (count != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  count!,
                                  style: const TextStyle(
                                    color: AppColors.ink,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(top: 13, end: 12, child: options),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

enum _ClassOrderAction { moveToStart, moveUp, moveDown, moveToEnd }
