import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/i18n/tr.dart';
import '../../core/i18n/tr_widgets.dart';
import '../../core/config/ptw_config.dart';
import '../../core/logging/error_log.dart';
import '../../core/utils/kp_parser.dart';
import '../../domain/ptw_engine.dart';
import '../../state/ptw_controller.dart';
import '../../theme/alstom_brand_theme.dart';
import '../widgets/alstom_widgets.dart';
import 'new_request_screen.dart';
import 'permits_list_detail_view.dart';
import 'register_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  final _nameCtrl = TextEditingController();
  PtwRole? _lastRole;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _snack(BuildContext context, String msg) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _exportBackup(BuildContext context, PtwController ctrl) async {
    try {
      final json = await ctrl.exportBackup();
      final stamp = PtwFormatters.isoDate();
      await Share.shareXFiles(
        [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(json)),
            mimeType: 'application/json',
            name: 'ptw-online-backup-$stamp.json',
          ),
        ],
        fileNameOverrides: ['ptw-online-backup-$stamp.json'],
      );
    } catch (e, st) {
      ErrorLog.record('backup.export', e, st);
      if (!context.mounted) return;
      await Clipboard.setData(ClipboardData(text: await ctrl.exportBackup()));
      _snack(context,
          'Could not save the file · backup JSON copied to clipboard instead');
    }
  }

  Future<void> _importBackup(BuildContext context, PtwController ctrl) async {
    final textCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import backup'),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Paste the content of a PTW Online backup (.json). All permits on '
                'this device will be replaced; the current data is kept as a '
                'device backup first.',
              ),
              const SizedBox(height: AlstomSpacing.md),
              TextField(
                controller: textCtrl,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Backup JSON',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Replace with backup'),
          ),
        ],
      ),
    );
    final json = textCtrl.text;
    textCtrl.dispose();
    if (ok != true || !context.mounted) return;
    try {
      final count = await ctrl.importBackup(json);
      if (context.mounted) _snack(context, 'Backup imported · $count permits');
    } on FormatException catch (e) {
      if (context.mounted)
        _snack(context, 'Import failed: ${e.message}. Nothing was changed.');
    } catch (e, st) {
      ErrorLog.record('backup.import', e, st);
      if (context.mounted)
        _snack(context, 'Import failed. Nothing was changed.');
    }
  }

  Future<void> _guard(
      BuildContext context, Future<void> Function() fn, String done) async {
    try {
      await fn();
      if (context.mounted) _snack(context, done);
    } catch (e, st) {
      ErrorLog.record('home.action', e, st);
      if (context.mounted) _snack(context, 'Failed: $e');
    }
  }

  Future<void> _changePassword(BuildContext context, PtwController ctrl) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    final pw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: c1,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'New password (12+ characters)')),
            TextField(
                controller: c2,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'Repeat new password')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(c1.text),
              child: const Text('Save')),
        ],
      ),
    );
    final repeat = c2.text;
    c1.dispose();
    c2.dispose();
    if (pw == null || !context.mounted) return;
    if (pw.length < 12 || pw != repeat) {
      _snack(context, 'Use at least 12 characters and type it twice the same.');
      return;
    }
    await _guard(context, () => ctrl.changePassword(pw), 'Password changed');
  }

  Future<void> _copyErrorLog(BuildContext context) async {
    final entries = await ErrorLog.entries();
    final text = entries
        .map((e) =>
            '${DateTime.fromMillisecondsSinceEpoch(e.timestamp).toIso8601String()} '
            '[${e.source}] ${e.actor.isNotEmpty ? '(${e.actor}) ' : ''}${e.message}')
        .join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      _snack(context, '${entries.length} error log entries copied');
    }
  }

  Future<void> _confirmReset(BuildContext context, PtwController ctrl) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Replace all permits with sample data?'),
        content: const Text(
          'Every permit on this device will be replaced by the sample demo '
          'permits. The current data is kept once as a device backup, but you '
          'should export a JSON backup first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop('export'),
            child: const Text('Export backup first'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AlstomColors.accessibleRed,
              foregroundColor: AlstomColors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop('reset'),
            child: const Text('Reset to sample data'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    if (choice == 'export') {
      await _exportBackup(context, ctrl);
      return;
    }
    if (choice != 'reset') return;
    await ctrl.resetDemoData();
    _snack(context,
        'Sample permits restored · previous data kept as device backup');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ptwControllerProvider);
    final ctrl = ref.read(ptwControllerProvider.notifier);
    final now = DateTime.now();

    if (_lastRole != state.role) {
      _lastRole = state.role;
      _nameCtrl.text = state.currentUserName;
    }

    if (state.loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final taskCount = PtwEngine.todosForRole(
      state.projectPermits,
      state.role,
      state.permits,
      now,
      userName: state.currentUserName,
    ).length;

    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final body = switch (state.activeTab) {
      PtwTab.tasks => const PermitsListDetailView(tasksOnly: true),
      PtwTab.permits => const PermitsListDetailView(tasksOnly: false),
      PtwTab.newRequest => const NewRequestScreen(),
      PtwTab.register => const RegisterScreen(),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;
        return Scaffold(
          body: Column(
            children: [
              _buildTopHeader(context, state, ctrl, isWide),
              if (state.storageError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AlstomSpacing.lg,
                    AlstomSpacing.sm,
                    AlstomSpacing.lg,
                    0,
                  ),
                  child: AlstomBanner(
                    tone: AlstomBannerTone.error,
                    child: Text(state.storageError!),
                  ),
                ),
              if (state.storageNearlyFull)
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    AlstomSpacing.lg,
                    AlstomSpacing.sm,
                    AlstomSpacing.lg,
                    0,
                  ),
                  child: AlstomBanner(
                    tone: AlstomBannerTone.warning,
                    child: Text(
                      'This device\'s storage is almost full (photos take most of it). '
                      'Export a JSON backup from the menu now. Soon new changes '
                      'cannot be saved here.',
                    ),
                  ),
                ),
              if (state.pendingSyncCount > 0 || state.refusedSync.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AlstomSpacing.lg,
                    AlstomSpacing.sm,
                    AlstomSpacing.lg,
                    0,
                  ),
                  child: AlstomBanner(
                    tone: state.refusedSync.isNotEmpty
                        ? AlstomBannerTone.error
                        : AlstomBannerTone.warning,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (state.pendingSyncCount > 0)
                          Text(
                            '${state.pendingSyncCount} book-in/out change(s) saved on this '
                            'device only, waiting for a connection. Not yet on the server.',
                          ),
                        for (final e in state.refusedSync)
                          Text(
                            'Refused by the server: ${e.permit.number ?? e.permit.id} — '
                            '${e.refusal}. Redo it on the current permit.',
                          ),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (state.pendingSyncCount > 0)
                              TextButton(
                                onPressed: () => _guard(
                                  context,
                                  ctrl.syncOutbox,
                                  'Sync attempted',
                                ),
                                child: const Text('Sync now'),
                              ),
                            if (state.refusedSync.isNotEmpty)
                              TextButton(
                                onPressed: ctrl.dismissRefusedSync,
                                child: const Text('Dismiss'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AlstomSpacing.lg,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  border: Border(
                    bottom: BorderSide(color: cs.outlineVariant),
                  ),
                ),
                child: Text(
                  state.remote
                      ? 'Connected to the PTW server · changes are saved for your projects and logged.'
                      : 'Demo mode on this device · sample data only · saved locally on this device.',
                  style: tt.bodySmall,
                ),
              ),
              if (isWide) _buildDesktopTabBar(context, state, ctrl, taskCount),
              Expanded(child: body),
            ],
          ),
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: state.activeTab.index,
                  onDestinationSelected: (i) => ctrl.setTab(PtwTab.values[i]),
                  destinations: [
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: taskCount > 0,
                        backgroundColor: AlstomColors.signalRed,
                        label: Text('$taskCount'),
                        child: const Icon(Icons.assignment_turned_in_outlined),
                      ),
                      label: tr('My tasks'),
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.list_alt_rounded),
                      label: tr('All permits'),
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.add_circle_outline_rounded),
                      label: tr('New request'),
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.table_chart_outlined),
                      label: tr('Register'),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildTopHeader(
    BuildContext context,
    PtwState state,
    PtwController ctrl,
    bool isWide,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final brandBlock = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isDark)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AlstomColors.white,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Image.asset(AlstomBrandAssets.alstomLogo, height: 22),
          )
        else
          Image.asset(AlstomBrandAssets.alstomLogo, height: 24),
        const SizedBox(width: 10),
        Container(
          width: 1.5,
          height: 22,
          color: cs.outlineVariant,
        ),
        const SizedBox(width: 10),
        Text(
          'PTW Online',
          style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );

    final projectDropdown = DropdownButtonFormField<ProjectCode>(
      initialValue: state.project,
      isExpanded: true,
      decoration: trDecoration(const InputDecoration(
        labelText: 'Project',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      )),
      items: [
        for (final p in kProjects.values)
          if (state.availableProjects.contains(p.code))
            DropdownMenuItem(
              value: p.code,
              child: Text(
                p.displayLabel,
                overflow: TextOverflow.ellipsis,
                style: tt.bodyMedium,
              ),
            ),
      ],
      onChanged: (v) {
        if (v != null) ctrl.setProject(v);
      },
    );

    final roleDropdown = DropdownButtonFormField<PtwRole>(
      initialValue: state.role,
      isExpanded: true,
      decoration: trDecoration(const InputDecoration(
        labelText: 'Acting as',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      )),
      items: [
        for (final r in state.availableRoles)
          DropdownMenuItem(
            value: r,
            child: Text(
              r.label,
              overflow: TextOverflow.ellipsis,
              style: tt.bodyMedium,
            ),
          ),
      ],
      onChanged: (v) {
        if (v != null) ctrl.setRole(v);
      },
    );

    // Server mode: the name comes from the admin-managed profile.
    final nameField = TextField(
      controller: _nameCtrl,
      readOnly: state.remote,
      onChanged: state.remote ? null : ctrl.setCurrentUserName,
      decoration: InputDecoration(
        labelText: state.remote
            ? 'Signed in · ${state.account?.company ?? ''}'
            : 'Your name',
        hintText: 'Name for approvals',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    );

    final controls = isWide
        ? Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(width: 210, child: projectDropdown),
              SizedBox(width: 230, child: roleDropdown),
              SizedBox(width: 190, child: nameField),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: projectDropdown),
                  const SizedBox(width: 10),
                  Expanded(child: roleDropdown),
                ],
              ),
              const SizedBox(height: 8),
              nameField,
            ],
          );

    final utilityActions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const LanguageButton(),
        IconButton(
          tooltip: tr(state.isDarkMode ? 'Light mode' : 'Dark mode'),
          onPressed: ctrl.toggleDarkMode,
          icon: Icon(
            state.isDarkMode
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
          ),
        ),
        PopupMenuButton<String>(
          tooltip: tr('More options'),
          onSelected: (v) async {
            switch (v) {
              case 'export':
                await _exportBackup(context, ctrl);
              case 'import':
                await _importBackup(context, ctrl);
              case 'errors':
                await _copyErrorLog(context);
              case 'reset':
                await _confirmReset(context, ctrl);
              case 'refresh':
                await _guard(
                    context, ctrl.refreshFromServer, 'Permits reloaded');
              case 'password':
                await _changePassword(context, ctrl);
              case 'signout':
                await ctrl.signOut();
            }
          },
          itemBuilder: (_) => state.remote
              ? const [
                  PopupMenuItem(
                      value: 'refresh', child: Text('Reload from server')),
                  PopupMenuItem(
                      value: 'export', child: Text('Export backup (JSON)')),
                  PopupMenuItem(value: 'errors', child: Text('Copy error log')),
                  PopupMenuDivider(),
                  PopupMenuItem(
                      value: 'password', child: Text('Change password')),
                  PopupMenuItem(value: 'signout', child: Text('Sign out')),
                ]
              : const [
                  PopupMenuItem(
                    value: 'export',
                    child: Text('Export backup (JSON)'),
                  ),
                  PopupMenuItem(
                    value: 'import',
                    child: Text('Import backup (JSON)'),
                  ),
                  PopupMenuItem(
                    value: 'errors',
                    child: Text('Copy error log'),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'reset',
                    child: Text('Reset sample demo data…'),
                  ),
                ],
        ),
      ],
    );

    return Material(
      color: cs.surface,
      child: SafeArea(
        bottom: false,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AlstomSpacing.lg,
            vertical: AlstomSpacing.md,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: cs.outlineVariant),
            ),
          ),
          child: isWide
              ? Row(
                  children: [
                    brandBlock,
                    const SizedBox(width: AlstomSpacing.lg),
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: controls,
                      ),
                    ),
                    const SizedBox(width: 6),
                    utilityActions,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: brandBlock,
                            ),
                          ),
                        ),
                        utilityActions,
                      ],
                    ),
                    const SizedBox(height: AlstomSpacing.sm),
                    controls,
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildDesktopTabBar(
    BuildContext context,
    PtwState state,
    PtwController ctrl,
    int taskCount,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    Widget tabBtn(PtwTab tab, String label, {int? badge}) {
      final active = state.activeTab == tab;
      return InkWell(
        onTap: () => ctrl.setTab(tab),
        child: Container(
          height: AlstomTouchTargets.minTarget,
          padding: const EdgeInsets.symmetric(horizontal: AlstomSpacing.lg),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? AlstomColors.signalRed : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: tt.labelLarge?.copyWith(
                  color: active ? cs.onSurface : cs.onSurfaceVariant,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
              if (badge != null && badge > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: AlstomColors.signalRed,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badge',
                    style: tt.labelSmall?.copyWith(color: AlstomColors.white),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: AlstomSpacing.lg),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(bottom: BorderSide(color: cs.outlineVariant)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            tabBtn(PtwTab.tasks, 'My tasks', badge: taskCount),
            tabBtn(PtwTab.permits, 'All permits'),
            tabBtn(PtwTab.newRequest, 'New request'),
            tabBtn(PtwTab.register, 'Register'),
          ],
        ),
      ),
    );
  }
}
