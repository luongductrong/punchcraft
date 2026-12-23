import 'package:material_ui/material_ui.dart';

import '../../../shared/formatting/display_format.dart';
import '../../../shared/formatting/exact_value.dart';
import '../../tasks/domain/task_conversion.dart';
import '../../tasks/domain/task_definition.dart';
import '../data/work_log_repository.dart';
import '../domain/work_day.dart';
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
    } catch (error) {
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
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EntryEditor(
        repository: widget.repository,
        day: day,
        tasks: _tasks,
        entry: entry,
      ),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _delete(WorkEntry entry) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa dòng công?'),
        content: Text('Xóa “${entry.taskName}” khỏi ngày này?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _loading = true);
    try {
      await widget.repository.deleteEntry(widget.date, entry.id);
      if (mounted) _load();
    } catch (error) {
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
                        const Text('Chưa có dòng công nào'),
                        const SizedBox(height: 6),
                        Text(
                          _tasks.any((task) => !task.isCurrency)
                              ? 'Thêm công việc đã làm trong ngày này.'
                              : 'Tạo công việc ở mục Công việc để ghi công.',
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
                          subtitle: Text('${entry.quantity}'),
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
                                tooltip: 'Sửa',
                                onPressed: () => _edit(entry),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Xóa',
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
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Tổng ngày',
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
                    label: const Text('Thêm'),
                  ),
                ],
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
    this.entry,
  });

  final WorkLogRepository repository;
  final WorkDay day;
  final List<TaskDefinition> tasks;
  final WorkEntry? entry;

  @override
  State<_EntryEditor> createState() => _EntryEditorState();
}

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
    _quantityController = TextEditingController(
      text: widget.entry?.quantity.toString() ?? '1',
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
      final quantity = ExactValue.parse(_quantityController.text.trim());
      if (!quantity.isPositive || !quantity.isFiniteDecimal) return null;
      return calculateWorkAmount(widget.tasks, task.id, quantity);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save() async {
    final task = _selectedTask;
    if (task == null) {
      setState(() => _error = 'Chọn một công việc trước khi lưu.');
      return;
    }
    ExactValue quantity;
    try {
      quantity = ExactValue.parse(_quantityController.text.trim());
      if (!quantity.isPositive || !quantity.isFiniteDecimal) {
        throw const FormatException();
      }
    } catch (_) {
      setState(
        () => _error = 'Nhập số lượng lớn hơn 0. Có thể dùng số thập phân.',
      );
      return;
    }

    TaskDefinition? overrideRule;
    final backdated = DateUtils.dateOnly(widget.day.date)
        .isBefore(DateUtils.dateOnly(DateTime.now()));
    if (backdated && !widget.day.hasSnapshot) {
      overrideRule = await _askRule(task);
      if (!mounted) return;
      if (overrideRule == null) return;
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
        overrideRule: overrideRule,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _workLogErrorMessage(error);
      });
    }
  }

  Future<TaskDefinition?> _askRule(TaskDefinition task) async {
    return showDialog<TaskDefinition>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _BackdatedRuleDialog(task: task, targets: widget.day.tasks),
    );
  }

  @override
  Widget build(BuildContext context) {
    final estimate = _preview;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(widget.entry == null ? 'Thêm dòng công' : 'Sửa dòng công'),
        scrollable: true,
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<int>(
                initialValue: _taskId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Công việc',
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
                decoration: const InputDecoration(
                  labelText: 'Số lượng',
                  hintText: 'Ví dụ: 215,5',
                  border: OutlineInputBorder(),
                  suffixText: 'đơn vị',
                ),
              ),
              if (_selectedTask case final task?) ...[
                const SizedBox(height: 8),
                Text(
                  'Quy đổi: ${task.rate} ${widget.tasks.firstWhere((target) => target.id == task.targetId).name}',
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
                child: Row(
                  children: [
                    const Expanded(child: Text('Tạm tính')),
                    Text(
                      estimate == null ? '—' : formatVnd(estimate),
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
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Đang lưu…' : 'Lưu'),
          ),
        ],
      ),
    );
  }
}

class _BackdatedRuleDialog extends StatefulWidget {
  const _BackdatedRuleDialog({required this.task, required this.targets});
  final TaskDefinition task;
  final List<TaskDefinition> targets;

  @override
  State<_BackdatedRuleDialog> createState() => _BackdatedRuleDialogState();
}

class _BackdatedRuleDialogState extends State<_BackdatedRuleDialog> {
  late final TextEditingController _rateController;
  late int? _targetId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _rateController = TextEditingController(
      text: widget.task.rate?.toString() ?? '',
    );
    _targetId =
        widget.targets.any((target) => target.id == widget.task.targetId)
        ? widget.task.targetId
        : TaskDefinition.vndId;
  }

  @override
  void dispose() {
    _rateController.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      final rate = ExactValue.parse(_rateController.text.trim());
      if (!rate.isPositive) throw const FormatException();
      final targetId = _targetId;
      if (targetId == null ||
          !widget.targets.any((target) => target.id == targetId)) {
        throw const FormatException();
      }
      final rule = widget.task.copyWithRule(rate, targetId);
      TaskConversion([
        for (final task in widget.targets) task.id == rule.id ? rule : task,
      ]).validate();
      Navigator.pop(context, rule);
    } on TaskValidationException catch (error) {
      setState(() => _error = error.message);
    } on FormatException {
      setState(
        () => _error = 'Nhập số lượng quy đổi dương và chọn công việc đích.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Xác nhận đơn giá'),
    scrollable: true,
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.task.name),
          const SizedBox(height: 14),
          TextField(
            controller: _rateController,
            keyboardType: TextInputType.text,
            decoration: const InputDecoration(
              labelText: 'Số lượng quy đổi',
              hintText: 'Ví dụ: 500000 hoặc 1/8',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: widget.targets.any((target) => target.id == _targetId)
                ? _targetId
                : TaskDefinition.vndId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Quy đổi thành',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final target in widget.targets.where(
                (target) => target.id != widget.task.id,
              ))
                DropdownMenuItem(
                  value: target.id,
                  child: Text(target.isCurrency ? 'VND' : target.name),
                ),
            ],
            onChanged: (value) => setState(() => _targetId = value),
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
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Xác nhận')),
    ],
  );
}

String _workLogErrorMessage(Object error) => switch (error) {
  WorkLogException(:final message) ||
  TaskValidationException(:final message) => message,
  _ => 'Không cập nhật được dòng công. Hãy thử lại.',
};
