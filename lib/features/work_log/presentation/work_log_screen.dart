import 'package:material_ui/material_ui.dart';

import '../../payroll/domain/payroll_period.dart';
import '../../../shared/formatting/display_format.dart';
import '../data/work_log_repository.dart';
import '../domain/work_day.dart';
import 'work_day_screen.dart';
import 'work_log_load_error.dart';

class WorkLogScreen extends StatefulWidget {
  const WorkLogScreen({
    super.key,
    required this.repository,
    required this.payrollStartDay,
  });

  final WorkLogRepository repository;
  final int payrollStartDay;

  @override
  State<WorkLogScreen> createState() => _WorkLogScreenState();
}

class _WorkLogScreenState extends State<WorkLogScreen> {
  DateTime _anchor = DateUtils.dateOnly(DateTime.now());
  bool _monthView = true;
  bool _loading = true;
  Object? _error;
  List<WorkDay> _days = const [];
  int _loadRequest = 0;

  DateTime get _rangeStart {
    if (_monthView) return DateTime(_anchor.year, _anchor.month);
    return DateUtils.addDaysToDate(_anchor, 1 - _anchor.weekday);
  }

  DateTime get _rangeEnd => _monthView
      ? DateTime(_rangeStart.year, _rangeStart.month + 1)
      : DateUtils.addDaysToDate(_rangeStart, 7);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_loadRequest;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final days = await widget.repository.loadDays(_rangeStart, _rangeEnd);
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _days = days;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _move(int amount) {
    setState(() {
      _anchor = _monthView
          ? DateTime(_anchor.year, _anchor.month + amount, 1)
          : DateUtils.addDaysToDate(_anchor, amount * 7);
    });
    _load();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _anchor,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Chọn ngày',
    );
    if (picked == null || !mounted) return;
    setState(() => _anchor = picked);
    _load();
  }

  Future<void> _openDay(DateTime date) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            WorkDayScreen(repository: widget.repository, date: date),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final daysByDate = {for (final day in _days) day.date: day};
    final dates = List.generate(
      _monthView ? DateUtils.getDaysInMonth(_anchor.year, _anchor.month) : 7,
      (index) => DateUtils.addDaysToDate(_rangeStart, index),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sổ công'),
        actions: [
          IconButton(
            tooltip: 'Chọn ngày',
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month_outlined),
          ),
          IconButton(
            tooltip: 'Hôm nay',
            onPressed: () {
              setState(() => _anchor = DateUtils.dateOnly(DateTime.now()));
              _load();
            },
            icon: const Icon(Icons.today_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openDay(DateUtils.dateOnly(DateTime.now())),
        icon: const Icon(Icons.add),
        label: const Text('Ghi công hôm nay'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => _move(-1),
                  tooltip: _monthView ? 'Tháng trước' : 'Tuần trước',
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        _monthView
                            ? _monthTitle(_anchor)
                            : '${_shortDate(_rangeStart)} – ${_shortDate(DateUtils.addDaysToDate(_rangeEnd, -1))}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _move(1),
                  tooltip: _monthView ? 'Tháng sau' : 'Tuần sau',
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Tuần')),
              ButtonSegment(value: true, label: Text('Tháng')),
            ],
            selected: {_monthView},
            onSelectionChanged: (values) {
              setState(() => _monthView = values.first);
              _load();
            },
          ),
          const _Legend(),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? WorkLogLoadError(onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _WorkLogTable(
                      dates: dates,
                      daysByDate: daysByDate,
                      payrollStartDay: widget.payrollStartDay,
                      onOpenDay: _openDay,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    child: const Row(
      children: [
        Icon(Icons.circle, size: 12, color: Colors.teal),
        SizedBox(width: 6),
        Text('Hôm nay'),
        SizedBox(width: 18),
        Icon(Icons.payments_outlined, size: 16, color: Colors.deepOrange),
        SizedBox(width: 6),
        Text('Ngày chốt lương'),
      ],
    ),
  );
}

class _WorkLogTable extends StatelessWidget {
  const _WorkLogTable({
    required this.dates,
    required this.daysByDate,
    required this.payrollStartDay,
    required this.onOpenDay,
  });

  final List<DateTime> dates;
  final Map<DateTime, WorkDay> daysByDate;
  final int payrollStartDay;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const dateWidth = 116.0;
        final detailWidth = (constraints.maxWidth - dateWidth - 130)
            .clamp(204.0, 560.0)
            .toDouble();
        final totalWidth = 130.0;
        final width = dateWidth + detailWidth + totalWidth;
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: const Row(
                    children: [
                      SizedBox(
                        width: 92,
                        child: Text('NGÀY', style: _headStyle),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text('CÔNG VIỆC · SỐ LƯỢNG', style: _headStyle),
                      ),
                      SizedBox(width: 12),
                      SizedBox(
                        width: 118,
                        child: Text(
                          'TỔNG NGÀY',
                          textAlign: TextAlign.right,
                          style: _headStyle,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: dates.length,
                    itemBuilder: (context, index) {
                      final date = dates[index];
                      final day = daysByDate[date];
                      final today = DateUtils.isSameDay(date, DateTime.now());
                      final payday = PayrollPeriod.containing(
                        date,
                        payrollStartDay,
                      ).endInclusive;
                      final paydayHit = DateUtils.isSameDay(date, payday);
                      return InkWell(
                        onTap: () => onOpenDay(date),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 62),
                          decoration: BoxDecoration(
                            color: today
                                ? Theme.of(context).colorScheme.primaryContainer
                                      .withValues(alpha: .32)
                                : null,
                            border: const Border(
                              bottom: BorderSide(color: Color(0xFFE5E7EB)),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 92,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _shortDate(date),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            _weekday(date),
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (paydayHit)
                                      const Icon(
                                        Icons.payments_outlined,
                                        size: 18,
                                        color: Colors.deepOrange,
                                      )
                                    else if (today)
                                      const Icon(
                                        Icons.circle,
                                        size: 10,
                                        color: Colors.teal,
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: day == null || day.entries.isEmpty
                                    ? Text(
                                        '—',
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .outline,
                                        ),
                                      )
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          for (final entry in day.entries)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 3,
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      '• ${entry.taskName}  ·  ${entry.quantity}',
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Flexible(
                                                    child: Text(
                                                      formatVnd(entry.amount),
                                                      textAlign: TextAlign.end,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 118,
                                child: Text(
                                  day == null ? '—' : formatVnd(day.total),
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: day == null
                                        ? Theme.of(context).colorScheme.outline
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

const _headStyle = TextStyle(
  fontSize: 11,
  letterSpacing: .6,
  fontWeight: FontWeight.w700,
);

String _shortDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String _weekday(DateTime date) => const [
  '',
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ Nhật',
][date.weekday];

String _monthTitle(DateTime date) => 'Tháng ${date.month} năm ${date.year}';
