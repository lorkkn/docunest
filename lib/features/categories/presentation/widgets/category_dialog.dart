import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tones.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../data/models/category_item.dart';

/// Result of the add/edit category dialog.
typedef CategoryInput = ({String name, String iconKey});

/// Shows the "Add category" (no [category]) or "Edit category" dialog
/// (FR 4.1.19, 4.1.20). Returns null when cancelled.
Future<CategoryInput?> showCategoryDialog(
  BuildContext context, {
  CategoryItem? category,
}) {
  return showDialog<CategoryInput>(
    context: context,
    builder: (_) => _CategoryDialog(category: category),
  );
}

class _CategoryDialog extends StatefulWidget {
  final CategoryItem? category;

  const _CategoryDialog({this.category});

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late String _iconKey;

  bool get _isEdit => widget.category != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.category?.name ?? '');
    _iconKey = widget.category?.iconKey ?? 'folder';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context)
        .pop((name: _nameController.text.trim(), iconKey: _iconKey));
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      icon: _isEdit ? Icons.edit_outlined : Icons.add,
      title: _isEdit ? 'Edit category' : 'Add category',
      message: _isEdit
          ? 'Rename this category. Documents in it will be updated automatically.'
          : 'Create a category to organize your documents.',
      content: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'Category name',
              hintText: 'e.g. Travel',
              controller: _nameController,
              validator: Validators.required('Please enter a category name'),
            ),
            const SizedBox(height: 19),
            const Text(
              'Category icon',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in AppIcons.category.entries)
                  _IconOption(
                    icon: entry.value,
                    selected: entry.key == _iconKey,
                    onTap: () => setState(() => _iconKey = entry.key),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        AppButton(
          text: 'Cancel',
          variant: AppButtonVariant.secondary,
          fullWidth: false,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          text: _isEdit ? 'Save changes' : 'Create',
          fullWidth: false,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _IconOption extends StatelessWidget {
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _IconOption({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Icon(
          icon,
          size: 20,
          color: selected ? AppColors.primary : AppColors.muted,
        ),
      ),
    );
  }
}
