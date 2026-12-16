import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/apartment.dart';
import '../../models/contractor.dart';
import '../../models/task_summary.dart';
import 'new_task_view_model.dart';

class NewTaskScreen extends ConsumerStatefulWidget {
  const NewTaskScreen({super.key, required this.projectId, this.projectName});

  final String projectId;
  final String? projectName;

  @override
  ConsumerState<NewTaskScreen> createState() => _NewTaskScreenState();
}

class _NewTaskScreenState extends ConsumerState<NewTaskScreen> {
  bool _showErrors = false;
  String? _saveError;

  Future<void> _submit(NewTaskViewModel vm, NewTaskState form) async {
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
      setState(() => _saveError = _message(failure, 'save the task'));
    }
  }

  Future<void> _pickDate(NewTaskViewModel vm, DateTime? current) async {
    FocusScope.of(context).unfocus();
    final date = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (mounted && date != null) vm.setDueDate(date);
  }

  @override
  Widget build(BuildContext context) {
    final provider = newTaskViewModelProvider(widget.projectId);
    final state = ref.watch(provider);
    final vm = ref.read(provider.notifier);
    final theme = Theme.of(context);
    final result = state.value;
    final form = result is Success<NewTaskState> ? result.value : null;
    final busy = form?.isSubmitting == true;

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        backgroundColor: theme.colorScheme.surfaceContainerLow,
        appBar: AppBar(
          leading: busy ? const SizedBox.shrink() : const BackButton(),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('New task'),
              if (widget.projectName?.isNotEmpty == true)
                Text(
                  widget.projectName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: state.isLoading
              ? const Center(child: CircularProgressIndicator())
              : form == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _message(
                          result is Failed<NewTaskState>
                              ? result.failure
                              : Failure.unknown,
                          'load the task form',
                        ),
                      ),
                      TextButton(
                        onPressed: vm.retry,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : form.phases.isEmpty
              ? const Center(
                  child: Text('Activate a phase in Work plan first.'),
                )
              : _form(form, vm),
        ),
      ),
    );
  }

  Widget _form(NewTaskState form, NewTaskViewModel vm) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final errors = _showErrors ? form.invalidFields : const <NewTaskField>{};
    final date = form.dueDate;
    final contractor = form.contractors
        .where((c) => c.id == form.contractorId)
        .firstOrNull;
    final busy = form.isSubmitting || form.isCreatingContractor;
    final errorStyle = theme.textTheme.bodySmall?.copyWith(color: colors.error);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: AbsorbPointer(
        absorbing: busy,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            _dropdown(
              label: 'Phase',
              value: form.projectPhaseId,
              items: {
                for (final p in form.phases) p.id: p.name ?? 'Unnamed phase',
              },
              error: errors.contains(NewTaskField.phase)
                  ? 'Select a phase.'
                  : null,
              onChanged: vm.selectPhase,
            ),
            TextFormField(
              initialValue: form.activity,
              decoration: _field(
                'Activity *',
                hint: 'What needs to be done?',
                error: errors.contains(NewTaskField.activity)
                    ? 'Enter an activity.'
                    : null,
              ),
              onChanged: vm.setActivity,
              textCapitalization: TextCapitalization.sentences,
            ),
            Text('Scope *', style: theme.textTheme.titleSmall),
            SegmentedButton<TaskScope>(
              expandedInsets: EdgeInsets.zero,
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                selectedBackgroundColor: colors.primary,
                selectedForegroundColor: colors.onPrimary,
                backgroundColor: colors.surface,
                side: BorderSide(color: colors.outlineVariant),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              segments: const [
                ButtonSegment(
                  value: TaskScope.building,
                  label: Text('Entire building', textAlign: TextAlign.center),
                ),
                ButtonSegment(value: TaskScope.floor, label: Text('Floor')),
                ButtonSegment(
                  value: TaskScope.apartments,
                  label: Text('Apartments', textAlign: TextAlign.center),
                ),
              ],
              selected: {form.scope},
              onSelectionChanged: (scopes) {
                FocusScope.of(context).unfocus();
                vm.setScope(scopes.single);
              },
            ),
            if (form.scope == TaskScope.floor)
              _dropdown(
                label: 'Floor',
                value: form.floorId,
                items: {for (final f in form.floors) f.id: f.label},
                error: form.floors.isEmpty
                    ? 'No floors available.'
                    : errors.contains(NewTaskField.floor)
                    ? 'Select a floor.'
                    : null,
                onChanged: vm.selectFloor,
              ),
            if (form.scope == TaskScope.apartments) ...[
              _apartments(form, vm),
              if (errors.contains(NewTaskField.apartments))
                Text('Select at least one apartment.', style: errorStyle),
            ],
            Text('Room type', style: theme.textTheme.titleSmall),
            Wrap(
              spacing: 6,
              children: [
                _chip(
                  'All',
                  form.roomTypeId == null,
                  () => vm.selectRoomType(null),
                ),
                for (final room in form.roomTypes)
                  _chip(
                    room.name,
                    form.roomTypeId == room.id,
                    () => vm.selectRoomType(room.id),
                  ),
              ],
            ),
            if (errors.contains(NewTaskField.roomType))
              Text('Select an available room type.', style: errorStyle),
            if (form.titlePreview.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Task title', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(
                      form.titlePreview,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _pickContractor(form, vm),
                    child: InputDecorator(
                      decoration: _field(
                        'Contractor',
                        suffix: const Icon(Icons.search),
                        error: errors.contains(NewTaskField.contractor)
                            ? 'Select an available contractor.'
                            : null,
                      ),
                      child: Text(
                        contractor == null
                            ? 'Unassigned'
                            : [contractor.name, ?contractor.trade].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'New contractor',
                  icon: const Icon(Icons.add),
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      enableDrag: false,
                      builder: (_) => _ContractorSheet(vm: vm),
                    );
                  },
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: form.priceText,
                    decoration: _field(
                      'Agreed price',
                      hint: 'Enter amount',
                      error: errors.contains(NewTaskField.price)
                          ? 'Enter a valid non-negative price.'
                          : null,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: vm.setPrice,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () => _pickDate(vm, date),
                    child: InputDecorator(
                      decoration: _field(
                        'Due date',
                        suffix: date == null
                            ? const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                              )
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
                ),
              ],
            ),
            if (errors.isNotEmpty)
              Text('Check the highlighted fields above.', style: errorStyle)
            else if (_saveError != null)
              Text(_saveError!, style: errorStyle),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
              onPressed: busy ? null : () => _submit(vm, form),
              child: form.isSubmitting
                  ? const _Spinner()
                  : const Text('Save task'),
            ),
          ],
        ),
      ),
    );
  }

  void _pickContractor(NewTaskState form, NewTaskViewModel vm) {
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
              final matches = form.contractors
                  .where((c) => c.name.toLowerCase().contains(query))
                  .toList();
              void choose(String? id) {
                vm.selectContractor(id);
                Navigator.pop(context);
              }

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      decoration: _field(
                        'Search contractors',
                        suffix: const Icon(Icons.search),
                      ),
                      onChanged: (text) =>
                          update(() => query = text.trim().toLowerCase()),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: 1 + (matches.isEmpty ? 1 : matches.length),
                      itemBuilder: (_, index) {
                        if (index == 0) {
                          return ListTile(
                            title: const Text('Unassigned'),
                            selected: form.contractorId == null,
                            onTap: () => choose(null),
                          );
                        }
                        if (matches.isEmpty) {
                          return Center(
                            child: Text(
                              query.isEmpty
                                  ? 'No contractors yet.'
                                  : 'No matching contractors.',
                            ),
                          );
                        }
                        final c = matches[index - 1];
                        return ListTile(
                          title: Text(c.name),
                          subtitle: c.trade == null ? null : Text(c.trade!),
                          selected: c.id == form.contractorId,
                          onTap: () => choose(c.id),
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

  Widget _apartments(NewTaskState form, NewTaskViewModel vm) {
    final theme = Theme.of(context);
    final byFloor = <String, List<Apartment>>{};
    final counts = <String, int>{};
    for (final apartment in form.apartments) {
      (byFloor[apartment.floorId] ??= []).add(apartment);
      if (form.apartmentIds.contains(apartment.id)) {
        counts[apartment.floorId] = (counts[apartment.floorId] ?? 0) + 1;
      }
    }
    final floors = form.floors.where((f) => byFloor.containsKey(f.id));
    return Material(
      color: theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Select apartments *',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (form.apartmentIds.isNotEmpty)
                  Text(
                    '${form.apartmentIds.length} selected',
                    style: theme.textTheme.labelMedium,
                  ),
              ],
            ),
          ),
          if (floors.isEmpty)
            const ListTile(title: Text('No apartments available.')),
          for (final (index, floor) in floors.indexed) ...[
            const Divider(height: 1),
            ExpansionTile(
              key: PageStorageKey(floor.id),
              initiallyExpanded: index == 0,
              tilePadding: const EdgeInsets.symmetric(horizontal: 12),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              minTileHeight: 48,
              shape: const Border(),
              title: Row(
                children: [
                  Expanded(
                    child: Text(floor.label, style: theme.textTheme.bodyMedium),
                  ),
                  if (counts[floor.id] case final count?)
                    Text('$count selected', style: theme.textTheme.labelMedium),
                ],
              ),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 6,
                    children: [
                      for (final apartment in byFloor[floor.id]!)
                        FilterChip(
                          label: Text(apartment.label),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                          showCheckmark: false,
                          selected: form.apartmentIds.contains(apartment.id),
                          onSelected: (_) => vm.toggleApartment(apartment.id),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _field(
    String label, {
    String? hint,
    String? error,
    Widget? suffix,
  }) {
    final colors = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      errorText: error,
      errorMaxLines: 3,
      suffixIcon: suffix,
      filled: true,
      fillColor: colors.surface,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
    );
  }

  Widget _dropdown({
    required String label,
    required String? value,
    required Map<String, String> items,
    required ValueChanged<String?> onChanged,
    String? error,
  }) {
    return InputDecorator(
      decoration: _field('$label *', error: error).copyWith(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          hint: Text('Select ${label.toLowerCase()}'),
          items: [
            for (final entry in items.entries)
              DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _ContractorSheet extends StatefulWidget {
  const _ContractorSheet({required this.vm});
  final NewTaskViewModel vm;

  @override
  State<_ContractorSheet> createState() => _ContractorSheetState();
}

class _ContractorSheetState extends State<_ContractorSheet> {
  String _name = '';
  String _phone = '';
  String? _trade;
  String? _error;
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await widget.vm.createContractor(
      name: _name,
      phone: _phone,
      trade: _trade,
    );
    if (!mounted) return;
    if (result is Success<Contractor>) {
      Navigator.pop(context);
    } else if (result case Failed(:final failure)) {
      setState(() {
        _saving = false;
        _error = cleanTaskText(_name).isEmpty
            ? 'Enter a name or company name.'
            : _message(failure, 'save the contractor');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_saving,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'New contractor',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              TextField(
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Name or company name *',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                onChanged: (value) => _name = value,
              ),
              TextField(
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
                onChanged: (value) => _phone = value,
              ),
              Text('Trade', style: theme.textTheme.titleSmall),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final trade in const [
                    'Tiler',
                    'Electrician',
                    'Plumber',
                    'Carpenter',
                    'Plasterer',
                    'Other',
                  ])
                    _chip(
                      trade,
                      _trade == trade,
                      _saving
                          ? null
                          : () => setState(
                              () => _trade = _trade == trade ? null : trade,
                            ),
                    ),
                ],
              ),
              if (_error != null)
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const _Spinner()
                    : const Text('Save contractor'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _chip(String label, bool selected, VoidCallback? onTap) => ChoiceChip(
  label: Text(label),
  selected: selected,
  showCheckmark: false,
  labelPadding: const EdgeInsets.symmetric(horizontal: 6),
  materialTapTargetSize: MaterialTapTargetSize.padded,
  shape: const StadiumBorder(),
  onSelected: onTap == null ? null : (_) => onTap(),
);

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
