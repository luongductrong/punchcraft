import 'package:material_ui/material_ui.dart';

import '../../../core/logging/app_log.dart';
import '../../../shared/formatting/display_format.dart';
import '../../../shared/l10n/app_strings.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_date_picker.dart';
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
    _scrollTarget = _anchor;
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
    } catch (error, stackTrace) {
      logError('workLog.loadMonth', error: error, stackTrace: stackTrace);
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
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _anchor,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      helpText: AppStrings.selectDate,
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
        title: const Text(AppStrings.workLog),
        actions: [
          IconButton(
            tooltip: AppStrings.selectDate,
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month_outlined),
          ),
          IconButton(
            tooltip: AppStrings.today,
            onPressed: () => _showDate(DateUtils.dateOnly(DateTime.now())),
            icon: const Icon(Icons.today_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openDay(DateUtils.dateOnly(DateTime.now())),
        icon: const Icon(Icons.add),
        label: const Text(AppStrings.logWorkToday),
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
                  tooltip: AppStrings.previousMonth,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        AppStrings.monthTitle(_anchor),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      _showDate(DateTime(_anchor.year, _anchor.month + 1)),
                  tooltip: AppStrings.nextMonth,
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
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CalendarColors>()!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.circle, size: 12, color: colors.today),
          const SizedBox(width: 6),
          const Flexible(child: Text(AppStrings.today)),
          const SizedBox(width: 18),
          Icon(Icons.circle, size: 12, color: colors.payrollCutoff),
          const SizedBox(width: 6),
          const Flexible(child: Text(AppStrings.payrollCutoff)),
        ],
      ),
    );
  }
}

