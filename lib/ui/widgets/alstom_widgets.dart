import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/tr_widgets.dart';
import '../../core/config/ptw_config.dart';
import '../../core/utils/kp_parser.dart';
import '../../data/models/permit_models.dart';
import '../../domain/ptw_engine.dart';
import '../../theme/alstom_brand_theme.dart';
import '../../state/ptw_controller.dart';

/// Signature blurred-edge red horizontal motion pill bar from alstom.com.
class AlstomGradientBar extends StatelessWidget {
  const AlstomGradientBar({
    super.key,
    this.width = 96,
    this.height = 12,
  });

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(height),
          bottomLeft: Radius.circular(height),
        ),
        gradient: const LinearGradient(
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
          colors: [
            Color.fromRGBO(220, 50, 35, 0.0),
            Color.fromRGBO(220, 50, 35, 0.28),
            AlstomColors.signalRed,
          ],
          stops: [0.0, 0.35, 1.0],
        ),
      ),
    );
  }
}

class AlstomPermitChip extends StatelessWidget {
  const AlstomPermitChip({super.key, required this.type});

  final PermitType type;

  @override
  Widget build(BuildContext context) {
    final sem = context.alstomColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: type.badgeColor(sem),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        type.code,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AlstomColors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
      ),
    );
  }
}

class AlstomStatusPill extends StatelessWidget {
  const AlstomStatusPill({
    super.key,
    required this.label,
    required this.kind,
  });

  final String label;
  final StatusKind kind;

  @override
  Widget build(BuildContext context) {
    final sem = context.alstomColors;
    final (Color bg, Color border, Color fg) = switch (kind) {
      StatusKind.open => (sem.successLight, sem.success, sem.successDark),
      StatusKind.wait => (sem.alertLight, sem.alert, sem.alertDark),
      StatusKind.bad => (sem.errorLight, sem.error, sem.errorDark),
      StatusKind.neutral => (
          Theme.of(context).colorScheme.surfaceContainerLow,
          Theme.of(context).colorScheme.outlineVariant,
          Theme.of(context).colorScheme.onSurfaceVariant,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AlstomRadii.pill),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (kind != StatusKind.neutral) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: border, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

class AlstomSampleTag extends StatelessWidget {
  const AlstomSampleTag({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AlstomRadii.pill),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Text(
        'Sample',
        style: Theme.of(context).textTheme.labelSmall,
      ),
    );
  }
}

class AlstomStatTile extends StatelessWidget {
  const AlstomStatTile({
    super.key,
    required this.value,
    required this.label,
    this.meterActive,
    this.meterTotal,
  });

  final String value;
  final String label;
  final int? meterActive;
  final int? meterTotal;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sem = context.alstomColors;
    final tt = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AlstomSpacing.mdPlus),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(AlstomRadii.card),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: tt.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: tt.bodySmall),
          if (meterActive != null && meterTotal != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < meterTotal!; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: i < meterActive!
                            ? sem.enrBadge
                            : cs.outlineVariant,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

enum AlstomBannerTone { info, warning, error, success }

class AlstomBanner extends StatelessWidget {
  const AlstomBanner({
    super.key,
    required this.tone,
    required this.child,
  });

  final AlstomBannerTone tone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sem = context.alstomColors;
    final (Color bg, Color accent, Color fg, IconData icon) = switch (tone) {
      AlstomBannerTone.info => (
          sem.infoLight,
          sem.info,
          sem.infoDark,
          Icons.info_outline_rounded,
        ),
      AlstomBannerTone.warning => (
          sem.alertLight,
          sem.alert,
          sem.alertDark,
          Icons.warning_amber_rounded,
        ),
      AlstomBannerTone.error => (
          sem.errorLight,
          sem.error,
          sem.errorDark,
          Icons.error_outline_rounded,
        ),
      AlstomBannerTone.success => (
          sem.successLight,
          sem.success,
          sem.successDark,
          Icons.check_circle_outline_rounded,
        ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AlstomSpacing.mdPlus,
        vertical: AlstomSpacing.md,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AlstomRadii.card),
        border: BorderDirectional(start: BorderSide(color: accent, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 20),
          const SizedBox(width: AlstomSpacing.md),
          Expanded(
            child: DefaultTextStyle.merge(
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: fg),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class AlstomPermitListCard extends StatelessWidget {
  const AlstomPermitListCard({
    super.key,
    required this.permit,
    required this.todo,
    required this.linkedTapNumber,
    required this.selected,
    required this.onTap,
  });

  final Permit permit;

  /// Precomputed by the list (`PtwEngine.todosForRole`) so the card does not
  /// scan every permit on each build.
  final String? todo;

  /// For an ENR card: the number of its TAP, if known.
  final String? linkedTapNumber;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final eff = PtwEngine.effectiveStatus(permit, now);
    final st = statusMeta(eff);
    final todo = this.todo;

    final loc = switch (permit.type) {
      PermitType.tap =>
        'KP ${permit.strField('kpFrom')} – ${permit.strField('kpTo')} · ${permit.strField('track')}',
      PermitType.enr =>
        'Linked ${linkedTapNumber ?? 'TAP'}',
      _ => '${permit.strField('building')} · ${permit.strField('room')}',
    };

    final subtitle = permit.strField('desc').isNotEmpty
        ? permit.strField('desc')
        : permit.type.title;

    final company = PtwEngine.companyName(permit.fields);
    final dFrom = PtwFormatters.fmtDateDmy(permit.strField('dateFrom'));
    final dTo = PtwFormatters.fmtDateDmy(permit.strField('dateTo'));

    return Material(
      color: selected ? cs.surfaceContainerLow : cs.surface,
      borderRadius: BorderRadius.circular(AlstomRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AlstomRadii.card),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AlstomTouchTargets.minTarget,
          ),
          padding: const EdgeInsets.all(AlstomSpacing.mdPlus),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AlstomRadii.card),
            border: Border.all(
              color: selected ? cs.primary : cs.outlineVariant,
              width: selected ? 2.0 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AlstomPermitChip(type: permit.type),
                  Text(
                    permit.displayLabel,
                    style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  AlstomStatusPill(label: st.label, kind: st.kind),
                  if (permit.sample) const AlstomSampleTag(),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                typed: permit.strField('desc').isNotEmpty,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.bodyMedium,
              ),
              const SizedBox(height: 2),
              Text(
                '$company · $loc · $dFrom → $dTo',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.bodySmall,
              ),
              if (todo != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AlstomColors.signalRed,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        todo,
                        style: tt.labelLarge?.copyWith(
                          color: AlstomColors.accessibleRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Switches the screens between Arabic and English.
class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final arabic = ref.watch(ptwControllerProvider.select((s) => s.isArabic));
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(44, 48),
      ),
      onPressed: () =>
          ref.read(ptwControllerProvider.notifier).setArabic(!arabic),
      child: Text(arabic ? 'English' : 'عربي'),
    );
  }
}
