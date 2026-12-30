import 'package:material_ui/material_ui.dart';

import '../../../core/logging/app_log.dart';
import '../../../shared/formatting/display_format.dart';
import '../../../shared/l10n/app_strings.dart';
import '../../../shared/widgets/app_date_picker.dart';
import '../domain/payroll_period.dart';
import '../domain/payroll_totals.dart';

class PayrollScreen extends StatefulWidget {
  const PayrollScreen({
    super.key,
    required this.startDay,
    required this.onStartDayChanged,
    required this.loadTotals,
    this.backupNotice,
  });

  final int startDay;
  final Future<void> Function(int) onStartDayChanged;
  final Future<PayrollTotals> Function(PayrollPeriod) loadTotals;
  final Widget? backupNotice;

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  late int _startDay;
  late PayrollPeriod _period;
  late Future<PayrollTotals> _totals;
  bool _savingStartDay = false;

  @override
  void initState() {
    super.initState();
    _startDay = widget.startDay;
    _period = PayrollPeriod.containing(DateTime.now(), _startDay);
    _totals = _loadTotals();
  }

  @override
  void didUpdateWidget(covariant PayrollScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.startDay != _startDay && !_savingStartDay) {
      _startDay = widget.startDay;
      _period = PayrollPeriod.containing(DateTime.now(), _startDay);
      _totals = _loadTotals();
    }
  }

  void _load() {
    setState(() => _totals = _loadTotals());
  }

  Future<PayrollTotals> _loadTotals() async {
    try {
      return await widget.loadTotals(_period);
    } catch (error, stackTrace) {
      logError('payroll.loadTotals', error: error, stackTrace: stackTrace);
      rethrow;
    }
  }

  Future<void> _pickPayrollDate() async {
    final rangeStart = DateTime(2000);
    final rangeEnd = DateTime(2100, 12, 31);
    final selected = await showAppDatePicker(
      context: context,
      initialDate: _period.start.isBefore(rangeStart)
          ? rangeStart
          : (_period.start.isAfter(rangeEnd) ? rangeEnd : _period.start),
      firstDate: rangeStart,
      lastDate: rangeEnd,
      helpText: AppStrings.selectPayrollDate,
    );
    if (selected == null || !mounted) return;
    setState(() {
      _period = PayrollPeriod.containing(selected, _startDay);
      _totals = _loadTotals();
    });
  }

  void _move(bool forward) {
    setState(() {
      _period = forward ? _period.next(_startDay) : _period.previous(_startDay);
    });
    _load();
  }

  Future<void> _changeStartDay(int? value) async {
    if (value == null || value == _startDay || _savingStartDay) return;
    setState(() => _savingStartDay = true);
    try {
      await widget.onStartDayChanged(value);
      if (!mounted) return;
      setState(() {
        _startDay = value;
        _period = PayrollPeriod.containing(DateTime.now(), _startDay);
        _totals = _loadTotals();
      });
    } catch (error, stackTrace) {
      logError('payroll.saveStartDay', error: error, stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.cannotSavePayrollStart)),
        );
      }
    } finally {
      if (mounted) setState(() => _savingStartDay = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatter = MaterialLocalizations.of(context).formatCompactDate;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.payrollSummary)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.payrollPeriod,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      IconButton(
                        tooltip: AppStrings.previousPayrollPeriod,
                        onPressed: () => _move(false),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: _pickPayrollDate,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              AppStrings.payrollDateRange(
                                formatter(_period.start),
                                formatter(_period.endInclusive),
                              ),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: AppStrings.nextPayrollPeriod,
                        onPressed: () => _move(true),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(child: Text(AppStrings.payrollStartDay)),
                      DropdownButton<int>(
                        value: _startDay,
                        onChanged: _savingStartDay ? null : _changeStartDay,
                        items: List.generate(
                          31,
                          (index) => DropdownMenuItem(
                            value: index + 1,
                            child: Text('${index + 1}'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<PayrollTotals>(
            future: _totals,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: CircularProgressIndicator(),
                  ),
                );
              }
              if (snapshot.hasError) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Text(AppStrings.cannotLoadPayrollSummary),
                        TextButton(
                          onPressed: _load,
                          child: const Text(AppStrings.retry),
                        ),
                      ],
                    ),
                  ),
                );
              }
              final totals = snapshot.data;
              if (totals == null) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.totalIncome,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            formatVnd(totals.total),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppStrings.incomeByTask,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (totals.groups.isEmpty)
                    const Text(AppStrings.noWorkInPayrollPeriod),
                  for (
                    var index = 0;
                    index < totals.groups.length;
                    index++
                  ) ...[
                    if (index > 0) const Divider(height: 1, thickness: 0.5),
                    _PayrollGroupRow(group: totals.groups[index]),
                  ],
                ],
              );
            },
          ),
          if (widget.backupNotice case final notice?) ...[
            const SizedBox(height: 20),
            notice,
          ],
        ],
      ),
    );
  }
}

class _PayrollGroupRow extends StatelessWidget {
  const _PayrollGroupRow({required this.group});

  final PayrollGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(group.name, style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(
                  formatQuantity(group.quantity, group.unit),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              formatVnd(group.amount),
              textAlign: TextAlign.end,
              style: theme.textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}
