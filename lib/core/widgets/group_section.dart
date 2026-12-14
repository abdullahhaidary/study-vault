import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'library_design.dart';

/// A lightweight section heading with optional overflow actions.
///
/// Used for subject groups and lesson groups — not a large card.
class GroupSectionHeader extends StatelessWidget {
  const GroupSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onEdit,
    this.onDelete,
    this.onMoveToStart,
    this.onMoveUp,
    this.onMoveDown,
    this.onMoveToEnd,
    this.showTitle = true,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onMoveToStart;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onMoveToEnd;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasActions =
        onEdit != null ||
        onDelete != null ||
        onMoveToStart != null ||
        onMoveUp != null ||
        onMoveDown != null ||
        onMoveToEnd != null;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showTitle)
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (hasActions)
            PopupMenuButton<_GroupAction>(
              tooltip: 'Group options',
              onSelected: (action) {
                switch (action) {
                  case _GroupAction.edit:
                    onEdit?.call();
                  case _GroupAction.delete:
                    onDelete?.call();
                  case _GroupAction.moveToStart:
                    onMoveToStart?.call();
                  case _GroupAction.moveUp:
                    onMoveUp?.call();
                  case _GroupAction.moveDown:
                    onMoveDown?.call();
                  case _GroupAction.moveToEnd:
                    onMoveToEnd?.call();
                }
              },
              itemBuilder: (context) => [
                if (onMoveToStart != null)
                  const PopupMenuItem(
                    value: _GroupAction.moveToStart,
                    child: Text('Move to top'),
                  ),
                if (onMoveUp != null)
                  const PopupMenuItem(
                    value: _GroupAction.moveUp,
                    child: Text('Move up'),
                  ),
                if (onMoveDown != null)
                  const PopupMenuItem(
                    value: _GroupAction.moveDown,
                    child: Text('Move down'),
                  ),
                if (onMoveToEnd != null)
                  const PopupMenuItem(
                    value: _GroupAction.moveToEnd,
                    child: Text('Move to bottom'),
                  ),
                if (onEdit != null)
                  const PopupMenuItem(
                    value: _GroupAction.edit,
                    child: Text('Edit group'),
                  ),
                if (onDelete != null)
                  PopupMenuItem(
                    value: _GroupAction.delete,
                    child: Text(
                      'Delete group',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
              ],
              icon: Icon(Icons.more_vert, color: theme.colorScheme.outline),
            ),
        ],
      ),
    );
  }
}

enum _GroupAction { moveToStart, moveUp, moveDown, moveToEnd, edit, delete }

/// Compact list tile for items under a group heading.
///
/// Shows icon, title, subtitle, and either a chevron or a single overflow menu.
class GroupedItemTile extends StatelessWidget {
  const GroupedItemTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.onDownload,
    this.onMoveToStart,
    this.onMoveUp,
    this.onMoveDown,
    this.onMoveToEnd,
    this.editLabel = 'Edit',
    this.deleteLabel = 'Delete',
    this.number,
    this.trailing,
    this.libraryRow = false,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onDownload;
  final VoidCallback? onMoveToStart;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onMoveToEnd;
  final String editLabel;
  final String deleteLabel;
  final int? number;
  final Widget? trailing;
  final bool libraryRow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasMenu =
        onEdit != null ||
        onDelete != null ||
        onDownload != null ||
        onMoveToStart != null ||
        onMoveUp != null ||
        onMoveDown != null ||
        onMoveToEnd != null;

    final itemInset = libraryRow ? AppSpacing.md : AppSpacing.sm;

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
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: libraryRow
                    ? (number == null ? 70 : 59)
                    : AppTouch.min,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: itemInset,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: AppRadii.smAll,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: number == null
                            ? Icon(
                                icon,
                                size: libraryRow ? 29 : 20,
                                color: colors.onPrimaryContainer,
                              )
                            : SizedBox(
                                width: 20,
                                child: Text(
                                  '$number',
                                  textAlign: TextAlign.center,
                                  style: librarySerif(
                                    17,
                                    color: colors.onPrimaryContainer,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (libraryRow && number == null) ...[
                      Container(
                        width: 1,
                        height: 34,
                        color: colors.outlineVariant,
                      ),
                      const SizedBox(width: AppSpacing.md),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            title,
                            style: libraryRow
                                ? librarySerif(
                                    number == null ? 22 : 19,
                                    color: colors.onSurface,
                                  )
                                : theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      trailing!,
                    ],
                    if (hasMenu)
                      const SizedBox(width: AppTouch.min, height: AppTouch.min)
                    else
                      Icon(
                        Icons.chevron_right,
                        color: theme.colorScheme.outline,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (hasMenu)
            PositionedDirectional(
              end: itemInset,
              top: 0,
              bottom: 0,
              child: Center(
                child: PopupMenuButton<_ItemAction>(
                  tooltip: 'Options',
                  onSelected: (action) {
                    switch (action) {
                      case _ItemAction.download:
                        onDownload?.call();
                      case _ItemAction.edit:
                        onEdit?.call();
                      case _ItemAction.delete:
                        onDelete?.call();
                      case _ItemAction.moveToStart:
                        onMoveToStart?.call();
                      case _ItemAction.moveUp:
                        onMoveUp?.call();
                      case _ItemAction.moveDown:
                        onMoveDown?.call();
                      case _ItemAction.moveToEnd:
                        onMoveToEnd?.call();
                    }
                  },
                  itemBuilder: (context) => [
                    if (onMoveToStart != null)
                      const PopupMenuItem(
                        value: _ItemAction.moveToStart,
                        child: Text('Move to top'),
                      ),
                    if (onMoveUp != null)
                      const PopupMenuItem(
                        value: _ItemAction.moveUp,
                        child: Text('Move up'),
                      ),
                    if (onMoveDown != null)
                      const PopupMenuItem(
                        value: _ItemAction.moveDown,
                        child: Text('Move down'),
                      ),
                    if (onMoveToEnd != null)
                      const PopupMenuItem(
                        value: _ItemAction.moveToEnd,
                        child: Text('Move to bottom'),
                      ),
                    if (onDownload != null)
                      const PopupMenuItem(
                        value: _ItemAction.download,
                        child: Text('Download'),
                      ),
                    if (onEdit != null)
                      PopupMenuItem(
                        value: _ItemAction.edit,
                        child: Text(editLabel),
                      ),
                    if (onDelete != null)
                      PopupMenuItem(
                        value: _ItemAction.delete,
                        child: Text(
                          deleteLabel,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                  ],
                  icon: Icon(Icons.more_vert, color: theme.colorScheme.outline),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _ItemAction {
  moveToStart,
  moveUp,
  moveDown,
  moveToEnd,
  download,
  edit,
  delete,
}
