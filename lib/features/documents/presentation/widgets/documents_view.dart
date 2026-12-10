import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/storage/app_preferences.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/page_header.dart';
import '../../../categories/bloc/categories_bloc.dart';
import '../../bloc/documents_bloc.dart';
import '../../data/models/document_item.dart';
import 'document_form_dialog.dart';
import 'document_preview_dialog.dart';
import 'document_visuals.dart';

/// Document library: search, category chips, sortable paged list
/// (FR 4.1.9–4.1.11).
///
/// With [fillHeight] the view takes the height it is given: the page header,
/// toolbar and column headers stay in place and only the rows scroll, so
/// switching filters does not shift the page.
class DocumentsView extends StatefulWidget {
  final bool fillHeight;

  const DocumentsView({super.key, this.fillHeight = false});

  @override
  State<DocumentsView> createState() => _DocumentsViewState();
}

class _DocumentsViewState extends State<DocumentsView> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: context.read<DocumentsBloc>().state.query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final table = BlocBuilder<DocumentsBloc, DocumentsState>(
      builder: (context, state) {
        if (state.status == DocumentsStatus.loading) {
          return const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return _DocumentTable(state: state, fillHeight: widget.fillHeight);
      },
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader.text(
          eyebrow: 'Document library',
          title: 'My Documents',
          action: AppButton(
            text: 'Add Document',
            icon: Icons.add,
            fullWidth: false,
            onPressed: () => showDocumentForm(context),
          ),
        ),
        _Toolbar(searchController: _searchController),
        const SizedBox(height: 18),
        // Loose fit: a short list keeps the panel compact, a long one
        // scrolls inside it.
        widget.fillHeight ? Flexible(child: table) : table,
      ],
    );
  }
}

class _Toolbar extends StatelessWidget {
  final TextEditingController searchController;

  const _Toolbar({required this.searchController});

  @override
  Widget build(BuildContext context) {
    final documentsState = context.watch<DocumentsBloc>().state;
    final categories = context.watch<CategoriesBloc>().state.categories;
    final hasUncategorized =
        documentsState.documents.any((d) => d.categoryId == null) ||
        documentsState.filter == kFilterNoCategory;

    final filters = <(String, String)>[
      (kFilterAll, 'All'),
      for (final category in categories) (category.id, category.name),
      if (hasUncategorized) (kFilterNoCategory, kNoCategoryLabel),
    ];

    final search = SizedBox(
      width: 340,
      height: 44,
      child: TextField(
        controller: searchController,
        onChanged: (value) =>
            context.read<DocumentsBloc>().add(DocumentsSearchChanged(value)),
        style: const TextStyle(fontSize: 12),
        decoration: InputDecoration(
          hintText: 'Search documents...',
          prefixIcon: const Icon(
            Icons.search,
            size: 19,
            color: AppColors.muted,
          ),
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: EdgeInsets.zero,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary),
          ),
        ),
      ),
    );

    final chips = Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final (value, label) in filters)
          _FilterChip(
            label: label,
            selected: documentsState.filter == value,
            onTap: () => context.read<DocumentsBloc>().add(
              DocumentsFilterChanged(value),
            ),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 900) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [search, const SizedBox(height: 12), chips],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            search,
            const SizedBox(width: 20),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: chips),
            ),
          ],
        );
      },
    );
  }
}

/// Category chip with the design's hover state (`.chip:hover`).
class _FilterChip extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_FilterChip> createState() => _FilterChipState();
}

class _FilterChipState extends State<_FilterChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        // No `alignment` here: an aligned Container expands to the full width.
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primarySoft
                : (_hovered ? AppColors.surfaceAlt : AppColors.surface),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? const Color(0xFFB9DDCC)
                  : (_hovered ? const Color(0xFFB8C3BC) : AppColors.border),
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.primary : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _DocumentTable extends StatelessWidget {
  final DocumentsState state;
  final bool fillHeight;

  const _DocumentTable({required this.state, required this.fillHeight});

  @override
  Widget build(BuildContext context) {
    final visible = state.visible;
    final categories = context.watch<CategoriesBloc>().state;

    return AppPanel(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          final rows = ListView.builder(
            // New key per filter/sort/page, so the list starts at the top.
            key: ValueKey(
              '${state.filter}|${state.sortField}|${state.ascending}|'
              '${state.page}|${state.query}',
            ),
            shrinkWrap: true,
            physics: fillHeight ? null : const NeverScrollableScrollPhysics(),
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final doc = visible[index];
              final category = categories.byId(doc.categoryId);
              return _DocumentRow(
                document: doc,
                wide: isWide,
                icon: DocumentIconTile(category: category),
                tag: DocumentCategoryTag(category: category),
                onTap: () => showDocumentPreview(context, doc.id),
              );
            },
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                _TableHeader(state: state)
              else
                _SortBar(state: state),
              if (visible.isEmpty)
                const _EmptyState()
              else if (fillHeight)
                // Lazily built rows; one page (8 rows) at a time.
                Flexible(child: rows)
              else
                rows,
              _TableFooter(state: state),
            ],
          );
        },
      ),
    );
  }
}

const _columnWidths = (category: 160.0, expiry: 150.0, updated: 140.0);

