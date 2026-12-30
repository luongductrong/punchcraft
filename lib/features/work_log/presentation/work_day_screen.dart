import 'package:material_ui/material_ui.dart';

import '../../../core/logging/app_log.dart';
import '../../../shared/formatting/display_format.dart';
import '../../../shared/formatting/exact_value.dart';
import '../../../shared/formatting/grouped_number_input.dart';
import '../../../shared/l10n/app_strings.dart';
import '../../tasks/domain/task_definition.dart';
import '../data/work_log_repository.dart';
import '../domain/work_day.dart';
import 'backdated_rates_dialog.dart';
import 'work_log_load_error.dart';

class WorkDayScreen extends StatefulWidget {
  const WorkDayScreen({
    super.key,
    required this.repository,
    required this.date,
  });
  final WorkLogRepository repository;
  final DateTime date;

  @override
  State<WorkDayScreen> createState() => _WorkDayScreenState();
}

class _WorkDayScreenState extends State<WorkDayScreen> {
  WorkDay? _day;
  List<TaskDefinition> _tasks = const [];
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final day = await widget.repository.loadDay(widget.date);
      final tasks = await widget.repository.loadTasksForDay(day);
      if (!mounted) return;
      setState(() {
        _day = day;
        _tasks = tasks;
        _loading = false;
      });
    } catch (error, stackTrace) {
      logError('workLog.loadDay', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _edit([WorkEntry? entry]) async {
    final day = _day;
    if (day == null) return;
    final confirmRates =
        !day.hasSnapshot &&
        DateUtils.dateOnly(day.date)
            .isBefore(DateUtils.dateOnly(DateTime.now()));
    final editor = DialogRoute<_EntryDraft>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EntryEditor(
        repository: widget.repository,
        day: day,
        tasks: _tasks,
        confirmRates: confirmRates,
        entry: entry,
      ),
    );
    final draft = await Navigator.of(context, rootNavigator: true).push(editor);
    if (draft == null || !mounted) return;
    if (confirmRates) {
      await editor.completed;
      if (!mounted) return;
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => BackdatedRatesDialog(
          taskId: draft.taskId,
          tasks: day.tasks,
          onConfirm: (rules) => widget.repository.saveEntry(
            day,
            taskId: draft.taskId,
            quantity: draft.quantity,
            overrideRules: rules,
          ),
          errorMessage: _workLogErrorMessage,
        ),
      );
      if (saved != true || !mounted) return;
    }
    await _load();
  }

  Future<void> _delete(WorkEntry entry) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.deleteWorkEntryTitle),
        content: Text(AppStrings.deleteWorkEntryPrompt(entry.taskName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _loading = true);
    try {
      await widget.repository.deleteEntry(widget.date, entry.id);
      if (mounted) _load();
    } catch (error, stackTrace) {
      logError('workLog.deleteEntry', error: error, stackTrace: stackTrace);
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_workLogErrorMessage(error))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = _day;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          MaterialLocalizations.of(context).formatFullDate(widget.date),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? WorkLogLoadError(onRetry: _load)
                : day == null
                ? const SizedBox.shrink()
                : day.entries.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.edit_calendar_outlined, size: 44),
                        const SizedBox(height: 12),
                        const Text(AppStrings.noWorkEntries),
                        const SizedBox(height: 6),
                        Text(
                          _tasks.any((task) => !task.isCurrency)
                              ? AppStrings.addWorkForDay
                              : AppStrings.createTaskBeforeLogging,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: day.entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final entry = day.entries[index];
                      return Card(
                        child: ListTile(
                          title: Text(entry.taskName),
                          subtitle: Text(
                            formatQuantity(entry.quantity, entry.unit),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                formatVnd(entry.amount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              IconButton(
                                tooltip: AppStrings.editWorkEntryTooltip,
                                onPressed: () => _edit(entry),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: AppStrings.delete,
                                onPressed: () => _delete(entry),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (day != null)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        AppStrings.dayTotal,
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      formatVnd(day.total),
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 14),
                    FilledButton.icon(
                      onPressed:
                          _loading || !_tasks.any((task) => !task.isCurrency)
                          ? null
                          : () => _edit(),
                      icon: const Icon(Icons.add),
                      label: const Text(AppStrings.add),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EntryEditor extends StatefulWidget {
  const _EntryEditor({
    required this.repository,
    required this.day,
    required this.tasks,
    required this.confirmRates,
    this.entry,
  });

  final WorkLogRepository repository;
  final WorkDay day;
  final List<TaskDefinition> tasks;
  final bool confirmRates;
  final WorkEntry? entry;

  @override
  State<_EntryEditor> createState() => _EntryEditorState();
}

typedef _EntryDraft = ({int taskId, ExactValue quantity});

class _EntryEditorState extends State<_EntryEditor> {
  late final TextEditingController _quantityController;
  late int? _taskId;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _taskId =
        widget.entry?.taskId ??
        widget.tasks.where((task) => !task.isCurrency).firstOrNull?.id;
    final quantity = widget.entry?.quantity;
    _quantityController = TextEditingController(
      text: quantity == null ? '1' : formatExactValue(quantity),
    );
    _quantityController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  TaskDefinition? get _selectedTask {
    for (final task in widget.tasks) {
      if (task.id == _taskId) return task;
    }
    return null;
  }

  BigInt? get _preview {
    final task = _selectedTask;
    if (task == null) return null;
    try {
      final quantity = parseGroupedNumber(_quantityController.text);
      if (!quantity.isPositive || !quantity.isFiniteDecimal) return null;
      return calculateWorkAmount(widget.tasks, task.id, quantity);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save() async {
    final task = _selectedTask;
    if (task == null) {
      setState(() => _error = AppStrings.selectTaskBeforeSaving);
      return;
    }
    ExactValue quantity;
    try {
      quantity = parseGroupedNumber(_quantityController.text);
      if (!quantity.isPositive || !quantity.isFiniteDecimal) {
        throw const FormatException();
      }
    } catch (_) {
      setState(() => _error = AppStrings.positiveQuantityRequired);
      return;
    }

    final draft = (taskId: task.id, quantity: quantity);
    if (widget.confirmRates) {
      Navigator.pop(context, draft);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repository.saveEntry(
        widget.day,
        entryId: widget.entry?.id,
        taskId: task.id,
        quantity: quantity,
      );
      if (mounted) Navigator.pop(context, draft);
    } catch (error, stackTrace) {
      logError('workLog.saveEntry', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _workLogErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final estimate = _preview;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          widget.entry == null
              ? AppStrings.addWorkEntry
              : AppStrings.editWorkEntry,
        ),
        scrollable: true,
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<int>(
                initialValue: _taskId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: AppStrings.tasks,
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final task in widget.tasks.where(
                    (task) => !task.isCurrency,
                  ))
                    DropdownMenuItem(
                      value: task.id,
                      child: Text(task.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (id) => setState(() => _taskId = id),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _quantityController,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [GroupedNumberInputFormatter()],
                decoration: InputDecoration(
                  labelText: AppStrings.quantity,
                  hintText: AppStrings.quantityExample,
                  border: const OutlineInputBorder(),
                  suffix: switch (_selectedTask?.unit) {
                    final String unit => ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 100),
                      child: Text(unit, overflow: TextOverflow.ellipsis),
                    ),
                    _ => null,
                  },
                ),
              ),
              if (_selectedTask case TaskDefinition(
                rate: final rate?,
                :final targetId,
              )) ...[
                const SizedBox(height: 8),
                Text(
                  AppStrings.workEntryConversion(
                    formatExactValue(rate),
                    widget.tasks
                        .firstWhere((target) => target.id == targetId)
                        .name,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer
                      .withValues(alpha: .55),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    const Text(AppStrings.estimatedTotal),
                    Text(
                      estimate == null
                          ? AppStrings.notAvailable
                          : formatVnd(estimate),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _saving
                  ? AppStrings.saving
                  : (widget.confirmRates
                        ? AppStrings.continueAction
                        : AppStrings.save),
            ),
          ),
        ],
      ),
    );
  }
}

String _workLogErrorMessage(Object error) => switch (error) {
  WorkLogException(:final message) ||
  TaskValidationException(:final message) => message,
  _ => AppStrings.cannotUpdateWorkEntry,
};
