import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/ptw_config.dart';
import '../../domain/ptw_engine.dart';
import '../../state/ptw_controller.dart';
import '../../theme/alstom_brand_theme.dart';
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ptwControllerProvider);
    final ctrl = ref.read(ptwControllerProvider.notifier);
    final now = DateTime.now();

    if (_lastRole != state.role) {
      _lastRole = state.role;
      _nameCtrl.text = state.roleNames[state.role.code] ?? '';
    }

    if (state.loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final taskCount = state.projectPermits
        .where(
          (p) => PtwEngine.todoForRole(p, state.role, state.permits, now) != null,
        )
        .length;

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
                  'Demo mode on this device · sample data only · saved locally on this device.',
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
                      label: 'My tasks',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.list_alt_rounded),
                      label: 'All permits',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.add_circle_outline_rounded),
                      label: 'New request',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.table_chart_outlined),
                      label: 'Register',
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
      decoration: const InputDecoration(
        labelText: 'Project',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      items: [
        for (final p in kProjects.values)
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
      decoration: const InputDecoration(
        labelText: 'Acting as',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      items: [
        for (final r in PtwRole.values)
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

    final nameField = TextField(
      controller: _nameCtrl,
      onChanged: ctrl.setCurrentUserName,
      decoration: const InputDecoration(
        labelText: 'Your name',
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
        IconButton(
          tooltip: state.isDarkMode ? 'Light mode' : 'Dark mode',
          onPressed: ctrl.toggleDarkMode,
          icon: Icon(
            state.isDarkMode
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'More options',
          onSelected: (v) async {
            if (v == 'reset') {
              await ctrl.resetDemoData();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Sample permits restored')),
                );
              }
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'reset',
              child: Text('Reset sample demo data'),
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
                        alignment: Alignment.centerRight,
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
                        brandBlock,
                        const Spacer(),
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
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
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
