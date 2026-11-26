import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/domain/csv.dart';
import 'package:biletflow/features/admin/presentation/admin_widgets.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

const _previewRows = 20;

/// Downloads a CSV report from the API, previews the first rows and lets the
/// admin copy the whole file to the clipboard.
class AdminReportsScreen extends ConsumerStatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  ConsumerState<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends ConsumerState<AdminReportsScreen> {
  String _report = adminReportNames.first;
  AdminPeriod? _period;
  String? _csv;
  Object? _error;
  bool _loading = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
      _csv = null;
    });
    try {
      final csv = await ref
          .read(adminRepositoryProvider)
          .reportCsv(_report, period: _period);
      if (!mounted || generation != _generation) return;
      setState(() {
        _csv = csv;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _csv ?? ''));
    if (mounted) showMessage(context, 'CSV copied to the clipboard.');
  }

  @override
  Widget build(BuildContext context) {
    final rows = _csv == null ? const <List<String>>[] : parseCsv(_csv!);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Reports'))),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            AdminFilterChips<String>(
              options: [for (final r in adminReportNames) (humanize(r), r)],
              selected: _report,
              onChanged: (v) {
                if (v == null || v == _report) return;
                setState(() => _report = v);
                _load();
              },
            ),
            const SizedBox(height: 8),
            AdminDateFilter(
              period: _period,
              onChanged: (v) {
                setState(() => _period = v);
                _load();
              },
            ),
            Text(
              context.tr(
                _report == 'events'
                    ? 'Dates filter when the event starts.'
                    : 'Dates filter when the record was created.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 48),
                child: LoadingView(),
              )
            else if (_error != null)
              SizedBox(
                height: 320,
                child: ErrorView(error: _error!, onRetry: _load),
              )
            else if (rows.length <= 1)
              EmptyView(title: context.tr('This report has no rows.'))
            else ...[
              Text(
                '${rows.length - 1} ${context.tr('records')} · '
                '${context.tr('showing the first')} '
                '${rows.length - 1 < _previewRows ? rows.length - 1 : _previewRows}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              _PreviewTable(rows: rows.take(_previewRows + 1).toList()),
              const SizedBox(height: 16),
              GradientButton(
                label: context.tr('Copy CSV'),
                icon: Icons.copy,
                onPressed: _copy,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PreviewTable extends StatelessWidget {
  const _PreviewTable({required this.rows});

  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final header = rows.first;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Brand.border),
        borderRadius: BorderRadius.circular(Brand.radiusSm),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 40,
          dataRowMinHeight: 36,
          dataRowMaxHeight: 44,
          columns: [
            for (final h in header)
              DataColumn(
                label: Text(
                  h,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
          ],
          rows: [
            for (final row in rows.skip(1))
              DataRow(
                cells: [
                  for (var i = 0; i < header.length; i++)
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Text(
                          i < row.length ? row[i] : '',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
