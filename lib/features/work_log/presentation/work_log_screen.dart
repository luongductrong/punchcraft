import 'package:material_ui/material_ui.dart';

import '../../../shared/formatting/display_format.dart';
import '../../payroll/domain/payroll_period.dart';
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
  final _verticalScroll = ScrollController();
  final _horizontalScroll = ScrollController();
  final _dayKeys = List.generate(31, (_) => GlobalKey());

  DateTime _anchor = DateUtils.dateOnly(DateTime.now());
  DateTime? _scrollTarget;
  bool _loading = true;
  Object? _error;
  List<WorkDay> _days = const [];
  int _loadRequest = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _verticalScroll.dispose();
    _horizontalScroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_loadRequest;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final days = await widget.repository.loadDays(
        DateTime(_anchor.year, _anchor.month),
        DateTime(_anchor.year, _anchor.month + 1),
      );
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _days = days;
        _loading = false;
      });
      _scrollAfterLayout();
    } catch (error) {
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _showDate(DateTime date) {
    final sameMonth = DateUtils.isSameMonth(date, _anchor);
    setState(() {
      _anchor = date;
      _scrollTarget = date;
    });
    if (!sameMonth || _error != null) {
      _load();
    } else if (!_loading) {
      _scrollAfterLayout();
    }
  }

  void _scrollAfterLayout() {
    final target = _scrollTarget;
    if (target == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _scrollTarget != target || !_verticalScroll.hasClients) {
        return;
      }
      final row = _dayKeys[target.day - 1].currentContext?.findRenderObject();
      if (row == null || !row.attached) return;
      _scrollTarget = null;
      // Only reveal the row in the vertical viewport.
      _verticalScroll.position.ensureVisible(
        row,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _anchor,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Chọn ngày',
    );
    if (picked == null || !mounted) return;
    _showDate(picked);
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
            onPressed: () => _showDate(DateUtils.dateOnly(DateTime.now())),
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
                  onPressed: () =>
                      _showDate(DateTime(_anchor.year, _anchor.month - 1)),
                  tooltip: 'Tháng trước',
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        _monthTitle(_anchor),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      _showDate(DateTime(_anchor.year, _anchor.month + 1)),
                  tooltip: 'Tháng sau',
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          const _Legend(),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? WorkLogLoadError(onRetry: _load)
                : _WorkLogTable(
                    month: _anchor,
                    daysByDate: daysByDate,
                    payrollStartDay: widget.payrollStartDay,
                    dayKeys: _dayKeys,
                    verticalScroll: _verticalScroll,
                    horizontalScroll: _horizontalScroll,
                    onOpenDay: _openDay,
                    onRefresh: _load,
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
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.circle, size: 12, color: _todayColor),
        SizedBox(width: 6),
        Flexible(child: Text('Hôm nay')),
        SizedBox(width: 18),
        Icon(Icons.circle, size: 12, color: _paydayColor),
        SizedBox(width: 6),
        Flexible(child: Text('Ngày chốt lương')),
      ],
    ),
  );
}

const _dateWidth = 116.0;
const _totalWidth = 130.0;
const _minRowHeight = 62.0;
const _todayColor = Colors.teal;
const _paydayColor = Colors.deepOrange;

class _WorkLogTable extends StatelessWidget {
  const _WorkLogTable({
    required this.month,
    required this.daysByDate,
    required this.payrollStartDay,
    required this.dayKeys,
    required this.verticalScroll,
    required this.horizontalScroll,
    required this.onOpenDay,
    required this.onRefresh,
  });

