import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/defect.dart';
import '../../services/photo_picker.dart';
import '../core/app_card.dart';
import '../core/defect_labels.dart';
import '../core/error_state.dart';
import '../core/loading_state.dart';
import '../core/photo_selection.dart';
import '../core/screen_header.dart';
import '../core/status_badge.dart';
import 'defect_details_view_model.dart';

/// Screen 13: one defect with its photos, status, contractor and history
/// (#25). Without drawing on the photo, Viber and appointments.
class DefectDetailsScreen extends ConsumerStatefulWidget {
  const DefectDetailsScreen({
    super.key,
    required this.defectId,
    this.projectId,
  });

  final String defectId;

  /// The project of the route; a defect of another project is not shown.
  final String? projectId;

  @override
  ConsumerState<DefectDetailsScreen> createState() =>
      _DefectDetailsScreenState();
}

class _DefectDetailsScreenState extends ConsumerState<DefectDetailsScreen> {
  bool _picking = false;

  Future<void> _addPhoto(DefectDetailsViewModel vm) async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final bytes = await selectPhoto(context, ref.read(photoPickerProvider));
      if (mounted && bytes != null) await vm.addPhoto(bytes);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _addNote(DefectDetailsViewModel vm) async {
    final note = await showDialog<String>(
      context: context,
      builder: (context) => const _NoteDialog(),
    );
    if (mounted && note != null && note.trim().isNotEmpty) {
      await vm.addNote(note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = defectDetailsViewModelProvider(widget.defectId);
    final state = ref.watch(provider);
    final vm = ref.read(provider.notifier);
    final result = state.value;
    final loaded = result is Success<DefectDetailsState> ? result.value : null;
    final wrongProject =
        loaded != null &&
        widget.projectId != null &&
        loaded.detail.summary.projectId != widget.projectId;
    final data = wrongProject ? null : loaded;
    final defect = data?.detail.summary;
    final failure = result is Failed<DefectDetailsState>
        ? result.failure
        : wrongProject
        ? Failure.notFound
        : Failure.unknown;

    return Scaffold(
      appBar: ScreenHeader(
        title: defect?.code ?? 'Defect',
        subtitle: defect == null
            ? null
            : [
                ?defect.note,
                if (defect.apartmentLabel case final label?) 'Apt $label',
              ].join(' · '),
      ),
      body: state.isLoading && data == null
          ? const LoadingState()
          : data == null || defect == null
          ? ErrorState(
              failure: failure,
              onRetry: vm.reload,
              message: failure == Failure.notFound ? 'Defect not found.' : null,
            )
          : PopScope(
              canPop: !data.isSaving,
              child: SafeArea(top: false, child: _content(data, defect, vm)),
            ),
    );
  }

  Widget _content(
    DefectDetailsState data,
    DefectSummary defect,
    DefectDetailsViewModel vm,
  ) {
    final text = Theme.of(context).textTheme;
    final busy = data.isSaving || _picking;
    final next = nextStatus(defect.status);
    return RefreshIndicator(
      onRefresh: vm.reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (data.detail.photoUrls.isNotEmpty) ...[
            _Photos(data.detail.photoUrls),
            const SizedBox(height: 12),
          ],
          _StatusCard(defect),
          const SizedBox(height: 12),
          _ContractorCard(defect),
          const SizedBox(height: 20),
          Text(
            'HISTORY',
            style: text.labelLarge?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          _History(data.detail.events),
          if (data.failure case final failure?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(switch (failure) {
                Failure.conflict =>
                  'Someone else changed this defect. It is shown as it is now.',
                Failure.noPermission => 'You cannot change this defect.',
                Failure.noConnection =>
                  'No connection to the server. Try again.',
                _ => 'Could not save your change. Try again.',
              }, style: const TextStyle(color: AppColors.red)),
            ),
          const SizedBox(height: 16),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _addPhoto(vm),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Photo'),
                ),
              ),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _addNote(vm),
                  icon: const Icon(Icons.edit_note),
                  label: const Text('Note'),
                ),
              ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              style: next == DefectStatus.resolved
                  ? FilledButton.styleFrom(backgroundColor: AppColors.green)
                  : null,
              onPressed: busy ? null : vm.advance,
              icon: data.isSaving
                  ? const _Spinner()
                  : Icon(
                      next == DefectStatus.resolved
                          ? Icons.check
                          : Icons.arrow_forward,
                    ),
              label: Text('Mark ${next.label.toLowerCase()}'),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'A photo of the repair is optional.',
            textAlign: TextAlign.center,
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Status and severity badges, due date and the four steps.
class _StatusCard extends StatelessWidget {
  const _StatusCard(this.defect);

  final DefectSummary defect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final due = defect.dueDate;
    final reached = DefectStatus.values.indexOf(defect.status);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusBadge(defect.status.label, tone: defect.status.tone),
              StatusBadge(defect.severity.label, tone: defect.severity.tone),
              Text(
                due == null ? 'No due date' : 'Due ${_date(due)}',
                style: text.bodyMedium?.copyWith(
                  color: defect.isOverdue ? AppColors.red : AppColors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            spacing: 6,
            children: [
              for (final (index, step) in DefectStatus.values.indexed)
                Expanded(
                  child: Semantics(
                    label: index <= reached
                        ? '${step.label}, done'
                        : '${step.label}, not yet',
                    child: Column(
                      children: [
                        Container(
                          height: 5,
                          decoration: BoxDecoration(
                            color: index < reached
                                ? AppColors.green
                                : index == reached
                                ? (defect.status == DefectStatus.resolved
                                      ? AppColors.green
                                      : AppColors.orange)
                                : AppColors.border,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          step.label,
                          textAlign: TextAlign.center,
                          style: text.labelSmall?.copyWith(
                            color: index <= reached
                                ? AppColors.text
                                : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ContractorCard extends StatelessWidget {
  const _ContractorCard(this.defect);

  final DefectSummary defect;

  Future<void> _call(BuildContext context, String phone) async {
    final number = phone.replaceAll(RegExp(r'[\s().-]'), '');
    try {
      if (RegExp(r'^\+?\d+$').hasMatch(number) &&
          await launchUrl(Uri(scheme: 'tel', path: number))) {
        return;
      }
    } catch (_) {
      // A dialer is not available on every device.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the phone app.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final name = defect.contractorName;
    final phone = defect.contractorPhone?.trim();
    return AppCard(
      child: Row(
        children: [
          const CircleAvatar(child: Icon(Icons.engineering_outlined)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name ?? 'No contractor', style: text.titleMedium),
                Text(
                  ['Responsible', ?defect.contractorTrade].join(' · '),
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          if (phone != null && phone.isNotEmpty)
            IconButton(
              tooltip: 'Call contractor',
              onPressed: () => _call(context, phone),
              icon: const Icon(Icons.phone_outlined, color: AppColors.green),
            ),
        ],
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History(this.events);

  final List<DefectEvent> events;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (events.isEmpty) {
      return const AppCard(child: Text('No history yet.'));
    }
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (final (index, event) in events.indexed) ...[
            if (index > 0) const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.background,
                    child: Icon(
                      switch (event) {
                        DefectEvent(newStatus: DefectStatus.open) =>
                          Icons.warning_amber_rounded,
                        DefectEvent(newStatus: _?) => Icons.flag_outlined,
                        DefectEvent(entry: 'Photo added.') =>
                          Icons.photo_camera_outlined,
                        _ => Icons.edit_note,
                      },
                      size: 18,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_title(event), style: text.bodyMedium),
                        Text(
                          [
                            ?event.authorName,
                            _dateTime(event.createdAt.toLocal()),
                          ].join(' · '),
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// "In repair – Comes on Tuesday", "In repair" or the note itself.
  String _title(DefectEvent event) {
    final entry = event.entry;
    final status = event.newStatus;
    if (status == null) return entry ?? '';
    if (status == DefectStatus.open && entry != null) return entry;
    return entry == null ? status.label : '${status.label} – $entry';
  }
}

class _Photos extends StatelessWidget {
  const _Photos(this.urls);

  final List<String> urls;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 180,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: urls.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => ClipRRect(
          borderRadius: BorderRadius.circular(cardRadius),
          child: Semantics(
            button: true,
            label: 'Preview photo',
            child: GestureDetector(
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => Dialog.fullscreen(
                  child: SafeArea(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        InteractiveViewer(
                          maxScale: 5,
                          child: Image.network(urls[index]),
                        ),
                        const Align(
                          alignment: Alignment.topRight,
                          child: CloseButton(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              child: Image.network(
                urls[index],
                width: urls.length == 1
                    ? MediaQuery.sizeOf(context).width - 32
                    : 240,
                fit: BoxFit.cover,
                cacheWidth: 720,
                errorBuilder: (context, error, stack) => const SizedBox(
                  width: 240,
                  child: ColoredBox(
                    color: AppColors.border,
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog();

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  String _note = '';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add a note'),
      content: TextField(
        autofocus: true,
        minLines: 2,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'E.g. comes on Tuesday'),
        onChanged: (value) => setState(() => _note = value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _note.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _note),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

String _date(DateTime date) => '${date.day}.${date.month}.${date.year}';

String _dateTime(DateTime time) =>
    '${_date(time)} ${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

/// Small spinner inside a button while it saves.
class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 20,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}
