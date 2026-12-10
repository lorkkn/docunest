import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/storage/file_storage_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/snackbars.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../categories/bloc/categories_bloc.dart';
import '../../bloc/document_editor_bloc.dart';
import '../../data/documents_repository.dart';
import '../../data/models/document_item.dart';
import 'dialog_scope.dart';
import 'document_visuals.dart';

/// Opens the add (no [document]) or edit form (FR 4.1.12, 4.1.14, 4.1.16).
Future<void> showDocumentForm(BuildContext context, {DocumentItem? document}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => withDocumentScope(
      context,
      BlocProvider(
        create: (scope) => DocumentEditorBloc(
          scope.read<DocumentsRepository>(),
          fileStorage: scope.read<FileStorageRepository>(),
        ),
        child: _DocumentFormDialog(document: document),
      ),
    ),
  );
}

class _DocumentFormDialog extends StatefulWidget {
  final DocumentItem? document;

  const _DocumentFormDialog({this.document});

  @override
  State<_DocumentFormDialog> createState() => _DocumentFormDialogState();
}

class _DocumentFormDialogState extends State<_DocumentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  String? _categoryId;
  late DateTime _issueDate;
  DateTime? _expiryDate;
  late bool _noExpiry;

  /// Already uploaded files (edit mode); removing one deletes it on save.
  late List<DocumentFile> _files;

  /// Files picked in this form, uploaded when the user saves.
  final List<PendingFile> _newFiles = [];
  bool _picking = false;
  bool _dragging = false;

  bool get _isEdit => widget.document != null;

  @override
  void initState() {
    super.initState();
    final doc = widget.document;
    final categories = context.read<CategoriesBloc>().state.categories;
    _titleController = TextEditingController(text: doc?.name ?? '');
    _categoryId = doc != null
        ? doc.categoryId
        : (categories.isEmpty ? null : categories.first.id);
    final today = DateFormatter.dateOnly(DateTime.now());
    _issueDate = doc?.issueDate ?? today;
    _expiryDate =
        doc?.expiryDate ??
        (doc == null ? DateTime(today.year + 5, today.month, today.day) : null);
    _noExpiry = doc != null && doc.expiryDate == null;
    _files = List.of(doc?.files ?? const []);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  /// Opens the system file picker (FR 4.1.16, "Add files").
  Future<void> _pickFiles(FormFieldState<Object?> field) async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await FilePicker.pickFiles(
        dialogTitle: 'Attach electronic copies',
        type: FileType.custom,
        allowedExtensions: AttachmentRules.allowedExtensions,
      );
      await _addFiles(field, [
        for (final file in picked)
          (name: file.name, length: file.length, read: file.readAsBytes),
      ]);
    } catch (_) {
      if (mounted) showErrorSnackBar(context, 'Could not open the files.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// Files dropped onto the upload zone (FR 4.1.16, drag and drop).
  Future<void> _dropFiles(
    FormFieldState<Object?> field,
    DropDoneDetails details,
  ) async {
    setState(() => _dragging = false);
    try {
      await _addFiles(field, [
        for (final file in details.files)
          (
            name: file.name,
            length: () async => await file.length(),
            read: file.readAsBytes,
          ),
      ]);
    } catch (_) {
      if (mounted) showErrorSnackBar(context, 'Could not read the files.');
    }
  }

  /// Accepts PDF/JPG/PNG up to 10 MB each and explains why other files
  /// were rejected.
  Future<void> _addFiles(
    FormFieldState<Object?> field,
    List<
      ({
        String name,
        Future<int?> Function() length,
        Future<Uint8List> Function() read,
      })
    >
    files,
  ) async {
    final rejected = <String>[];
    for (final file in files) {
      final error = AttachmentRules.validate(
        file.name,
        await file.length() ?? 0,
      );
      if (error != null) {
        rejected.add(error);
        continue;
      }
      final bytes = await file.read();
      final sizeError = AttachmentRules.validate(file.name, bytes.length);
      if (sizeError != null) {
        rejected.add(sizeError);
        continue;
      }
      _newFiles.add(
        PendingFile(
          name: file.name,
          bytes: bytes,
          mimeType: AttachmentRules.mimeTypeFor(file.name)!,
        ),
      );
    }
    if (!mounted) return;
    setState(() {});
    field.didChange(null);
    if (rejected.isNotEmpty) showErrorSnackBar(context, rejected.join('\n'));
  }

  bool get _hasFiles => _files.isNotEmpty || _newFiles.isNotEmpty;

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final draft = DocumentDraft(
      name: _titleController.text,
      categoryId: _categoryId,
      issueDate: _issueDate,
      expiryDate: _noExpiry ? null : _expiryDate,
      files: List.unmodifiable(_files),
      newFiles: List.unmodifiable(_newFiles),
    );
    final bloc = context.read<DocumentEditorBloc>();
    bloc.add(
      _isEdit
          ? DocumentUpdateRequested(original: widget.document!, draft: draft)
          : DocumentCreateRequested(draft),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DocumentEditorBloc, DocumentEditorState>(
      listener: (context, state) {
        if (state is DocumentEditorSuccess) {
          Navigator.of(context).pop();
          showSuccessSnackBar(
            context,
            state.created
                ? '“${state.document.name}” added'
                : 'Changes to “${state.document.name}” saved',
          );
        } else if (state is DocumentEditorFailure) {
          showErrorSnackBar(context, state.message);
        }
      },
      builder: (context, state) {
        final saving = state is DocumentEditorSaving;
        final progress = state is DocumentEditorSaving && state.isUploading
            ? 'Uploading ${state.uploaded + 1} of ${state.total}…'
            : null;
        return Dialog(
          backgroundColor: AppColors.surface,
          insetPadding: const EdgeInsets.all(24),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: AppColors.border),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720, maxHeight: 820),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeader(),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(26, 24, 26, 8),
                    child: _buildForm(),
                  ),
                ),
                _buildActions(saving, progress),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 18, 12, 18),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              _isEdit ? Icons.edit_outlined : Icons.description_outlined,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'DOCUMENT LIBRARY',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _isEdit ? 'Edit document' : 'Add a new document',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, color: AppColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    final categories = context.watch<CategoriesBloc>().state.categories;
    final categoryOptions = <(String?, String)>[
      for (final category in categories) (category.id, category.name),
      if (_isEdit) (null, kNoCategoryLabel),
    ];

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _isEdit
                ? 'Update the saved information and files for this document.'
                : 'Add the information below to keep your records organized.',
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
          const SizedBox(height: 22),
          AppTextField(
            label: 'Document title',
            hintText: 'e.g. National Passport',
            controller: _titleController,
            validator: Validators.required('Please enter a document title'),
          ),
          const SizedBox(height: 19),
          _FieldLabel('Category'),
          DropdownButtonFormField<String?>(
            initialValue: _categoryId,
            items: [
              for (final (id, name) in categoryOptions)
                DropdownMenuItem(value: id, child: Text(name)),
            ],
            onChanged: (value) => setState(() => _categoryId = value),
            validator: (value) =>
                value == null && !_isEdit ? 'Please choose a category' : null,
            style: const TextStyle(fontSize: 13, color: AppColors.ink),
            decoration: _inputDecoration(),
          ),
          const SizedBox(height: 19),
          LayoutBuilder(
            builder: (context, constraints) {
              final issue = _DateField(
                label: 'Issue date',
                value: _issueDate,
                onChanged: (date) => setState(() => _issueDate = date!),
                validator: (value) =>
                    value == null ? 'Please choose the issue date' : null,
              );
              final expiry = _DateField(
                label: 'Expiry date',
                value: _noExpiry ? null : _expiryDate,
                enabled: !_noExpiry,
                trailing: _NoExpiryCheckbox(
                  value: _noExpiry,
                  onChanged: (value) => setState(() => _noExpiry = value),
                ),
                onChanged: (date) => setState(() => _expiryDate = date),
                validator: (value) {
                  if (_noExpiry) return null;
                  if (value == null) return 'Choose a date or tick “No expiry”';
                  if (value.isBefore(_issueDate)) {
                    return 'Expiry must be after the issue date';
                  }
                  return null;
                },
              );
              if (constraints.maxWidth < 480) {
                return Column(
                  children: [issue, const SizedBox(height: 19), expiry],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: issue),
                  const SizedBox(width: 17),
                  Expanded(child: expiry),
                ],
              );
            },
          ),
          const SizedBox(height: 19),
          FormField<Object?>(
            // Re-validated on every build so the list is always current.
            validator: (_) =>
                _hasFiles ? null : 'Add at least one file before saving.',
            builder: (field) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropTarget(
                  onDragEntered: (_) => setState(() => _dragging = true),
                  onDragExited: (_) => setState(() => _dragging = false),
                  onDragDone: (details) => _dropFiles(field, details),
                  child: _UploadZone(
                    hasError: field.hasError,
                    isBusy: _picking,
                    isDragging: _dragging,
                    onAddFiles: () => _pickFiles(field),
                  ),
                ),
                for (final file in _files)
                  _AttachedFileRow(
                    file: file,
                    onRemove: () {
                      setState(() => _files.remove(file));
                      field.didChange(null);
                    },
                  ),
                for (final pending in _newFiles)
                  _AttachedFileRow(
                    file: DocumentFile(
                      id: 'pending',
                      name: pending.name,
                      sizeBytes: pending.sizeBytes,
                      mimeType: pending.mimeType,
                    ),
                    note: 'uploads on save',
                    onRemove: () {
                      setState(() => _newFiles.remove(pending));
                      field.didChange(null);
                    },
                  ),
                if (field.hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      field.errorText!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildActions(bool saving, String? progress) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (progress != null) ...[
            Flexible(
              child: Text(
                progress,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
            const SizedBox(width: 14),
          ],
          AppButton(
            text: 'Cancel',
            variant: AppButtonVariant.secondary,
            fullWidth: false,
            onPressed: saving ? null : () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 10),
          AppButton(
            text: _isEdit ? 'Save changes' : 'Save Document',
            icon: Icons.description_outlined,
            fullWidth: false,
            isLoading: saving,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

InputDecoration _inputDecoration() => InputDecoration(
  isDense: true,
  filled: true,
  fillColor: AppColors.surface,
  contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(11),
    borderSide: const BorderSide(color: AppColors.border),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(11),
    borderSide: const BorderSide(color: AppColors.primary),
  ),
  errorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(11),
    borderSide: const BorderSide(color: AppColors.danger),
  ),
  focusedErrorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(11),
    borderSide: const BorderSide(color: AppColors.danger),
  ),
);

class _FieldLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const _FieldLabel(this.text, {this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _NoExpiryCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _NoExpiryCheckbox({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Checkbox(
              value: value,
              activeColor: AppColors.primary,
              onChanged: (checked) => onChanged(checked ?? false),
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'No expiry',
            style: TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

/// Date input opening Material's date picker; validated as a form field.
class _DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final bool enabled;
  final Widget? trailing;
  final ValueChanged<DateTime?> onChanged;
  final FormFieldValidator<DateTime> validator;

  const _DateField({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.validator,
    this.enabled = true,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return FormField<DateTime>(
      // Key on the value so the field resets when the parent changes it.
      key: ValueKey('$label-$value-$enabled'),
      initialValue: value,
      validator: validator,
      builder: (field) {
        Future<void> pick() async {
          final now = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: field.value ?? now,
            firstDate: DateTime(1900),
            lastDate: DateTime(now.year + 50),
          );
          if (picked != null) {
            field.didChange(picked);
            onChanged(picked);
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FieldLabel(label, trailing: trailing),
            InkWell(
              onTap: enabled ? pick : null,
              borderRadius: BorderRadius.circular(11),
              child: InputDecorator(
                isEmpty: field.value == null,
                decoration: _inputDecoration().copyWith(
                  enabled: enabled,
                  fillColor: enabled
                      ? AppColors.surface
                      : const Color(0xFFEEF1EF),
                  errorText: field.errorText,
                  hintText: enabled ? 'Select date' : '—',
                  suffixIcon: const Icon(
                    Icons.calendar_today_outlined,
                    size: 17,
                    color: AppColors.muted,
                  ),
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(11),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
                child: Text(
                  field.value == null ? '' : DateFormatter.short(field.value!),
                  style: TextStyle(
                    fontSize: 13,
                    color: enabled ? AppColors.ink : AppColors.muted,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _UploadZone extends StatelessWidget {
  final bool hasError;
  final bool isBusy;
  final bool isDragging;
  final VoidCallback onAddFiles;

  const _UploadZone({
    required this.hasError,
    required this.isBusy,
    required this.isDragging,
    required this.onAddFiles,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isBusy ? null : onAddFiles,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        height: 150,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isDragging
              ? AppColors.primarySoft
              : (hasError ? const Color(0xFFFFFAFA) : const Color(0xFFF5FAF7)),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: hasError && !isDragging
                ? AppColors.danger
                : AppColors.primary,
            width: isDragging ? 2.5 : 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.upload_outlined,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Drag and drop files here or ',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Add files',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'PDF, JPG or PNG. Maximum 10 MB per file.',
              style: TextStyle(fontSize: 10, color: Color(0xFF8B948F)),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachedFileRow extends StatelessWidget {
  final DocumentFile file;
  final String? note;
  final VoidCallback onRemove;

  const _AttachedFileRow({
    required this.file,
    required this.onRemove,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.mintSoft,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              file.mimeType.startsWith('image/')
                  ? Icons.image_outlined
                  : Icons.description_outlined,
              size: 18,
              color: AppColors.mint,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [file.typeLabel, file.sizeLabel, ?note].join(' · '),
                  style: const TextStyle(fontSize: 9, color: AppColors.muted),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove ${file.name}',
            onPressed: onRemove,
            icon: const Icon(
              Icons.delete_outline,
              size: 18,
              color: AppColors.danger,
            ),
          ),
        ],
      ),
    );
  }
}
