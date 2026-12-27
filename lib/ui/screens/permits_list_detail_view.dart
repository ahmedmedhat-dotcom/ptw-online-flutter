import 'dart:convert';

import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/i18n/tr_widgets.dart';
import '../../core/config/ptw_config.dart';
import '../../core/utils/site_brief_formatter.dart';
import '../../data/models/permit_models.dart';
import '../../domain/ptw_engine.dart';
import '../../state/ptw_controller.dart';
import '../../theme/alstom_brand_theme.dart';
import '../widgets/alstom_widgets.dart';
import 'permit_detail_screen.dart';

class PermitsListDetailView extends ConsumerStatefulWidget {
  const PermitsListDetailView({
    super.key,
    required this.tasksOnly,
  });

  final bool tasksOnly;

  @override
  ConsumerState<PermitsListDetailView> createState() =>
      _PermitsListDetailViewState();
}

class _PermitsListDetailViewState extends ConsumerState<PermitsListDetailView> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ptwControllerProvider);
    final ctrl = ref.read(ptwControllerProvider.notifier);
    final now = DateTime.now();
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final proj = kProjects[state.project]!;

    if (_searchCtrl.text != state.searchQuery) {
      _searchCtrl.text = state.searchQuery;
      _searchCtrl.selection = TextSelection.collapsed(
        offset: _searchCtrl.text.length,
      );
    }

    final projectPermits = state.projectPermits.toList()
      ..sort((a, b) => b.updated.compareTo(a.updated));

    final todos =
        PtwEngine.todosForRole(projectPermits, state.role, state.permits, now,
            userName: state.currentUserName);
    // The ENR Notice is part of its TAP: it is not listed on its own, and a
    // task on it shows on the TAP.
    for (final e in projectPermits) {
      final t = todos[e.id];
      if (e.type == PermitType.enr && t != null && e.tapId != null) {
        todos.putIfAbsent(e.tapId!, () => 'ENR: $t');
      }
    }
    final numberById = {for (final x in state.permits) x.id: x.number};

    List<Permit> filtered;
    if (widget.tasksOnly) {
      filtered = projectPermits
          .where((p) => p.type != PermitType.enr && todos.containsKey(p.id))
          .toList();
    } else {
      final q = state.searchQuery.trim().toLowerCase();
      filtered = projectPermits.where((p) {
        if (p.type == PermitType.enr) {
          return false;
        }
        if (state.typeFilter != null && p.type != state.typeFilter) return false;
        if (q.isEmpty) return true;
        final haystack = jsonEncode([p.number, p.ref, p.fields]).toLowerCase();
        return haystack.contains(q);
      }).toList();
    }

    final picked = state.selectedPermit;
    // Opening an ENR Notice opens the TAP it belongs to.
    final selected = picked != null &&
            picked.type == PermitType.enr &&
            picked.tapId != null
        ? state.permits.where((x) => x.id == picked.tapId).firstOrNull ??
            picked
        : picked;
    final openCount = projectPermits
        .where((p) =>
            p.type != PermitType.enr &&
            const {'open', 'overdue', 'suspended'}
                .contains(PtwEngine.effectiveStatus(p, now)))
        .length;
    final waitCount = projectPermits
        .where((p) => const {'pic', 'ehs', 'host', 'pm'}.contains(p.status))
        .length;
    final s8Count = PtwEngine.slackActive(
      'Slackness 8 km/h',
      state.project,
      state.permits,
      now,
    ).length;
    final s30Count = PtwEngine.slackActive(
      'Slackness 30 km/h',
      state.project,
      state.permits,
      now,
    ).length;

    final emptyMsg = widget.tasksOnly
        ? 'Nothing waits for ${state.role.label} in ${proj.prefix}. Switch “Acting as” to see another role\'s tasks.'
        : 'No permits match.';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;

        // Narrow screen: show detail full-screen when a permit is selected
        if (!isWide && selected != null) {
          return PermitDetailScreen(
            permit: selected,
            onBack: () => ctrl.selectPermit(null),
          );
        }

        final headerBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AlstomGradientBar(),
            const SizedBox(height: AlstomSpacing.sm),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  widget.tasksOnly
                      ? '${state.role.label} · tasks'
                      : 'All permits',
                  style: tt.displaySmall,
                ),
                Text(
                  proj.prefix,
                  style: tt.headlineMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
                if (widget.tasksOnly)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final brief = SiteBriefFormatter.buildDailyBrief(
                        project: state.project,
                        permits: state.permits,
                        now: now,
                      );
                      await Clipboard.setData(ClipboardData(text: brief));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Daily site brief copied for WhatsApp'),
                          action: SnackBarAction(
                            label: 'Share',
                            onPressed: () => Share.share(brief),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.summarize_outlined, size: 18),
                    label: const Text('Daily WhatsApp brief'),
                  ),
              ],
            ),
            const SizedBox(height: AlstomSpacing.md),
            if (widget.tasksOnly)
              _buildStatsGrid(openCount, waitCount, s8Count, s30Count)
            else
              _buildSearchFilters(state, ctrl),
          ],
        );

        Widget cardFor(Permit p) => AlstomPermitListCard(
              permit: p,
              todo: todos[p.id],
              linkedTapNumber: p.tapId == null ? null : numberById[p.tapId],
              selected: selected?.id == p.id,
              onTap: () => ctrl.selectPermit(p.id),
            );

        final Widget emptyCard = Card(
                child: Padding(
                  padding: const EdgeInsets.all(AlstomSpacing.xl),
                  child: Center(
                    child: Text(
                      emptyMsg,
                      textAlign: TextAlign.center,
                      style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ),
                ),
              );

        final listView = filtered.isEmpty
            ? emptyCard
            : ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AlstomSpacing.sm),
                itemBuilder: (ctx, i) => cardFor(filtered[i]),
              );

        if (!isWide) {
          // Lazy on phones too: only the visible cards are built.
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AlstomSpacing.lg,
                  AlstomSpacing.lg,
                  AlstomSpacing.lg,
                  AlstomSpacing.md,
                ),
                sliver: SliverToBoxAdapter(child: headerBlock),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AlstomSpacing.lg,
                  0,
                  AlstomSpacing.lg,
                  AlstomSpacing.lg,
                ),
                sliver: filtered.isEmpty
                    ? SliverToBoxAdapter(child: emptyCard)
                    : SliverList.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AlstomSpacing.sm),
                        itemBuilder: (ctx, i) => cardFor(filtered[i]),
                      ),
              ),
            ],
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AlstomSpacing.lg,
            AlstomSpacing.lg,
            AlstomSpacing.lg,
            0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1320),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  headerBlock,
                  const SizedBox(height: AlstomSpacing.md),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 390,
                          child: Padding(
                            padding: const EdgeInsets.only(
                              bottom: AlstomSpacing.lg,
                            ),
                            child: listView,
                          ),
                        ),
                        const SizedBox(width: AlstomSpacing.xl),
                        Expanded(
                          child: selected != null
                              ? Card(
                                  margin: const EdgeInsets.only(
                                    bottom: AlstomSpacing.lg,
                                  ),
                                  child: PermitDetailScreen(permit: selected),
                                )
                              : Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(
                                      AlstomSpacing.xxxl,
                                    ),
                                    child: Center(
                                      child: Text(
                                        'Choose a permit to see its route and actions.',
                                        style: tt.bodyLarge?.copyWith(
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatsGrid(int open, int wait, int s8, int s30) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 760 ? 4 : 2;
        const gap = AlstomSpacing.md;
        final w = (constraints.maxWidth - gap * (cols - 1)) / cols;
        final items = [
          AlstomStatTile(value: '$open', label: 'Permits open'),
          AlstomStatTile(value: '$wait', label: 'Requests in approval'),
          AlstomStatTile(
            value: '$s8/2',
            label: 'Slackness 8 km/h active',
            meterActive: s8,
            meterTotal: 2,
          ),
          AlstomStatTile(
            value: '$s30/2',
            label: 'Slackness 30 km/h active',
            meterActive: s30,
            meterTotal: 2,
          ),
        ];

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final tile in items) SizedBox(width: w, child: tile),
          ],
        );
      },
    );
  }

  Widget _buildSearchFilters(PtwState state, PtwController ctrl) {
    return Wrap(
      spacing: AlstomSpacing.md,
      runSpacing: AlstomSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 300,
          child: TextField(
            controller: _searchCtrl,
            onChanged: ctrl.setSearchQuery,
            decoration: const InputDecoration(
              hintText: 'Search No., KP, room, company',
              prefixIcon: Icon(Icons.search_rounded),
              isDense: true,
            ),
          ),
        ),
        SizedBox(
          width: 195,
          child: DropdownButtonFormField<PermitType?>(
            initialValue: state.typeFilter,
            isExpanded: true,
            decoration: trDecoration(const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            )),
            items: [
              const DropdownMenuItem<PermitType?>(
                value: null,
                child: Text('All types', overflow: TextOverflow.ellipsis),
              ),
              for (final t in PermitType.values)
                if (t != PermitType.enr)
                  DropdownMenuItem<PermitType?>(
                    value: t,
                    child: Text(t.code, overflow: TextOverflow.ellipsis),
                  ),
            ],
            onChanged: ctrl.setTypeFilter,
          ),
        ),
      ],
    );
  }
}
