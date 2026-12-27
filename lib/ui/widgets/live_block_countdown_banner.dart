import 'dart:async';

import 'package:flutter/material.dart' hide Text, TextField;

import '../../core/i18n/tr_widgets.dart';
import '../../core/utils/kp_parser.dart';
import '../../data/models/permit_models.dart';
import '../../domain/ptw_engine.dart';
import '../../theme/alstom_brand_theme.dart';
import 'alstom_widgets.dart';

/// Displays a live remaining-time / overdue countdown while a TAP crew is active on track.
class LiveBlockCountdownBanner extends StatefulWidget {
  const LiveBlockCountdownBanner({
    super.key,
    required this.permit,
  });

  final Permit permit;

  @override
  State<LiveBlockCountdownBanner> createState() =>
      _LiveBlockCountdownBannerState();
}

class _LiveBlockCountdownBannerState extends State<LiveBlockCountdownBanner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bi = PtwEngine.activeBookIn(widget.permit);
    final activeBi = (bi != null && bi.state == 'in') ? bi : null;
    final activeDw = widget.permit.dailyWindows
        // Booked out (handback time set): the PM only has to record it.
        .where((w) => w.status == 'active' && w.handbackTime.isEmpty)
        .firstOrNull;

    if (activeBi == null && activeDw == null) {
      return const SizedBox.shrink();
    }

    final dateIso = activeBi?.date ?? activeDw!.date;
    final startHm = (activeBi?.blockStart.isNotEmpty ?? false)
        ? activeBi!.blockStart
        : (activeDw?.effectiveStart ?? '00:00');
    final endHm = (activeBi?.blockEnd.isNotEmpty ?? false)
        ? activeBi!.blockEnd
        : (activeDw?.effectiveEnd ?? '');

    if (endHm.isEmpty) return const SizedBox.shrink();

    final endDt = PtwEngine.windowEndDateTime(dateIso, startHm, endHm);
    if (endDt == null) return const SizedBox.shrink();

    final now = DateTime.now();
    final diff = endDt.difference(now);
    final isOverdue = diff.isNegative;
    final absMin = diff.abs().inMinutes;
    final hours = absMin ~/ 60;
    final mins = absMin % 60;
    final spanText = hours > 0 ? '${hours}h ${mins}m' : '${mins}m';

    final AlstomBannerTone tone;
    final String message;
    if (isOverdue) {
      tone = AlstomBannerTone.error;
      message =
          'OVERDUE ON TRACK · Handback deadline ($endHm on ${PtwFormatters.fmtDateDmy(dateIso)}) passed $spanText ago! Clear track & book out immediately.';
    } else if (diff.inMinutes <= 30) {
      tone = AlstomBannerTone.warning;
      message =
          'Active on track · $spanText left until handback deadline ($endHm). Prepare crew to clear the track.';
    } else {
      tone = AlstomBannerTone.info;
      message =
          'Active on track · $spanText remaining before handback deadline ($endHm).';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AlstomSpacing.md),
      child: AlstomBanner(
        tone: tone,
        child: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
