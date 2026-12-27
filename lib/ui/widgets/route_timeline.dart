import 'package:flutter/material.dart' hide Text, TextField;

import '../../core/i18n/tr_widgets.dart';
import '../../core/utils/kp_parser.dart';
import '../../domain/ptw_engine.dart';
import '../../theme/alstom_brand_theme.dart';

/// Railway line route diagram showing each approval station from Request to Closure.
/// Renders horizontally on wide screens (`>= 600px`) and vertically on phones.
class AlstomRouteTimeline extends StatelessWidget {
  const AlstomRouteTimeline({super.key, required this.steps});

  final List<RouteStep> steps;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return _VerticalRoute(steps: steps);
        }
        return _HorizontalRoute(steps: steps);
      },
    );
  }
}

class _HorizontalRoute extends StatelessWidget {
  const _HorizontalRoute({required this.steps});

  final List<RouteStep> steps;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AlstomSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < steps.length; i++)
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: 28,
                    child: Row(
                      children: [
                        Expanded(
                          child: i == 0
                              ? const SizedBox.shrink()
                              : Container(
                                  height: 5,
                                  color: steps[i].isDone
                                      ? cs.primary
                                      : cs.outlineVariant,
                                ),
                        ),
                        _StationDot(step: steps[i]),
                        Expanded(
                          child: i == steps.length - 1
                              ? const SizedBox.shrink()
                              : Container(
                                  height: 5,
                                  color: (i + 1 < steps.length &&
                                          steps[i + 1].isDone)
                                      ? cs.primary
                                      : cs.outlineVariant,
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      steps[i].title,
                      textAlign: TextAlign.center,
                      style: tt.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      _subLabel(steps[i]),
                      textAlign: TextAlign.center,
                      style: tt.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _VerticalRoute extends StatelessWidget {
  const _VerticalRoute({required this.steps});

  final List<RouteStep> steps;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AlstomSpacing.sm),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 32,
                    child: Column(
                      children: [
                        _StationDot(step: steps[i]),
                        if (i < steps.length - 1)
                          Expanded(
                            child: Container(
                              width: 5,
                              margin: const EdgeInsets.symmetric(vertical: 2),
                              color: (steps[i + 1].isDone)
                                  ? cs.primary
                                  : cs.outlineVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AlstomSpacing.sm),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            steps[i].title,
                            style: tt.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_subLabel(steps[i]).isNotEmpty)
                            Text(_subLabel(steps[i]), style: tt.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StationDot extends StatelessWidget {
  const _StationDot({required this.step});

  final RouteStep step;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (step.isDone) {
      return Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: cs.primary,
          border: Border.all(color: cs.primary, width: 3),
        ),
        child: const Icon(Icons.check, size: 14, color: AlstomColors.white),
      );
    }
    if (step.isCurrent) {
      return Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: cs.surface,
          border: Border.all(color: AlstomColors.signalRed, width: 4),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(220, 50, 35, 0.25),
              spreadRadius: 4,
            ),
          ],
        ),
      );
    }
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: cs.surface,
        border: Border.all(color: cs.outlineVariant, width: 4),
      ),
    );
  }
}

String _subLabel(RouteStep step) {
  final sig = step.signature;
  if (sig != null) {
    final hand = sig.imageBase64 != null ? ' ✍' : '';
    return '${sig.name}$hand · ${PtwFormatters.fmtDateTimeShort(sig.timestamp)}';
  }
  return step.isCurrent ? 'Next' : '';
}
