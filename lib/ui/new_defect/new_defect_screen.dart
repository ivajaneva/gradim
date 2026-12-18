import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/defect.dart';
import '../../models/task_summary.dart';
import '../../services/photo_picker.dart';
import '../core/app_card.dart';
import '../core/defect_labels.dart';
import '../core/empty_state.dart';
import '../core/error_state.dart';
import '../core/loading_state.dart';
import '../core/photo_selection.dart';
import '../core/screen_header.dart';
import 'new_defect_view_model.dart';

/// Screen 10: report a defect with a photo (#25). Without drawing on the
/// photo and without Viber.
class NewDefectScreen extends ConsumerStatefulWidget {
  const NewDefectScreen({
    super.key,
    required this.projectId,
    this.taskId,
    this.projectName,
  });

  final String projectId;

  /// The task the defect is for, when the form is opened from a task.
  final String? taskId;
  final String? projectName;

  @override
  ConsumerState<NewDefectScreen> createState() => _NewDefectScreenState();
}

class _NewDefectScreenState extends ConsumerState<NewDefectScreen> {
  bool _showErrors = false;
  bool _picking = false;
  String? _saveError;

  NewDefectArgs get _args =>
      (projectId: widget.projectId, taskId: widget.taskId);

  Future<void> _submit(NewDefectViewModel vm, NewDefectState form) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _showErrors = true;
      _saveError = null;
    });
    if (form.invalidFields.isNotEmpty) return;
    final result = await vm.submit();
    if (!mounted) return;
    if (result is Success<String>) {
      Navigator.of(context).pop(true);
    } else if (result case Failed(:final failure)) {
      setState(() => _saveError = _message(failure, 'save the defect'));
    }
  }

  Future<void> _pickPhoto(NewDefectViewModel vm) async {
    if (_picking) return;
    FocusScope.of(context).unfocus();
    setState(() => _picking = true);
    try {
      final bytes = await selectPhoto(context, ref.read(photoPickerProvider));
      if (mounted && bytes != null) vm.setPhoto(bytes);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickDate(NewDefectViewModel vm, DateTime? current) async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = await showDatePicker(
      context: context,
      initialDate: current != null && !current.isBefore(today)
          ? current
          : today,
      firstDate: today,
      lastDate: DateTime(2100, 12, 31),
    );
    if (mounted && date != null) vm.setDueDate(date);
  }

  @override
  Widget build(BuildContext context) {
    final provider = newDefectViewModelProvider(_args);
    final state = ref.watch(provider);
    final vm = ref.read(provider.notifier);
    final result = state.value;
    final form = result is Success<NewDefectState> ? result.value : null;
    final busy = form?.isSubmitting == true;

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        // The back button stays, but does nothing while saving (PopScope).
        appBar: ScreenHeader(
          title: 'New defect',
          subtitle: widget.projectName?.isNotEmpty == true
              ? widget.projectName
              : null,
        ),
        body: SafeArea(
          top: false,
          child: state.isLoading
              ? const LoadingState()
              : form == null
              ? ErrorState(
                  failure: result is Failed<NewDefectState>
                      ? result.failure
                      : Failure.unknown,
                  message: _message(
                    result is Failed<NewDefectState>
                        ? result.failure
                        : Failure.unknown,
                    'load the defect form',
                  ),
                  onRetry: vm.retry,
                )
              : form.tasks.isEmpty
              ? const EmptyState(
                  title: 'No tasks yet.',
                  icon: Icons.assignment_outlined,
                  message: 'A defect belongs to a task. Add a task first.',
                )
              : _form(form, vm),
        ),
      ),
    );
  }

  Widget _form(NewDefectState form, NewDefectViewModel vm) {
    final theme = Theme.of(context);
    final errors = _showErrors ? form.invalidFields : const <NewDefectField>{};
    final errorStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.error,
    );
    final busy = form.isSubmitting || form.savedDefectId != null;
    final date = form.dueDate;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: AbsorbPointer(
        absorbing: busy,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            _photo(form, vm),
            _taskCard(form, vm, errors.contains(NewDefectField.task)),
            if (form.task != null) ..._apartment(form, vm, errors),
            if (form.task case final task?) _ResponsibleCard(task),
            Text('Severity', style: theme.textTheme.titleSmall),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final severity in DefectSeverity.values)
                  ChoiceChip(
                    label: Text(severity.label),
                    selected: form.severity == severity,
                    showCheckmark: false,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    shape: const StadiumBorder(),
                    onSelected: (_) => vm.setSeverity(severity),
                  ),
              ],
            ),
            TextFormField(
              initialValue: form.note,
              decoration: InputDecoration(
                labelText:
                    'Description and how it must look after the repair *',
                hintText: 'What is wrong?',
                errorText: errors.contains(NewDefectField.note)
                    ? 'Describe the defect.'
                    : null,
                errorMaxLines: 3,
                floatingLabelBehavior: FloatingLabelBehavior.always,
              ),
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              onChanged: vm.setNote,
            ),
            InkWell(
              borderRadius: BorderRadius.circular(controlRadius),
              onTap: () => _pickDate(vm, date),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Repair due date',
                  errorText: errors.contains(NewDefectField.dueDate)
                      ? 'Choose today or a later date.'
                      : null,
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  suffixIcon: date == null
                      ? const Icon(Icons.calendar_today_outlined, size: 18)
                      : IconButton(
                          tooltip: 'Clear due date',
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () => vm.setDueDate(null),
                        ),
                ),
                child: Text(
                  date == null
                      ? 'Select'
                      : MaterialLocalizations.of(context)
                            .formatCompactDate(date),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
            if (errors.isNotEmpty)
              Text('Check the highlighted fields above.', style: errorStyle)
            else if (_saveError != null)
              Text(_saveError!, style: errorStyle),
            FilledButton(
              onPressed: busy ? null : () => _submit(vm, form),
              child: form.isSubmitting
                  ? const _Spinner()
                  : const Text('Save defect'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photo(NewDefectState form, NewDefectViewModel vm) {
    final photo = form.photo;
    if (photo == null) {
      return SizedBox(
        height: 140,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(cardRadius),
            ),
          ),
          onPressed: _picking ? null : () => _pickPhoto(vm),
          icon: const Icon(Icons.add_a_photo_outlined),
          label: const Text('Add photo'),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(cardRadius),
      child: Stack(
        children: [
          AspectRatio(
            aspectRatio: 1.6,
            child: Image.memory(photo, fit: BoxFit.cover, cacheWidth: 1200),
          ),
          Positioned(
            right: 8,
            top: 8,
            child: Row(
              spacing: 8,
              children: [
                IconButton(
                  style: headerButtonStyle,
                  tooltip: 'Change photo',
                  onPressed: _picking ? null : () => _pickPhoto(vm),
                  icon: const Icon(Icons.photo_camera_outlined),
                ),
                IconButton(
                  style: headerButtonStyle,
                  tooltip: 'Remove photo',
                  onPressed: () => vm.setPhoto(null),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _taskCard(NewDefectState form, NewDefectViewModel vm, bool error) {
    final theme = Theme.of(context);
    final task = form.task;
    return AppCard(
      onTap: () => _pickTask(form, vm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Task / location', style: theme.textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  task?.title ?? 'Select a task',
                  style: theme.textTheme.titleMedium,
                ),
                if (error)
                  Text(
                    'Select the task with the defect.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.muted),
        ],
      ),
    );
  }

  List<Widget> _apartment(
    NewDefectState form,
    NewDefectViewModel vm,
    Set<NewDefectField> errors,
  ) {
    final theme = Theme.of(context);
    return switch (form.coverage) {
      null => const [],
      CoverageLoading() => const [LinearProgressIndicator()],
      CoverageFailed() => [
        Row(
          children: [
            const Expanded(child: Text('Could not load the apartments.')),
            TextButton(onPressed: vm.retryCoverage, child: const Text('Retry')),
          ],
        ),
      ],
      // A task in one apartment has it selected; nothing to choose.
      CoverageLoaded(:final apartments) when apartments.length < 2 => const [],
      CoverageLoaded(:final apartments) => [
        Text('Apartment', style: theme.textTheme.titleSmall),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            ChoiceChip(
              label: const Text('Not specified'),
              selected: form.apartmentId == null,
              showCheckmark: false,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              shape: const StadiumBorder(),
              onSelected: (_) => vm.selectApartment(null),
            ),
            for (final apartment in apartments)
              ChoiceChip(
                label: Text(apartment.label),
                selected: form.apartmentId == apartment.id,
                showCheckmark: false,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                shape: const StadiumBorder(),
                onSelected: (_) => vm.selectApartment(apartment.id),
              ),
          ],
        ),
        if (errors.contains(NewDefectField.apartment))
          Text(
            'Select an apartment of this task.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
      ],
    };
  }

  void _pickTask(NewDefectState form, NewDefectViewModel vm) {
    FocusScope.of(context).unfocus();
    var query = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FractionallySizedBox(
          heightFactor: 0.8,
          child: StatefulBuilder(
            builder: (context, update) {
              final matches = form.tasks
                  .where((t) => t.title.toLowerCase().contains(query))
                  .toList();
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search tasks',
                        suffixIcon: Icon(Icons.search),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                      onChanged: (text) =>
                          update(() => query = text.trim().toLowerCase()),
                    ),
                  ),
                  Expanded(
                    child: matches.isEmpty
                        ? const Center(child: Text('No matching tasks.'))
                        : ListView.builder(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            itemCount: matches.length,
                            itemBuilder: (_, index) {
                              final task = matches[index];
                              return ListTile(
                                title: Text(task.title),
                                subtitle: Text(
                                  [
                                    ?task.phaseName,
                                    _taskStatus(task.status),
                                  ].join(' · '),
                                ),
                                selected: task.taskId == form.taskId,
                                onTap: () {
                                  vm.selectTask(task.taskId);
                                  Navigator.pop(context);
                                },
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Who repairs the defect: the contractor of the task, only shown.
class _ResponsibleCard extends StatelessWidget {
  const _ResponsibleCard(this.task);

  final TaskSummary task;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = task.contractorName;
    final phone = task.contractorPhone?.trim();
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Responsible (from the task)',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  name == null
                      ? 'No contractor on this task'
                      : [name, ?task.contractorTrade].join(' · '),
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
          ),
          if (phone != null && phone.isNotEmpty)
            Text(phone, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

String _taskStatus(TaskStatus status) => switch (status) {
  TaskStatus.notStarted => 'Not started',
  TaskStatus.inProgress => 'In progress',
  TaskStatus.completed => 'Completed',
};

/// Small spinner inside a button while it saves.
class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 20,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}

String _message(Failure failure, String action) => switch (failure) {
  Failure.noConnection => 'No connection to the server. Try again.',
  Failure.noPermission => 'You do not have permission to $action.',
  _ => 'Could not $action. Try again.',
};