class _TableHeader extends StatelessWidget {
  final DocumentsState state;

  const _TableHeader({required this.state});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      color: const Color(0xFFFAFBFA),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _SortButton(
              label: 'Document',
              field: DocumentSortField.name,
              state: state,
            ),
          ),
          SizedBox(
            width: _columnWidths.category,
            child: const Text('CATEGORY', style: _headerStyle),
          ),
          SizedBox(
            width: _columnWidths.expiry,
            child: _SortButton(
              label: 'Expiry date',
              field: DocumentSortField.expiry,
              state: state,
            ),
          ),
          SizedBox(
            width: _columnWidths.updated,
            child: _SortButton(
              label: 'Last updated',
              field: DocumentSortField.updated,
              state: state,
            ),
          ),
        ],
      ),
    );
  }
}

const _headerStyle = TextStyle(
  fontSize: 10,
  fontWeight: FontWeight.w800,
  letterSpacing: 0.7,
  color: AppColors.muted,
);

class _SortButton extends StatelessWidget {
  final String label;
  final DocumentSortField field;
  final DocumentsState state;

  const _SortButton({
    required this.label,
    required this.field,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final active = state.sortField == field;
    final color = active ? AppColors.primary : AppColors.muted;
    // Not wrapped in Align: inside the narrow Wrap that would take full width.
    return InkWell(
      onTap: () =>
          context.read<DocumentsBloc>().add(DocumentsSortChanged(field)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label.toUpperCase(), style: _headerStyle.copyWith(color: color)),
          const SizedBox(width: 4),
          Icon(
            !active
                ? Icons.unfold_more
                : state.ascending
                ? Icons.arrow_upward
                : Icons.arrow_downward,
            size: 13,
            color: color,
          ),
        ],
      ),
    );
  }
}

/// Compact sort selector for narrow screens.
class _SortBar extends StatelessWidget {
  final DocumentsState state;

  const _SortBar({required this.state});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFFAFBFA),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Wrap(
        spacing: 16,
        children: [
          _SortButton(
            label: 'Name',
            field: DocumentSortField.name,
            state: state,
          ),
          _SortButton(
            label: 'Expiry',
            field: DocumentSortField.expiry,
            state: state,
          ),
          _SortButton(
            label: 'Updated',
            field: DocumentSortField.updated,
            state: state,
          ),
        ],
      ),
    );
  }
}

class _DocumentRow extends StatelessWidget {
  final DocumentItem document;
  final bool wide;
  final Widget icon;
  final Widget tag;
  final VoidCallback onTap;

  const _DocumentRow({
    required this.document,
    required this.wide,
    required this.icon,
    required this.tag,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = Text(
      document.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
    );

    return InkWell(
      onTap: onTap,
      hoverColor: AppColors.surfaceAlt,
      child: Container(
        constraints: const BoxConstraints(minHeight: 73),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFEDF0EE))),
        ),
        child: wide
            ? Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        icon,
                        const SizedBox(width: 13),
                        Expanded(child: name),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: _columnWidths.category,
                    child: Align(alignment: Alignment.centerLeft, child: tag),
                  ),
                  SizedBox(
                    width: _columnWidths.expiry,
                    child: ExpiryText(document: document),
                  ),
                  SizedBox(
                    width: _columnWidths.updated,
                    child: Text(
                      DateFormatter.relative(document.updatedAt),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  icon,
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        name,
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            tag,
                            ExpiryText(document: document),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    // Scrollable: in the fixed-height library the list area can be shorter
    // than this message (it overflowed by ~94 px on an empty list).
    return const SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search, size: 28, color: AppColors.muted),
          SizedBox(height: 9),
          Text(
            'No documents found',
            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
          ),
          SizedBox(height: 4),
          Text(
            'Try a different search or category.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _TableFooter extends StatelessWidget {
  final DocumentsState state;

  const _TableFooter({required this.state});

  /// "Showing 1–8 of 11 documents" — counts the filtered list, not all
  /// documents (the prototype mixed the two up when a filter was active).
  static String _showingLabel(DocumentsState state, int page) {
    final total = state.filtered.length;
    if (total == 0) return 'No documents to show';
    final start = page * DocumentsState.pageSize + 1;
    final end = start + state.visible.length - 1;
    return 'Showing $start–$end of $total documents';
  }

  @override
  Widget build(BuildContext context) {
    final page = state.page.clamp(0, state.pageCount - 1);
    void go(int target) =>
        context.read<DocumentsBloc>().add(DocumentsPageChanged(target));

    return Container(
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        children: [
          Text(
            _showingLabel(state, page),
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PageButton(
                label: 'Previous',
                onTap: page > 0 ? () => go(page - 1) : null,
              ),
              for (var i = 0; i < state.pageCount; i++)
                _PageButton(
                  label: '${i + 1}',
                  active: i == page,
                  onTap: () => go(i),
                ),
              _PageButton(
                label: 'Next',
                onTap: page < state.pageCount - 1 ? () => go(page + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback? onTap;

  const _PageButton({required this.label, this.active = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Padding(
      padding: const EdgeInsets.only(left: 5),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: active ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: active
                  ? Colors.white
                  : enabled
                  ? AppColors.ink
                  : AppColors.muted.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }
}
