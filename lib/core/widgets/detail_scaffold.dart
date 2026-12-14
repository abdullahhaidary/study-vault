import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'desktop_frame.dart';
import 'library_design.dart';
import 'scroll_edge_arrows.dart';
import 'system_bottom_inset.dart';

typedef LibraryAncestor = ({String title, String route, String id});

/// Shared collapsing detail page chrome for Class / Subject / Lesson screens.
class DetailScaffold extends StatelessWidget {
  const DetailScaffold({
    super.key,
    required this.title,
    required this.bodySlivers,
    this.description,
    this.actions = const [],
    this.floatingActionButton,
    this.libraryAncestors,
    this.desktopAction,
    this.showCurrentCrumb = false,
    this.desktopTitleSize = 45,
  });

  final String title;
  final String? description;
  final List<Widget> actions;
  final List<Widget> bodySlivers;
  final Widget? floatingActionButton;
  final List<LibraryAncestor>? libraryAncestors;
  final Widget? desktopAction;
  final bool showCurrentCrumb;
  final double desktopTitleSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasDescription =
        description != null && description!.trim().isNotEmpty;
    final bottomInset = SystemBottomInset.of(context, includeKeyboard: false);
    final desktop = AppSpacing.isDesktopLayout(context);
    final ancestors = libraryAncestors;
    final libraryLayout = desktop && ancestors != null;

    return Scaffold(
      body: LibraryPaper(
        enabled: libraryLayout,
        child: ScrollEdgeArrows(
          topPadding:
              MediaQuery.paddingOf(context).top +
              (libraryLayout ? 0 : kToolbarHeight),
          // Keep the down arrow clear of the FAB.
          bottomPadding: floatingActionButton == null ? 0 : 72,
          child: CustomScrollView(
            slivers: [
              if (libraryLayout)
                SliverToBoxAdapter(
                  child: DetailContent(
                    bottom: AppSpacing.lg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _Breadcrumb(
                                    label: 'Library',
                                    onPressed: DesktopFrame.returnHome,
                                  ),
                                  for (final ancestor in ancestors) ...[
                                    const Text(' / '),
                                    _Breadcrumb(
                                      label: ancestor.title,
                                      onPressed: () =>
                                          DesktopFrame.openAncestor(
                                            ancestor.route,
                                            ancestor.id,
                                          ),
                                    ),
                                  ],
                                  if (showCurrentCrumb) ...[
                                    const Text(' / '),
                                    Text(title, style: librarySerif(15)),
                                  ],
                                ],
                              ),
                            ),
                            ...actions,
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: librarySerif(
                                  desktopTitleSize,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                            if (desktopAction != null) ...[
                              const SizedBox(width: AppSpacing.md),
                              desktopAction!,
                            ],
                          ],
                        ),
                        if (hasDescription) ...[
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            description!,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        const Divider(),
                      ],
                    ),
                  ),
                )
              else if (desktop)
                SliverAppBar(
                  pinned: true,
                  floating: true,
                  snap: true,
                  title: Text(title),
                  actions: actions,
                )
              else
                // On phones the name gets its own line under the actions and
                // moves into the toolbar once the page is scrolled.
                SliverAppBar.medium(
                  pinned: true,
                  title: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: actions,
                ),
              if (hasDescription && !libraryLayout)
                SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: AppSpacing.contentWidth(context),
                      ),
                      child: Padding(
                        padding: AppSpacing.pageInsets(
                          context,
                        ).copyWith(top: 0, bottom: AppSpacing.md),
                        child: SizedBox(
                          width: double.infinity,
                          child: Text(
                            description!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ...bodySlivers,
              if (bottomInset > 0)
                SliverToBoxAdapter(child: SizedBox(height: bottomInset)),
            ],
          ),
        ),
      ),
      floatingActionButton: floatingActionButton,
    );
  }
}

class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      minimumSize: const Size(0, 40),
      textStyle: librarySerif(15, weight: FontWeight.normal),
    ),
    child: Text(label),
  );
}

/// Horizontal page padding + max width for detail list content.
class DetailContent extends StatelessWidget {
  const DetailContent({
    super.key,
    required this.child,
    this.bottom = AppSpacing.xxl,
  });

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
