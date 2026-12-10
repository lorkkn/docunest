import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/storage/file_storage_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/file_saver.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/snackbars.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../categories/bloc/categories_bloc.dart';
import '../../../categories/data/models/category_item.dart';
import '../../bloc/documents_bloc.dart';
import '../../bloc/file_download_bloc.dart';
import '../../data/models/document_item.dart';
import 'dialog_scope.dart';
import 'document_form_dialog.dart';
import 'document_visuals.dart';

/// Opens the document preview (FR 4.1.13) with Delete / Download / Edit.
Future<void> showDocumentPreview(BuildContext context, String documentId) {
  return showDialog<void>(
    context: context,
    builder: (_) => withDocumentScope(
      context,
      BlocProvider(
        create: (scope) => FileDownloadBloc(
          fileStorage: scope.read<FileStorageRepository>(),
          saver: scope.read<FileSaver>(),
        ),
        child: _DocumentPreviewDialog(
          documentId: documentId,
          sourceContext: context,
        ),
      ),
    ),
  );
}

class _DocumentPreviewDialog extends StatelessWidget {
  final String documentId;

  /// Context of the page that opened the preview; used to open the edit form.
  final BuildContext sourceContext;

  const _DocumentPreviewDialog({
    required this.documentId,
    required this.sourceContext,
  });

  Future<void> _onDelete(BuildContext context, DocumentItem document) async {
    final confirmed = await showDeleteConfirmation(
      context,
      title: 'Delete this document?',
      message:
          'This will permanently delete “${document.name}” and its '
          'attached files. This action cannot be undone.',
    );
    if (!confirmed || !context.mounted) return;
    context.read<DocumentsBloc>().add(DocumentDeleteRequested(document.id));
    Navigator.of(context).pop();
    showSuccessSnackBar(context, '“${document.name}” deleted');
  }

