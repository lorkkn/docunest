import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tones.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/page_header.dart';
import '../../../../core/widgets/tone_icon_tile.dart';
import '../../../documents/bloc/documents_bloc.dart';
import '../../bloc/categories_bloc.dart';
import '../../data/models/category_item.dart';
import 'category_dialog.dart';

/// Category cards with document counters (FR 4.1.18–4.1.21).
class CategoriesView extends StatelessWidget {
  /// Opens the library filtered by the tapped category.
  final ValueChanged<String> onOpenCategory;
  final VoidCallback onViewAll;

  const CategoriesView({
    super.key,
    required this.onOpenCategory,
    required this.onViewAll,
  });

  Future<void> _add(BuildContext context) async {
    final bloc = context.read<CategoriesBloc>();
    final input = await showCategoryDialog(context);
    if (input == null) return;
    bloc.add(CategoryAdded(name: input.name, iconKey: input.iconKey));
  }

  Future<void> _edit(BuildContext context, CategoryItem category) async {
    final bloc = context.read<CategoriesBloc>();
    final input = await showCategoryDialog(context, category: category);
    if (input == null) return;
    bloc.add(
      CategoryUpdated(
        category: category,
        name: input.name,
        iconKey: input.iconKey,
      ),
    );
  }

  Future<void> _delete(BuildContext context, CategoryItem category) async {
    final bloc = context.read<CategoriesBloc>();
    final confirmed = await showDeleteConfirmation(
      context,
      title: 'Delete this category?',
      message:
          'Documents in “${category.name}” will be moved to '
          '“No category”. This action cannot be undone.',
    );
    if (confirmed) bloc.add(CategoryDeleted(category.id));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<CategoriesBloc>().state;
    final documents = context.watch<DocumentsBloc>().state.documents;
    final counts = <String, int>{};
    for (final doc in documents) {
      final id = doc.categoryId;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader.text(
          eyebrow: 'Document library',
          title: 'Categories',
          action: AppButton(
            text: 'Add Category',
            icon: Icons.add,
            fullWidth: false,
            onPressed: () => _add(context),
          ),
        ),
        Container(
          padding: const EdgeInsets.only(bottom: 18),
          margin: const EdgeInsets.only(bottom: 20),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${state.categories.length} categories',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Organize and quickly find your important documents.',
                      style: TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onViewAll,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward, size: 15),
                label: const Text('View all documents'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (state.status == CategoriesStatus.loading)
          const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 900
                  ? 3
                  : constraints.maxWidth >= 560
                  ? 2
                  : 1;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 18,
                  mainAxisSpacing: 18,
                  mainAxisExtent: 220,
                ),
                itemCount: state.categories.length,
                itemBuilder: (context, index) {
                  final category = state.categories[index];
                  return _CategoryCard(
                    category: category,
                    count: counts[category.id] ?? 0,
                    onOpen: () => onOpenCategory(category.id),
                    onEdit: () => _edit(context, category),
                    onDelete: () => _delete(context, category),
                  );
                },
              );
            },
          ),
      ],
    );
  }
}

class _CategoryCard extends StatefulWidget {
  final CategoryItem category;
  final int count;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _CategoryCard({
    required this.category,
    required this.count,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_CategoryCard> createState() => _CategoryCardState();
}

class _CategoryCardState extends State<_CategoryCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        transform: Matrix4.translationValues(0, _hovered ? -2 : 0, 0),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(
            color: _hovered ? const Color(0xFFBDCBC3) : AppColors.border,
          ),
          boxShadow: _hovered
              ? const [
                  BoxShadow(
                    color: Color.fromRGBO(20, 35, 26, 0.07),
                    blurRadius: 28,
                    offset: Offset(0, 12),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onOpen,
            borderRadius: BorderRadius.circular(19),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ToneIconTile(
                        icon: AppIcons.categoryIcon(category.iconKey),
                        tone: AppTone.fromKey(category.toneKey),
                        size: 52,
                        iconSize: 25,
                        circle: true,
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Edit ${category.name}',
                        onPressed: widget.onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        color: AppColors.muted,
                      ),
                      IconButton(
                        tooltip: 'Delete ${category.name}',
                        onPressed: widget.onDelete,
                        icon: const Icon(Icons.delete_outline, size: 17),
                        color: AppColors.muted,
                        hoverColor: AppColors.dangerSoft,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    category.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.6,
                      color: AppColors.muted,
                    ),
                  ),
                  const Spacer(),
                  const Divider(color: AppColors.border, height: 1),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        '${widget.count} ${widget.count == 1 ? 'document' : 'documents'}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.arrow_forward,
                        size: 17,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