  final DateTime month;
  final Map<DateTime, WorkDay> daysByDate;
  final int payrollStartDay;
  final List<GlobalKey> dayKeys;
  final ScrollController verticalScroll;
  final ScrollController horizontalScroll;
  final ValueChanged<DateTime> onOpenDay;
  final RefreshCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final today = DateUtils.dateOnly(DateTime.now());
    final dayCount = DateUtils.getDaysInMonth(month.year, month.month);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.clamp(
          _dateWidth + 204 + _totalWidth,
          double.infinity,
        );
        return SingleChildScrollView(
          key: const PageStorageKey('work-log-horizontal'),
          controller: horizontalScroll,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                _PinnedDateRow(
                  scrollController: horizontalScroll,
                  background: colors.surfaceContainerHighest,
                  dateCell: const Text('NGÀY', style: _headStyle),
                  details: const _WorkColumns(
                    work: Text('CÔNG VIỆC · SỐ LƯỢNG', style: _headStyle),
                    total: Text(
                      'TỔNG NGÀY',
                      textAlign: TextAlign.end,
                      style: _headStyle,
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, viewport) => RefreshIndicator(
                      onRefresh: onRefresh,
                      child: SingleChildScrollView(
                        key: const PageStorageKey('work-log-vertical'),
                        controller: verticalScroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        // Leave enough room to align even the last day under the header.
                        padding: EdgeInsets.only(
                          bottom: (viewport.maxHeight - _minRowHeight).clamp(
                            80.0,
                            double.infinity,
                          ),
                        ),
                        child: Column(
                          children: [
                            for (var day = 1; day <= dayCount; day++)
                              _WorkLogDayRow(
                                key: dayKeys[day - 1],
                                date: DateTime(month.year, month.month, day),
                                workDay:
                                    daysByDate[DateTime(
                                      month.year,
                                      month.month,
                                      day,
                                    )],
                                today: today,
                                payrollStartDay: payrollStartDay,
                                horizontalScroll: horizontalScroll,
                                onOpen: onOpenDay,
                              ),
                          ],
                        ),
                      ),
                    ),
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

class _WorkLogDayRow extends StatelessWidget {
  const _WorkLogDayRow({
    super.key,
    required this.date,
    required this.workDay,
    required this.today,
    required this.payrollStartDay,
    required this.horizontalScroll,
    required this.onOpen,
  });

  final DateTime date;
  final WorkDay? workDay;
  final DateTime today;
  final int payrollStartDay;
  final ScrollController horizontalScroll;
  final ValueChanged<DateTime> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isToday = DateUtils.isSameDay(date, today);
    final payday = PayrollPeriod.containing(date, payrollStartDay).endInclusive;
    final isPayday = DateUtils.isSameDay(date, payday);
    final dateLabel = _shortDate(date);
    final entries = workDay?.entries ?? const <WorkEntry>[];
    final background = isToday
        ? Color.alphaBlend(_todayColor.withValues(alpha: .08), colors.surface)
        : colors.surface;
    return InkWell(
      onTap: () => onOpen(date),
      child: Container(
        constraints: const BoxConstraints(minHeight: _minRowHeight),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        ),
        child: _PinnedDateRow(
          scrollController: horizontalScroll,
          background: background,
          dateCell: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dateLabel,
                semanticsLabel: [
                  dateLabel,
                  if (isToday) 'Hôm nay',
                  if (isPayday) 'Ngày chốt lương',
                ].join(', '),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: isPayday
                      ? _paydayColor
                      : (isToday ? _todayColor : null),
                ),
              ),
              Text(_weekday(date), style: theme.textTheme.bodySmall),
            ],
          ),
          details: _WorkColumns(
            work: entries.isEmpty
                ? Text('—', style: TextStyle(color: colors.outline))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry in entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '• ${entry.taskName}  ·  ${entry.quantity}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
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
            total: Text(
              workDay == null ? '—' : formatVnd(workDay!.total),
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: workDay == null ? colors.outline : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinnedDateRow extends StatelessWidget {
  const _PinnedDateRow({
    required this.scrollController,
    required this.background,
    required this.dateCell,
    required this.details,
  });

  final ScrollController scrollController;
  final Color background;
  final Widget dateCell;
  final Widget details;

  @override
  Widget build(BuildContext context) => Material(
    color: background,
    child: IntrinsicHeight(
      child: Row(
        // Lay out the date on the left and paint it after the scrolling cells.
        textDirection: TextDirection.rtl,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: details),
          ListenableBuilder(
            listenable: scrollController,
            builder: (context, child) => Transform.translate(
              offset: Offset(
                scrollController.hasClients ? scrollController.offset : 0,
                0,
              ),
              child: child,
            ),
            child: Container(
              width: _dateWidth,
              decoration: BoxDecoration(
                color: background,
                border: Border(
                  right: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: dateCell,
            ),
          ),
        ],
      ),
    ),
  );
}

class _WorkColumns extends StatelessWidget {
  const _WorkColumns({required this.work, required this.total});

  final Widget work;
  final Widget total;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: work),
        const SizedBox(width: 12),
        SizedBox(width: _totalWidth - 12, child: total),
      ],
    ),
  );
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
