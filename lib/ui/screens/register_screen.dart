import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/i18n/tr_widgets.dart';
import '../../core/config/ptw_config.dart';
import '../../core/utils/csv_exporter.dart';
import '../../core/utils/excel_register.dart';
import '../../core/utils/kp_parser.dart';
import '../../domain/signature_registry.dart';
import '../../state/ptw_controller.dart';
import '../../theme/alstom_brand_theme.dart';
import '../widgets/alstom_widgets.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  /// Rows drawn on screen; the CSV export always has every row.
  static const _pageSize = 50;
  int _shown = _pageSize;

  static final _eventPattern = RegExp(
    r'Opened|Closed|Suspended|Cancelled|Restarted|ENR Notice',
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ptwControllerProvider);
    final ctrl = ref.read(ptwControllerProvider.notifier);
    final proj = kProjects[state.project]!;
    final rows = CsvRegisterExporter.buildRows(
      project: state.project,
      allPermits: state.permits,
    );

    final visibleRows = rows.take(_shown).toList();
    final events = state.projectPermits
        .expand((p) => p.log
            .where((l) => _eventPattern.hasMatch(l.what))
            .map((l) => (l, p.displayLabel)))
        .toList()
      ..sort((a, b) => b.$1.timestamp.compareTo(a.$1.timestamp));
    final recentEvents = events.take(40).toList();

    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AlstomSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1288),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AlstomGradientBar(),
              const SizedBox(height: AlstomSpacing.sm),
              Text(
                'Permit register · ${proj.name}',
                style: tt.displaySmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Every permit is entered here automatically with its number when it is issued, and updated when it is suspended, cancelled or closed (Annex D).',
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: AlstomSpacing.md),
              Wrap(
                spacing: AlstomSpacing.md,
                runSpacing: AlstomSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    onPressed: () =>
                        _showVerifyCodeDialog(context, ctrl.verifyCode),
                    icon: const Icon(Icons.verified_user_outlined, size: 18),
                    label: const Text('Verify #CODE'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final csv = CsvRegisterExporter.toCsv(rows);
                      await Clipboard.setData(ClipboardData(text: csv));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('Register copied – paste it into Excel'),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy_all_outlined, size: 18),
                    label: const Text('Copy register as CSV'),
                  ),
                  ElevatedButton.icon(
                    onPressed: () async {
                      final template = await rootBundle
                          .load(ExcelRegister.assetOf(state.project));
                      final bytes = ExcelRegister.fill(
                        Uint8List.sublistView(template),
                        ExcelRegister.rows(
                          project: state.project,
                          allPermits: state.permits,
                        ),
                      );
                      final name = ExcelRegister.fileNameOf(state.project);
                      await Share.shareXFiles(
                        [
                          XFile.fromData(
                            bytes,
                            mimeType:
                                'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                            name: name,
                          ),
                        ],
                        fileNameOverrides: [name],
                        subject: '${proj.prefix} Permit Register',
                      );
                    },
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Export Excel register'),
                  ),
                ],
              ),
              const SizedBox(height: AlstomSpacing.lg),
              if (rows.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(AlstomSpacing.xl),
                    child: Center(child: Text('No permit issued yet.')),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 700) {
                      return _MobileRegisterCards(
                        rows: visibleRows,
                        onOpenPermit: (id) => ctrl.selectPermit(
                          id,
                          switchToPermitsIfNeeded: true,
                        ),
                      );
                    }
                    return Card(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columns: [
                            for (final h in CsvRegisterExporter.headers)
                              DataColumn(
                                label: Text(
                                  h,
                                  style: tt.labelLarge?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                          rows: [
                            for (final r in visibleRows)
                              DataRow(
                                cells: [
                                  DataCell(
                                    TextButton(
                                      onPressed: () => ctrl.selectPermit(
                                        r.permitId,
                                        switchToPermitsIfNeeded: true,
                                      ),
                                      child: Text(
                                        r.permitNo,
                                        style: tt.labelLarge?.copyWith(
                                          color: AlstomColors.electricBlue,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(Text(r.type)),
                                  DataCell(Text(r.companyPic)),
                                  DataCell(Text(r.location)),
                                  DataCell(Text(r.dates)),
                                  DataCell(Text(r.enrNoticeNo)),
                                  DataCell(Text(r.enrRequirement)),
                                  DataCell(Text(r.swapNo)),
                                  DataCell(Text(r.status)),
                                  DataCell(Text(r.opened)),
                                  DataCell(Text(r.closed)),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              if (rows.length > visibleRows.length) ...[
                const SizedBox(height: AlstomSpacing.md),
                Wrap(
                  spacing: AlstomSpacing.md,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Showing ${visibleRows.length} of ${rows.length} · the Excel register has all of them',
                      style:
                          tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() => _shown += _pageSize),
                      child: const Text('Show 50 more'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AlstomSpacing.xxxl),
              Text('Register events', style: tt.headlineSmall),
              const SizedBox(height: AlstomSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AlstomSpacing.lg),
                  child: recentEvents.isEmpty
                      ? const Text('No events yet.')
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final ev in recentEvents)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Text.rich(
                                  TextSpan(
                                    style: tt.bodyMedium,
                                    children: [
                                      TextSpan(
                                        text:
                                            '${PtwFormatters.fmtDateTimeShort(ev.$1.timestamp)}  ',
                                        style: tt.bodySmall,
                                      ),
                                      TextSpan(
                                        text: '${ev.$2} · ',
                                        style: tt.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      TextSpan(
                                        text: '${ev.$1.what} · ${ev.$1.name}',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileRegisterCards extends StatelessWidget {
  const _MobileRegisterCards({
    required this.rows,
    required this.onOpenPermit,
  });

  final List<RegisterRowData> rows;
  final ValueChanged<String> onOpenPermit;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      children: [
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: AlstomSpacing.md),
            child: Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(AlstomRadii.card),
                onTap: () => onOpenPermit(r.permitId),
                child: Padding(
                  padding: const EdgeInsets.all(AlstomSpacing.mdPlus),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.permitNo,
                              style: tt.titleMedium?.copyWith(
                                color: AlstomColors.electricBlue,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AlstomPermitChip(type: PermitType.fromCode(r.type)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _kv('Company / PIC', r.companyPic, tt),
                      _kv('Location', r.location, tt, typed: true),
                      _kv('Dates', r.dates, tt),
                      if (r.enrNoticeNo.isNotEmpty)
                        _kv('ENR Notice No.', r.enrNoticeNo, tt),
                      if (r.enrRequirement.isNotEmpty)
                        _kv('ENR requirement', r.enrRequirement, tt),
                      if (r.swapNo.isNotEmpty) _kv('SWAP No.', r.swapNo, tt),
                      _kv('Status', r.status, tt),
                      _kv('Opened', r.opened, tt),
                      if (r.closed != '–') _kv('Closed', r.closed, tt),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _kv(String label, String val, TextTheme tt, {bool typed = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(label, style: tt.bodySmall),
          ),
          Expanded(
            child: Text(val, style: tt.bodyMedium, typed: typed),
          ),
        ],
      ),
    );
  }
}

/// Checks a `#CODE` printed on a PDF against the signatures in the register.
Future<void> _showVerifyCodeDialog(
  BuildContext context,
  Future<List<SignatureMatch>> Function(String code) lookup,
) {
  final codeCtrl = TextEditingController();
  List<SignatureMatch>? result;
  String? error;
  var busy = false;
  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        Future<void> verify() async {
          setState(() {
            busy = true;
            error = null;
            result = null;
          });
          try {
            final r = await lookup(codeCtrl.text);
            setState(() => result = r);
          } catch (e) {
            // Could not check (offline / too many attempts): never "verified".
            setState(() => error = 'Could not check the code now ($e). '
                'Treat the document as NOT verified until it can be checked.');
          } finally {
            setState(() => busy = false);
          }
        }

        return AlertDialog(
          title: const Text('Verify signature #CODE'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: codeCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Code printed on the form (e.g. #A1B2C3)',
                  ),
                  onSubmitted: (_) => verify(),
                ),
                const SizedBox(height: AlstomSpacing.md),
                if (busy) const LinearProgressIndicator(),
                if (error != null)
                  AlstomBanner(
                      tone: AlstomBannerTone.warning, child: Text(error!)),
                if (result != null)
                  if (result!.isEmpty)
                    const AlstomBanner(
                      tone: AlstomBannerTone.error,
                      child: Text(
                        'Not found in this register. Treat the document as NOT verified.',
                      ),
                    )
                  else
                    for (final m in result!)
                      AlstomBanner(
                        tone: AlstomBannerTone.success,
                        child: Text(
                          '${m.permitLabel} · ${m.act}\n${m.name} (${m.role}) · '
                          '${PtwFormatters.fmtDateTimeShort(m.timestamp)}',
                        ),
                      ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
            ElevatedButton(
              onPressed: busy ? null : verify,
              child: const Text('Verify'),
            ),
          ],
        );
      },
    ),
  ).whenComplete(codeCtrl.dispose);
}
