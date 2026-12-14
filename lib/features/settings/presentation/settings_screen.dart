import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/transient_snack_bar.dart';
import '../../../core/backup/backup_manifest.dart';
import '../../../core/backup/backup_providers.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/navigation/shell_tab.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/content_container.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/scroll_edge_arrows.dart';
import '../../ai_assistant/data/ai_providers.dart';
import '../../ai_assistant/domain/ai_provider.dart';
import '../../ai_assistant/presentation/ai_cache_diagnostics.dart';
import '../../ai_assistant/presentation/ai_endpoint_profiles_section.dart';
import '../../ai_assistant/presentation/ai_settings_section.dart';
import '../../ai_assistant/presentation/failed_ai_requests_screen.dart';
import '../../agent_bridge/agent_bridge_section.dart';
import '../../cloud_account/cloud_account_provider.dart';
import '../../cloud_account/cloud_account_section.dart';
import '../../library_accounts/data/library_accounts_controller.dart';
import '../../library_accounts/presentation/library_accounts_section.dart';
import '../../manual_entry/presentation/manual_entry_settings_section.dart';

/// App settings — Accounts, cloud sync, AI Assistant, Backup & Restore.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.initialSection,
    this.embeddedInShell = false,
  });

  /// `ai` focuses AI Assistant. `advanced` opens Advanced Settings.
  final String? initialSection;

  final bool embeddedInShell;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _aiKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _scrollToSectionIfNeeded();
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSection != oldWidget.initialSection) {
      _scrollToSectionIfNeeded();
    }
  }

  void _scrollToSectionIfNeeded() {
    if (widget.initialSection != 'ai') return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _aiKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 300),
          alignment: 0.1,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = AppSpacing.pageInsets(context);
    final advanced = widget.initialSection == 'advanced';

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embeddedInShell,
        title: Text(advanced ? 'Advanced Settings' : 'Settings'),
      ),
      body: ScrollEdgeArrows(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            page.left,
            AppSpacing.sm,
            page.right,
            AppSpacing.xxl,
          ),
          children: [
            ContentContainer(
              maxWidth: AppSpacing.contentWidth(context),
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: advanced
                    ? [
                        const AiEndpointProfilesSection(),
                        const SizedBox(height: AppSpacing.xl),
                        const AiCacheDiagnostics(),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.error_outline),
                          title: const Text('Failed AI requests'),
                          onTap: () => showFailedAiRequestsScreen(context),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        const AgentBridgeSection(),
                        const SizedBox(height: AppSpacing.xl),
                        const ManualEntrySettingsSection(),
                      ]
                    : [
                        const _AppearanceSection(),
                        const SizedBox(height: AppSpacing.md),
                        _SettingsGroups(
                          aiKey: _aiKey,
                          openSection: widget.initialSection,
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.tune),
                          title: const Text('Advanced Settings'),
                          subtitle: const Text(
                            'API profiles, diagnostics, agent access, and JSON import',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => ShellNavigation.openSettings(
                            context,
                            section: 'advanced',
                          ),
                        ),
                      ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The larger settings areas, each folded into one row that shows what is set
/// now. The controls themselves are built only when a row is opened.
class _SettingsGroups extends ConsumerWidget {
  const _SettingsGroups({required this.aiKey, required this.openSection});

  final GlobalKey aiKey;

  /// `accounts` or `ai` starts with that row open.
  final String? openSection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cloud = ref.watch(cloudAccountProvider);
    final ai = ref.watch(aiSettingsStateProvider).valueOrNull;
    final lastBackup = ref.watch(lastBackupInfoProvider).valueOrNull;

    Widget group({
      required String section,
      required IconData icon,
      required String title,
      required String summary,
      required List<Widget> children,
    }) {
      final open = openSection == section;
      return ExpansionTile(
        // A deep link to another section arrives as a rebuild of this same
        // screen, so the row has to be recreated to open.
        key: ValueKey('$section-$open'),
        initiallyExpanded: open,
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(summary, maxLines: 1, overflow: TextOverflow.ellipsis),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: AppSpacing.md),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        shape: const Border(),
        collapsedShape: const Border(),
        children: children,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        group(
          section: 'accounts',
          icon: Icons.people_outline,
          title: 'Accounts',
          summary: ref.watch(activeLibraryAccountProvider).name,
          children: const [LibraryAccountsSection()],
        ),
        group(
          section: 'cloud',
          icon: Icons.cloud_outlined,
          title: 'Private Cloud Account',
          summary: cloud.username == null
              ? 'Not signed in'
              : '${cloud.username} • Sync ${cloud.syncEnabled ? 'on' : 'off'}',
          children: const [CloudAccountSection()],
        ),
        KeyedSubtree(
          key: aiKey,
          child: group(
            section: 'ai',
            icon: Icons.auto_awesome_outlined,
            title: 'AI Assistant',
            summary: ai == null
                ? 'Provider, model, and language'
                : '${ai.provider.displayName} • '
                      '${ai.configured ? 'Ready' : 'Not set up'}',
            children: const [AiSettingsSection()],
          ),
        ),
        group(
          section: 'backup',
          icon: Icons.backup_outlined,
          title: 'Backup & Restore',
          summary: lastBackup == null
              ? 'No backup created yet'
              : 'Last backup ${_formatDateTime(lastBackup.createdAt)}',
          children: [
            Text(
              'Backups are not encrypted. Store them somewhere safe. '
              'API keys are never included.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const _BackupRestoreCard(),
          ],
        ),
      ],
    );
  }
}

class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode =
        ref.watch(themeModeProvider).valueOrNull ?? ThemeMode.system;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Appearance'),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(
              value: ThemeMode.system,
              icon: Icon(Icons.brightness_auto),
              label: Text('System'),
            ),
            ButtonSegment(
              value: ThemeMode.light,
              icon: Icon(Icons.light_mode_outlined),
              label: Text('Light'),
            ),
            ButtonSegment(
              value: ThemeMode.dark,
              icon: Icon(Icons.dark_mode_outlined),
              label: Text('Dark'),
            ),
          ],
          selected: {mode},
          onSelectionChanged: (selection) =>
              setThemeMode(ref, selection.single),
        ),
      ],
    );
  }
}

