import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tones.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/page_header.dart';
import '../../../../core/widgets/tone_icon_tile.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/data/user_display.dart';
import '../../../categories/bloc/categories_bloc.dart';
import '../../../documents/bloc/documents_bloc.dart';
import '../../../documents/data/models/document_item.dart';
import '../../../documents/presentation/widgets/document_form_dialog.dart';
import '../../../documents/presentation/widgets/document_preview_dialog.dart';
import '../../../documents/presentation/widgets/document_visuals.dart';

/// Home section: key metrics and recent documents (FR 4.1.8).
class DashboardView extends StatelessWidget {
  final VoidCallback onViewAll;

  const DashboardView({super.key, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    final authRepository = context.read<AuthRepository>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeader(
          eyebrow: DateFormatter.header(DateTime.now()),
          title: StreamBuilder<User?>(
            stream: authRepository.userChanges,
            initialData: authRepository.currentUser,
            builder: (context, snapshot) =>
                Text('Welcome back, ${snapshot.data.firstName}'),
          ),
          action: AppButton(
            text: 'Add Document',
            icon: Icons.add,
            fullWidth: false,
            onPressed: () => showDocumentForm(context),
          ),
        ),
        BlocBuilder<DocumentsBloc, DocumentsState>(
          builder: (context, state) {
            if (state.status == DocumentsStatus.loading) {
              return const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return Column(
              children: [
                _Metrics(documents: state.documents),
                const SizedBox(height: 24),
                _RecentDocuments(
                  documents: state.documents,
                  onViewAll: onViewAll,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Metrics extends StatelessWidget {
  final List<DocumentItem> documents;

  const _Metrics({required this.documents});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final addedThisMonth = documents
        .where(
          (d) => d.createdAt.year == now.year && d.createdAt.month == now.month,
        )
        .length;
    final recentlyAdded = documents
        .where((d) => now.difference(d.createdAt).inDays <= 30)
        .length;
    final expiringSoon = documents
        .where((d) => d.expiryStatus(now: now) == ExpiryStatus.upcoming)
        .length;

    final cards = [
      _MetricCard(
        icon: Icons.folder_outlined,
        tone: AppTone.blue,
        label: 'Total Documents',
        value: documents.length,
        detail: '+$addedThisMonth this month',
      ),
      _MetricCard(
        icon: Icons.description_outlined,
        tone: AppTone.purple,
        label: 'Recently Added',
        value: recentlyAdded,
        detail: 'Last 30 days',
      ),
      _MetricCard(
        icon: Icons.calendar_today_outlined,
        tone: AppTone.amber,
        label: 'Expiring Soon',
        value: expiringSoon,
        detail: 'Within ${DocumentItem.upcomingWindowDays} days',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 650) {
          return Column(
            children: [
              for (final card in cards) ...[card, const SizedBox(height: 12)],
            ],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 18),
              Expanded(child: cards[i]),
            ],
          ],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final AppTone tone;
  final String label;
  final int value;
  final String detail;

  const _MetricCard({
    required this.icon,
    required this.tone,
    required this.label,
    required this.value,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return AppPanel(
      padding: const EdgeInsets.all(22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ToneIconTile(icon: icon, tone: tone, size: 46, iconSize: 22),
          const SizedBox(width: 17),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
                Text(
                  value.toString().padLeft(2, '0'),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.0,
                    color: AppColors.ink,
                  ),
                ),
                Text(
                  detail,
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentDocuments extends StatelessWidget {
  final List<DocumentItem> documents;
  final VoidCallback onViewAll;

  const _RecentDocuments({required this.documents, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    final recent = [...documents]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final shown = recent.take(4).toList();
    final categories = context.watch<CategoriesBloc>().state;

    return AppPanel(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recent documents',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: AppColors.ink,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Your latest uploads and updates',
                      style: TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onViewAll,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward, size: 15),
                label: const Text('View all'),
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
          const SizedBox(height: 8),
          if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  'No documents yet. Add your first one.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: shown.length,
              separatorBuilder: (_, _) =>
                  const Divider(color: Color(0xFFEDF0EE), height: 1),
              itemBuilder: (context, index) {
                final doc = shown[index];
                final category = categories.byId(doc.categoryId);
                return _RecentRow(
                  document: doc,
                  categoryName: category?.name ?? kNoCategoryLabel,
                  icon: DocumentIconTile(category: category),
                  onTap: () => showDocumentPreview(context, doc.id),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _RecentRow extends StatelessWidget {
  final DocumentItem document;
  final String categoryName;
  final Widget icon;
  final VoidCallback onTap;

  const _RecentRow({
    required this.document,
    required this.categoryName,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      hoverColor: AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 550;
            return Row(
              children: [
                icon,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        document.name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isWide
                            ? categoryName
                            : '$categoryName · ${document.expiryLabel}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isWide) ...[
                  SizedBox(
                    width: 150,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Expiry date',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        ExpiryText(document: document),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 120,
                    child: Text(
                      DateFormatter.relative(document.updatedAt),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
                const Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: AppColors.muted,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