const _minRowHeight = 62.0;
const _cellPadding = 12.0;
const _columnLabels = [
  AppStrings.taskColumn,
  AppStrings.quantityColumn,
  AppStrings.amountColumn,
  AppStrings.dayTotalColumn,
];
const _dateTextStyle = TextStyle(fontWeight: FontWeight.w600);
const _totalTextStyle = TextStyle(fontWeight: FontWeight.w700);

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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final today = DateUtils.dateOnly(DateTime.now());
    final dayCount = DateUtils.getDaysInMonth(month.year, month.month);
    final dates = List.generate(
      dayCount,
      (index) => DateTime(month.year, month.month, index + 1),
    );
    final bodyStyle =
        theme.textTheme.bodyMedium ?? DefaultTextStyle.of(context).style;
    final headerStyle = bodyStyle.merge(_headStyle);
    final totalStyle = bodyStyle.merge(_totalTextStyle);
    final dateStyle = bodyStyle.merge(_dateTextStyle);
    final weekdayStyle = bodyStyle.merge(theme.textTheme.bodySmall);

    double textWidth(String value, TextStyle style) =>
        TextPainter.computeMaxIntrinsicWidth(
          text: TextSpan(text: value, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.localeOf(context),
        ).ceilToDouble() +
        _cellPadding * 2;

    var dateWidth = textWidth(AppStrings.dateColumn, headerStyle) + 1;
    final widths = [
      for (final label in _columnLabels) textWidth(label, headerStyle),
    ];
    for (final date in dates) {
      dateWidth = dateWidth.clamp(
        textWidth(_shortDate(date), dateStyle) + 1,
        double.infinity,
      );
      dateWidth = dateWidth.clamp(
        textWidth(AppStrings.weekday(date.weekday), weekdayStyle) + 1,
        double.infinity,
      );
      final day = daysByDate[date];
      if (day == null) continue;
      for (final entry in day.entries) {
        final cells = _entryCells(entry);
        for (var index = 0; index < cells.length; index++) {
          widths[index] = widths[index].clamp(
            textWidth(cells[index], bodyStyle),
            double.infinity,
          );
        }
      }
      widths[3] = widths[3].clamp(
        textWidth(formatVnd(day.total), totalStyle),
        double.infinity,
      );
    }
    final contentWidth = widths.fold(dateWidth, (sum, width) => sum + width);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.clamp(contentWidth, double.infinity);
        final columnWidths = [...widths];
        columnWidths[0] += width - contentWidth;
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
                  dateWidth: dateWidth,
                  dateCell: Text(
                    AppStrings.dateColumn,
                    style: headerStyle,
                    softWrap: false,
                  ),
                  details: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: _WorkColumns(
                      widths: columnWidths,
                      cells: _columnLabels,
                      style: headerStyle,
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
                            for (final date in dates)
                              _WorkLogDayRow(
                                key: dayKeys[date.day - 1],
                                date: date,
                                workDay: daysByDate[date],
                                dateWidth: dateWidth,
                                columnWidths: columnWidths,
                                bodyStyle: bodyStyle,
                                totalStyle: totalStyle,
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
    required this.dateWidth,
    required this.columnWidths,
    required this.bodyStyle,
    required this.totalStyle,
    required this.today,
    required this.payrollStartDay,
    required this.horizontalScroll,
    required this.onOpen,
  });

  final DateTime date;
  final WorkDay? workDay;
  final double dateWidth;
  final List<double> columnWidths;
  final TextStyle bodyStyle;
  final TextStyle totalStyle;
  final DateTime today;
  final int payrollStartDay;
  final ScrollController horizontalScroll;
  final ValueChanged<DateTime> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final calendarColors = theme.extension<CalendarColors>()!;
    final isToday = DateUtils.isSameDay(date, today);
    final payday = PayrollPeriod.containing(date, payrollStartDay).endInclusive;
    final isPayday = DateUtils.isSameDay(date, payday);
    final dateLabel = _shortDate(date);
    final entries = workDay?.entries ?? const <WorkEntry>[];
    final background = isToday
        ? calendarColors.todayBackground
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
          dateWidth: dateWidth,
          dateCell: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dateLabel,
                softWrap: false,
                semanticsLabel: [
                  dateLabel,
                  if (isToday) AppStrings.today,
                  if (isPayday) AppStrings.payrollCutoff,
                ].join(', '),
                style: bodyStyle
                    .merge(_dateTextStyle)
                    .copyWith(
                      color: isPayday
                          ? calendarColors.payrollCutoff
                          : (isToday ? calendarColors.today : null),
                    ),
              ),
              Text(
                AppStrings.weekday(date.weekday),
                style: bodyStyle.merge(theme.textTheme.bodySmall),
                softWrap: false,
              ),
            ],
          ),
          details: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      if (entries.isEmpty)
                        _WorkColumns(
                          widths: columnWidths,
                          cells: const [AppStrings.notAvailable, '', ''],
                          style: bodyStyle.copyWith(color: colors.outline),
                        ),
                      for (final entry in entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: _WorkColumns(
                            widths: columnWidths,
                            cells: _entryCells(entry),
                            style: bodyStyle,
                          ),
                        ),
                    ],
                  ),
                ),
                _WorkCell(
                  width: columnWidths.last,
                  label: workDay == null
                      ? AppStrings.notAvailable
                      : formatVnd(workDay!.total),
                  style: totalStyle.copyWith(
                    color: workDay == null ? colors.outline : null,
                  ),
                  numeric: true,
                ),
              ],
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
    required this.dateWidth,
    required this.dateCell,
    required this.details,
  });

  final ScrollController scrollController;
  final Color background;
  final double dateWidth;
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
              width: dateWidth,
              decoration: BoxDecoration(
                color: background,
                border: Border(
                  right: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: _cellPadding,
                vertical: 10,
              ),
              child: dateCell,
            ),
          ),
        ],
      ),
    ),
  );
}

class _WorkColumns extends StatelessWidget {
  const _WorkColumns({
    required this.widths,
    required this.cells,
    required this.style,
  });

  final List<double> widths;
  final List<String> cells;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var index = 0; index < cells.length; index++)
        _WorkCell(
          width: widths[index],
          label: cells[index],
          style: style,
          numeric: index > 0,
        ),
    ],
  );
}

class _WorkCell extends StatelessWidget {
  const _WorkCell({
    required this.width,
    required this.label,
    required this.style,
    required this.numeric,
  });

  final double width;
  final String label;
  final TextStyle style;
  final bool numeric;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: const EdgeInsets.symmetric(horizontal: _cellPadding),
    child: Text(
      label,
      style: style,
      softWrap: false,
      textAlign: numeric ? TextAlign.end : TextAlign.start,
    ),
  );
}

List<String> _entryCells(WorkEntry entry) => [
  entry.taskName,
  formatQuantity(entry.quantity, entry.unit),
  formatVnd(entry.amount),
];

const _headStyle = TextStyle(
  fontSize: 11,
  letterSpacing: .6,
  fontWeight: FontWeight.w700,
);

String _shortDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