  void _onEdit(BuildContext context, DocumentItem document) {
    Navigator.of(context).pop();
    showDocumentForm(sourceContext, document: document);
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilds when the document changes (e.g. after editing).
    final document = context.select<DocumentsBloc, DocumentItem?>(
      (bloc) =>
          bloc.state.documents.where((doc) => doc.id == documentId).firstOrNull,
    );
    if (document == null) return const SizedBox.shrink();
    final category = context.watch<CategoriesBloc>().state.byId(
      document.categoryId,
    );

    return BlocListener<FileDownloadBloc, FileDownloadState>(
      listener: (context, state) => switch (state) {
        FileDownloadSuccess(:final file) => showSuccessSnackBar(
          context,
          '“${file.name}” saved',
        ),
        FileDownloadFailure(:final message) => showErrorSnackBar(
          context,
          message,
        ),
        _ => null,
      },
      child: Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppColors.border),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980, maxHeight: 760),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            // Stretch so the footer Wrap can push Delete left and actions right.
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(document: document, category: category),
              Flexible(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final details = _Details(
                      document: document,
                      category: category,
                    );
                    final pages = _PagesPane(document: document);
                    if (constraints.maxWidth < 720) {
                      return SingleChildScrollView(
                        child: Column(children: [pages, details]),
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 3,
                          child: SingleChildScrollView(child: pages),
                        ),
                        Expanded(
                          flex: 2,
                          child: SingleChildScrollView(child: details),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 8,
                  children: [
                    AppButton(
                      text: 'Delete',
                      icon: Icons.delete_outline,
                      variant: AppButtonVariant.text,
                      fullWidth: false,
                      onPressed: () => _onDelete(context, document),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _DownloadButton(files: document.files),
                        const SizedBox(width: 9),
                        AppButton(
                          text: 'Edit document',
                          icon: Icons.edit_outlined,
                          fullWidth: false,
                          onPressed: () => _onEdit(context, document),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Download (FR 4.1.17): saves the only file at once, or lets the user
/// choose one when the document has several.
class _DownloadButton extends StatefulWidget {
  final List<DocumentFile> files;

  const _DownloadButton({required this.files});

  @override
  State<_DownloadButton> createState() => _DownloadButtonState();
}

class _DownloadButtonState extends State<_DownloadButton> {
  final _menu = MenuController();

  void _download(DocumentFile file) =>
      context.read<FileDownloadBloc>().add(FileDownloadRequested(file));

  @override
  Widget build(BuildContext context) {
    final files = widget.files;
    final busy = context.select<FileDownloadBloc, bool>(
      (bloc) => bloc.state is FileDownloadInProgress,
    );
    return MenuAnchor(
      controller: _menu,
      menuChildren: [
        for (final file in files)
          MenuItemButton(
            leadingIcon: Icon(
              file.isImage
                  ? Icons.image_outlined
                  : Icons.picture_as_pdf_outlined,
              size: 18,
            ),
            onPressed: () => _download(file),
            child: Text(file.name, style: const TextStyle(fontSize: 12)),
          ),
      ],
      child: AppButton(
        text: 'Download',
        icon: Icons.download_outlined,
        variant: AppButtonVariant.secondary,
        fullWidth: false,
        isLoading: busy,
        onPressed: files.isEmpty
            ? null
            : () {
                if (files.length == 1) {
                  _download(files.single);
                } else if (_menu.isOpen) {
                  _menu.close();
                } else {
                  _menu.open();
                }
              },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final DocumentItem document;
  final CategoryItem? category;

  const _Header({required this.document, required this.category});

  @override
  Widget build(BuildContext context) {
    final count = document.files.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 18, 12, 18),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          DocumentIconTile(category: category, size: 44),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count ${count == 1 ? 'FILE' : 'FILES'}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  document.name,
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
}

/// The attached electronic copies, page by page (FR 4.1.13): images and
/// PDF pages are loaded from cloud storage; old entries without a stored
/// copy show a page placeholder.
class _PagesPane extends StatelessWidget {
  final DocumentItem document;

  const _PagesPane({required this.document});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFDFE5E1),
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          for (var i = 0; i < document.files.length; i++) ...[
            if (i > 0) const SizedBox(height: 24),
            _FilePages(document: document, file: document.files[i]),
          ],
          if (document.files.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Text(
                'No files attached',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// All pages of one attached file.
class _FilePages extends StatelessWidget {
  /// Longer PDFs show the first pages; the rest is available via Download.
  static const maxPdfPages = 20;

  final DocumentItem document;
  final DocumentFile file;

  const _FilePages({required this.document, required this.file});

  bool get _isPdf => file.mimeType == 'application/pdf';

  @override
  Widget build(BuildContext context) {
    final url = file.url;
    if (url != null && file.isImage) {
      return _PageCard(
        file: file,
        pageNumber: 1,
        child: Image.network(
          url,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : const _PageLoading(),
          errorBuilder: (context, _, _) =>
              const _PageMessage('Could not load the image'),
        ),
      );
    }
    if (url != null && _isPdf) {
      return PdfDocumentViewBuilder.uri(
        Uri.parse(url),
        loadingBuilder: (_) =>
            _PageCard(file: file, pageNumber: 1, child: const _PageLoading()),
        errorBuilder: (context, _, _) => _PageCard(
          file: file,
          pageNumber: 1,
          child: const _PageMessage('Could not open the PDF'),
        ),
        builder: (context, pdf) {
          if (pdf == null) {
            return _PageCard(
              file: file,
              pageNumber: 1,
              child: const _PageLoading(),
            );
          }
          final pages = pdf.pages;
          final shown = pages.length.clamp(0, maxPdfPages);
          return Column(
            children: [
              for (var i = 0; i < shown; i++) ...[
                if (i > 0) const SizedBox(height: 18),
                _PageCard(
                  file: file,
                  pageNumber: i + 1,
                  pageCount: pages.length,
                  aspectRatio: pages[i].width / pages[i].height,
                  child: PdfPageView(
                    document: pdf,
                    pageNumber: i + 1,
                    backgroundColor: Colors.white,
                  ),
                ),
              ],
              if (pages.length > shown)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    '+${pages.length - shown} more pages — download the file '
                    'to see all of them',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ),
            ],
          );
        },
      );
    }
    return _PageCard(
      file: file,
      pageNumber: 1,
      child: _PagePlaceholder(document: document, file: file),
    );
  }
}

/// A white "sheet" with the page and a footer: page number, file name and
/// a download button.
class _PageCard extends StatelessWidget {
  final DocumentFile file;
  final int pageNumber;
  final int? pageCount;
  final double aspectRatio;
  final Widget child;

  const _PageCard({
    required this.file,
    required this.pageNumber,
    required this.child,
    this.pageCount,
    this.aspectRatio = 3 / 4,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(7),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(24, 40, 30, 0.14),
              blurRadius: 34,
              offset: Offset(0, 14),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            AspectRatio(aspectRatio: aspectRatio, child: child),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFE7EBE8))),
              ),
              child: Row(
                children: [
                  Text(
                    pageCount == null
                        ? 'PAGE $pageNumber'
                        : 'PAGE $pageNumber OF $pageCount',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF26302A),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Text(
                      file.name,
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9,
                        color: Color(0xFF59635D),
                      ),
                    ),
                  ),
                  // One download button per file, under its first page.
                  if (file.isStored && pageNumber == 1) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Download ${file.name}',
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      onPressed: () => context.read<FileDownloadBloc>().add(
                        FileDownloadRequested(file),
                      ),
                      icon: const Icon(
                        Icons.download_outlined,
                        color: Color(0xFF59635D),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageLoading extends StatelessWidget {
  const _PageLoading();

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator(strokeWidth: 2));
}

class _PageMessage extends StatelessWidget {
  final String text;

  const _PageMessage(this.text);

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      text,
      style: const TextStyle(fontSize: 11, color: AppColors.muted),
    ),
  );
}

/// Drawn "sheet" for entries that have no stored copy.
class _PagePlaceholder extends StatelessWidget {
  final DocumentItem document;
  final DocumentFile file;

  const _PagePlaceholder({required this.document, required this.file});

  @override
  Widget build(BuildContext context) {
    Widget line(double widthFactor, {double height = 7}) =>
        FractionallySizedBox(
          widthFactor: widthFactor,
          alignment: Alignment.centerLeft,
          child: Container(
            height: height,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFE6E3DA),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        );

    return Container(
      color: const Color(0xFFFDFCF8),
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            document.name.toUpperCase(),
            style: const TextStyle(
              fontFamily: 'serif',
              fontSize: 16,
              letterSpacing: 2,
              color: Color(0xFF172F4D),
            ),
          ),
          const SizedBox(height: 18),
          line(1, height: 2),
          const SizedBox(height: 14),
          line(0.6),
          line(0.85),
          line(0.7),
          const Spacer(),
          Center(
            child: Icon(
              file.isImage
                  ? Icons.image_outlined
                  : Icons.picture_as_pdf_outlined,
              size: 56,
              color: const Color(0xFFB79B5C),
            ),
          ),
          const Spacer(),
          line(0.9),
          line(0.75),
          line(0.4),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  final DocumentItem document;
  final CategoryItem? category;

  const _Details({required this.document, required this.category});

  @override
  Widget build(BuildContext context) {
    final rows = <(String, Widget)>[
      (
        'Category',
        Align(
          alignment: Alignment.centerLeft,
          child: DocumentCategoryTag(category: category),
        ),
      ),
      ('Issue date', _value(DateFormatter.short(document.issueDate))),
      ('Expiry date', ExpiryText(document: document)),
      ('Last updated', _value(DateFormatter.relative(document.updatedAt))),
      ('Filename', _value(document.primaryFileName)),
      (
        'Files',
        _value(
          // Prototype said "pages" here and "files" in the header; use one term.
          '${document.files.length} ${document.files.length == 1 ? 'file' : 'files'}',
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 34, 30, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'DOCUMENT DETAILS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'File information',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Review this document’s details or manage the saved record.',
            style: TextStyle(fontSize: 11, height: 1.6, color: AppColors.muted),
          ),
          const SizedBox(height: 27),
          for (final (label, value) in rows)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 95,
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: value),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static Widget _value(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
    ),
  );
}
