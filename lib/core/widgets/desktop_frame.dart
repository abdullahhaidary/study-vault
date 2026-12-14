import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/routes.dart';
import '../../app/app_info.dart';
import '../../features/library_accounts/presentation/account_switcher.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'library_design.dart';
import 'responsive_grid.dart';

final appNavigatorKey = GlobalKey<NavigatorState>();
final appRouteObserver = CurrentRouteObserver();

/// Tracks the page stack so the desktop rail can highlight the open section.
class CurrentRouteObserver extends NavigatorObserver {
  final current = ValueNotifier<String?>(AppRoutes.home);
  final _pages = <Route<dynamic>>[];

  Route<dynamic>? get top => _pages.isEmpty ? null : _pages.last;

  Route<dynamic>? find(String name, Object? arguments) => _pages.reversed
      .where(
        (route) =>
            route.settings.name == name &&
            route.settings.arguments == arguments,
      )
      .firstOrNull;

  /// Forgets routes of a navigator that was disposed without popping them.
  void reset() {
    _pages.clear();
    current.value = AppRoutes.home;
  }

  void _changed() {
    final name = _pages.reversed
        .map((page) => page.settings.name)
        .nonNulls
        .firstOrNull;
    SchedulerBinding.instance.addPostFrameCallback((_) => current.value = name);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute) return;
    _pages.add(route);
    _changed();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pages.remove(route)) _changed();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pages.remove(route)) _changed();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _pages.indexOf(oldRoute);
    if (newRoute is PageRoute) {
      if (index >= 0) {
        _pages[index] = newRoute;
      } else {
        _pages.add(newRoute);
      }
    } else if (index >= 0) {
      _pages.removeAt(index);
    }
    _changed();
  }
}

/// Persistent left navigation for desktop windows; passes through on phones.
class DesktopFrame extends StatelessWidget {
  const DesktopFrame({super.key, required this.child});

  final Widget child;

  /// Returns to the main window, respecting unsaved-change prompts.
  static Future<bool> returnHome() async {
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) return false;
    for (var i = 0; i < 64; i++) {
      final top = appRouteObserver.top;
      if (top == null || top.isFirst) return true;
      await navigator.maybePop();
      if (identical(appRouteObserver.top, top)) return false;
    }
    return false;
  }

  static Future<void> openAncestor(String route, String id) async {
    final existing = appRouteObserver.find(route, id);
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) return;
    if (existing == null) {
      if (await returnHome() && navigator.mounted) {
        navigator.pushNamed(route, arguments: id);
      }
      return;
    }
    while (navigator.mounted) {
      final top = appRouteObserver.top;
      if (top == null || top == existing || top.isFirst) return;
      await navigator.maybePop();
      if (identical(appRouteObserver.top, top)) return;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AppSpacing.isDesktopLayout(context)) return child;
    final width = MediaQuery.sizeOf(context).width >= 1250 ? 228.0 : 185.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DesktopSidebar(width: width),
        Expanded(child: child),
      ],
    );
  }
}

class _DesktopSidebar extends StatefulWidget {
  const _DesktopSidebar({required this.width});

  final double width;

  @override
  State<_DesktopSidebar> createState() => _DesktopSidebarState();
}

class _DesktopSidebarState extends State<_DesktopSidebar> {
  static const _sections = [
    (
      AppRoutes.home,
      Icons.library_books_outlined,
      Icons.library_books,
      'Library',
    ),
    (AppRoutes.books, Icons.menu_book_outlined, Icons.menu_book, 'Books'),
    (AppRoutes.search, Icons.search, Icons.search, 'Search'),
    (
      AppRoutes.aiChat,
      Icons.auto_awesome_outlined,
      Icons.auto_awesome,
      'AI Chat',
    ),
    (
      AppRoutes.review,
      Icons.event_repeat_outlined,
      Icons.event_repeat,
      'Review',
    ),
    (AppRoutes.favorites, Icons.star_outline, Icons.star, 'Favorites'),
    (AppRoutes.settings, Icons.settings_outlined, Icons.settings, 'Settings'),
  ];

  bool _switchingSection = false;

  static int _indexFor(String? route) {
    route = switch (route) {
      AppRoutes.studySchedule ||
      AppRoutes.reviews ||
      AppRoutes.flashcardsList ||
      AppRoutes.flashcardStudy => AppRoutes.review,
      AppRoutes.bookDetails => AppRoutes.books,
      _ => route,
    };
    final index = _sections.indexWhere((s) => s.$1 == route);
    return index < 0 ? 0 : index;
  }