class _BackupRestoreCard extends ConsumerWidget {
  const _BackupRestoreCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final progress = ref.watch(backupUiControllerProvider);
    final lastAsync = ref.watch(lastBackupInfoProvider);
    final busy = progress.phase.isBusy;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            lastAsync.when(
              loading: () => const Text('Checking last backup…'),
              error: (_, _) => const Text('No backup created yet'),
              data: (info) {
                if (info == null) {
                  return Text(
                    'No backup created yet',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  );
                }
                final when = _formatDateTime(info.createdAt);
                final size = _formatBytes(info.sizeBytes);
                return Text(
                  'Last backup:\n$when\n$size'
                  '${info.materialFileCount != null ? ' • ${info.materialFileCount} materials' : ''}',
                  style: theme.textTheme.bodyMedium,
                );
              },
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: busy
                  ? null
                  : () => ref
                        .read(backupUiControllerProvider.notifier)
                        .createAndExportBackup(),
              icon: const Icon(Icons.backup_outlined),
              label: const Text('Create Full Backup'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: busy ? null : () => _onRestorePressed(context, ref),
              icon: Icon(
                Icons.restore_outlined,
                color: busy ? null : theme.colorScheme.error,
              ),
              label: Text(
                'Restore Backup',
                style: TextStyle(color: busy ? null : theme.colorScheme.error),
              ),
            ),
            if (progress.phase != BackupPhase.idle) ...[
              const SizedBox(height: 16),
              _ProgressPanel(progress: progress),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _onRestorePressed(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(backupUiControllerProvider.notifier);
    final manifest = await controller.pickAndValidateBackup();
    if (manifest == null || !context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _RestoreConfirmDialog(manifest: manifest),
    );
    if (confirmed != true || !context.mounted) {
      controller.reset();
      return;
    }

    final ok = await controller.confirmRestorePending();
    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const TransientSnackBar(
          content: Text('StudyDesk restored successfully.'),
        ),
      );
    }
  }
}

class _RestoreConfirmDialog extends StatelessWidget {
  const _RestoreConfirmDialog({required this.manifest});

  final BackupManifest manifest;

  @override
  Widget build(BuildContext context) {
    final when = _formatDateTime(manifest.createdAt.toLocal());
    return AlertDialog(
      title: const Text('Restore StudyDesk?'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Backup created:\n$when'),
            const SizedBox(height: 12),
            Text(
              'App version: ${manifest.appVersion}\n'
              'Database schema: ${manifest.databaseSchemaVersion}\n'
              'Materials: ${manifest.materialFileCount}\n'
              'Platform: ${manifest.platform}',
            ),
            const SizedBox(height: 16),
            Text(
              'Restoring this backup will replace the StudyDesk data '
              'currently stored on this device.\n\n'
              'This cannot be undone unless you create a backup of the '
              'current data first.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Restore'),
        ),
      ],
    );
  }
}

class _ProgressPanel extends StatelessWidget {
  const _ProgressPanel({required this.progress});

  final BackupProgress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isError = progress.phase == BackupPhase.error;
    final isSuccess = progress.phase == BackupPhase.success;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isError
            ? theme.colorScheme.errorContainer.withValues(alpha: 0.45)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (progress.phase.isBusy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(
                    isError
                        ? Icons.error_outline
                        : isSuccess
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    size: 20,
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    progress.message.isEmpty
                        ? progress.phase.name
                        : progress.message,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            if (progress.materialsTotal > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Materials ${progress.materialsDone} / ${progress.materialsTotal}',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: progress.materialsDone / progress.materialsTotal,
              ),
            ],
            if (progress.resultFileName != null) ...[
              const SizedBox(height: 8),
              Text(progress.resultFileName!, style: theme.textTheme.bodySmall),
            ],
            if (progress.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                progress.errorMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

String _formatDateTime(DateTime value) {
  String two(int n) => n.toString().padLeft(2, '0');
  final local = value.toLocal();
  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final ampm = local.hour >= 12 ? 'PM' : 'AM';
  const months = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${months[local.month - 1]} ${local.day}, ${local.year} • '
      '$hour12:${two(local.minute)} $ampm';
}