  Future<void> _open(String route) async {
    final top = appRouteObserver.top;
    if (_switchingSection || top?.settings.name == route) return;
    // The navigator also owns dialogs. Let a dialog finish before changing
    // sections, even when the sidebar is outside its modal barrier.
    if (top != null && !top.isCurrent) return;
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) return;
    _switchingSection = true;
    try {
      if (await DesktopFrame.returnHome() &&
          mounted &&
          navigator.mounted &&
          route != AppRoutes.home) {
        navigator.pushNamed(route);
      }
    } finally {
      _switchingSection = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.width;
    final theme = Theme.of(context);
    return Container(
      width: width,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF143D2E), AppColors.forestDark, Color(0xFF07281F)],
        ),
      ),
      child: Theme(
        // NavigationRail positions its own hover ink around the icon.
        // Our destinations paint a single highlight across the label row.
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(primary: Colors.transparent),
        ),
        child: ValueListenableBuilder<String?>(
          valueListenable: appRouteObserver.current,
          builder: (context, route, _) {
            final selected = _indexFor(route);
            final compact = MediaQuery.sizeOf(context).height < 650;
            final stackedBrand = !compact && width >= 228;
            final brandName = Text(
              AppInfo.name,
              style: librarySerif(25, color: AppColors.ivory),
            );
            return NavigationRail(
              selectedIndex: selected,
              labelType: NavigationRailLabelType.none,
              groupAlignment: -1,
              scrollable: true,
              minWidth: width - 24,
              useIndicator: false,
              backgroundColor: Colors.transparent,
              onDestinationSelected: (index) => _open(_sections[index].$1),
              leading: Padding(
                padding: EdgeInsets.fromLTRB(20, compact ? 12 : 24, 20, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (stackedBrand)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.menu_book_rounded,
                            size: 43,
                            color: AppColors.ivory,
                          ),
                          const SizedBox(height: 5),
                          brandName,
                        ],
                      )
                    else
                      Row(
                        children: [
                          const Icon(
                            Icons.menu_book_rounded,
                            size: 30,
                            color: AppColors.ivory,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: brandName,
                            ),
                          ),
                        ],
                      ),
                    SizedBox(height: compact ? 14 : 24),
                    const Divider(color: Color(0x698CA68A)),
                  ],
                ),
              ),
              trailingAtBottom: true,
              trailing: const Padding(
                padding: EdgeInsets.fromLTRB(20, 10, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Divider(color: Color(0x698CA68A)),
                    SizedBox(height: 9),
                    AccountSwitcherButton(showName: true),
                  ],
                ),
              ),
              destinations: [
                for (final (index, section) in _sections.indexed)
                  NavigationRailDestination(
                    icon: _RailDestinationSurface(
                      selected: index == selected,
                      child: SizedBox(
                        width: width - 24,
                        height: compact ? 42 : 49,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              Icon(
                                index == selected ? section.$3 : section.$2,
                                size: 24,
                                color: AppColors.ivory,
                              ),
                              const SizedBox(width: 15),
                              Expanded(
                                child: Text(
                                  section.$4,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: librarySerif(
                                    17,
                                    color: AppColors.ivory,
                                    weight: index == selected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    label: const SizedBox.shrink(),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RailDestinationSurface extends StatefulWidget {
  const _RailDestinationSurface({required this.selected, required this.child});

  final bool selected;
  final Widget child;

  @override
  State<_RailDestinationSurface> createState() =>
      _RailDestinationSurfaceState();
}

class _RailDestinationSurfaceState extends State<_RailDestinationSurface> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    cursor: SystemMouseCursors.click,
    child: Ink(
      decoration: BoxDecoration(
        borderRadius: AppRadii.mdAll,
        color: widget.selected
            ? AppColors.railSelection
            : _hovered
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.transparent,
      ),
      child: widget.child,
    ),
  );
}

/// Item tiles as a vertical list on phones and a card grid on desktop.
class AdaptiveItemList extends StatelessWidget {
  const AdaptiveItemList({
    super.key,
    required this.children,
    this.minItemWidth = 340,
  });

  final List<Widget> children;
  final double minItemWidth;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    if (AppSpacing.isDesktopLayout(context)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: ResponsiveGrid(
          minItemWidth: minItemWidth,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: children,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final child in children)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: child,
          ),
      ],
    );
  }
}
