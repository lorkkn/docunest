import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../../../../core/config/supabase_config.dart';
import '../../../../core/storage/app_preferences.dart';
import '../../../../core/storage/file_storage_repository.dart';
import '../../../../core/utils/file_saver.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/snackbars.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../auth/bloc/auth_bloc.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/data/user_display.dart';
import '../../../categories/bloc/categories_bloc.dart';
import '../../../categories/data/categories_repository.dart';
import '../../../categories/data/firestore_categories_repository.dart';
import '../../../categories/presentation/widgets/categories_view.dart';
import '../../../documents/bloc/documents_bloc.dart';
import '../../../documents/data/documents_repository.dart';
import '../../../documents/data/firestore_documents_repository.dart';
import '../../../documents/presentation/widgets/documents_view.dart';
import '../../../profile/data/user_profile_repository.dart';
import '../../../profile/presentation/widgets/profile_view.dart';
import '../widgets/dashboard_view.dart';

enum HomeTab { dashboard, documents, categories, profile }

/// Signed-in part of the app: sidebar (or bottom bar) with four sections.
///
/// Creates the user's repositories and the BLoCs shared by all sections, so
/// a change made in one section (e.g. a new document) shows up everywhere.
class HomeShell extends StatefulWidget {
  final String userId;

  const HomeShell({super.key, required this.userId});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final DocumentsRepository _documentsRepository;
  late final CategoriesRepository _categoriesRepository;
  late final UserProfileRepository _profileRepository;
  late final FileStorageRepository _fileStorage;

  // Ephemeral UI state: which section is open (kept with setState).
  HomeTab _tab = HomeTab.dashboard;

  @override
  void initState() {
    super.initState();
    // Lab 6: the user's data lives in Cloud Firestore and files in Supabase
    // Storage. BLoCs and UI only see the repository interfaces.
    final firestore = context.read<FirebaseFirestore>();
    _documentsRepository = FirestoreDocumentsRepository(
      firestore: firestore,
      userId: widget.userId,
    );
    _categoriesRepository = FirestoreCategoriesRepository(
      firestore: firestore,
      userId: widget.userId,
    );
    _profileRepository = FirestoreUserProfileRepository(firestore: firestore);
    _fileStorage = SupabaseFileStorageRepository(
      storage: SupabaseConfig.isConfigured
          ? Supabase.instance.client.storage
          : null,
      userId: widget.userId,
    );
    _syncProfile();
  }

  /// Creates or refreshes `users/{uid}` from the Firebase Auth account.
  Future<void> _syncProfile() async {
    final user = context.read<AuthRepository>().currentUser;
    if (user == null) return;
    try {
      await _profileRepository.saveProfile(profileFromUser(user));
    } catch (_) {
      // Not critical: the profile is saved again on the next change.
    }
  }

  void _selectTab(HomeTab tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<DocumentsRepository>.value(
          value: _documentsRepository,
        ),
        RepositoryProvider<CategoriesRepository>.value(
          value: _categoriesRepository,
        ),
        RepositoryProvider<UserProfileRepository>.value(
          value: _profileRepository,
        ),
        RepositoryProvider<FileStorageRepository>.value(value: _fileStorage),
        RepositoryProvider<FileSaver>(create: (_) => const PlatformFileSaver()),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) => DocumentsBloc(
              repository: _documentsRepository,
              fileStorage: _fileStorage,
              preferences: context.read<AppPreferences>(),
            )..add(const DocumentsSubscribed()),
          ),
          BlocProvider(
            create: (_) => CategoriesBloc(
              categories: _categoriesRepository,
              documents: _documentsRepository,
            )..add(const CategoriesSubscribed()),
          ),
        ],
        child: MultiBlocListener(
          listeners: [
            BlocListener<DocumentsBloc, DocumentsState>(
              listenWhen: (_, current) => current.errorMessage != null,
              listener: (context, state) =>
                  showErrorSnackBar(context, state.errorMessage!),
            ),
            BlocListener<CategoriesBloc, CategoriesState>(
              listenWhen: (_, current) => current.errorMessage != null,
              listener: (context, state) =>
                  showErrorSnackBar(context, state.errorMessage!),
            ),
          ],
          child: Builder(builder: _buildLayout),
        ),
      ),
    );
  }

  Widget _buildLayout(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: isWide
              ? null
              : AppBar(
                  backgroundColor: AppColors.surface,
                  surfaceTintColor: AppColors.surface,
                  elevation: 0,
                  title: const AppLogo(compact: true),
                ),
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: _tab.index,
                  backgroundColor: AppColors.surface,
                  indicatorColor: AppColors.primarySoft,
                  onDestinationSelected: (i) => _selectTab(HomeTab.values[i]),
                  destinations: [
                    for (final item in _navItems)
                      NavigationDestination(
                        icon: Icon(item.icon),
                        label: item.label,
                      ),
                  ],
                ),
          body: Row(
            children: [
              if (isWide) _buildSidebar(context),
              Expanded(
                child:
                    isWide &&
                        _tab == HomeTab.documents &&
                        constraints.maxHeight >= _minFixedLibraryHeight
                    // Library: header and column titles stay fixed, only the
                    // rows scroll (see DocumentsView.fillHeight). In very low
                    // windows the whole page scrolls instead.
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 44,
                          vertical: 40,
                        ),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1180),
                            child: const DocumentsView(fillHeight: true),
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        // New scroll position per section, so switching starts at the top.
                        key: PageStorageKey(_tab),
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 44 : 16,
                          vertical: isWide ? 40 : 24,
                        ),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1180),
                            child: _buildSection(context),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSection(BuildContext context) {
    return switch (_tab) {
      HomeTab.dashboard => DashboardView(
        onViewAll: () {
          context.read<DocumentsBloc>().add(
            const DocumentsFilterChanged(kFilterAll),
          );
          _selectTab(HomeTab.documents);
        },
      ),
      HomeTab.documents => const DocumentsView(),
      HomeTab.categories => CategoriesView(
        onOpenCategory: (categoryId) {
          context.read<DocumentsBloc>().add(DocumentsFilterChanged(categoryId));
          _selectTab(HomeTab.documents);
        },
        onViewAll: () {
          context.read<DocumentsBloc>().add(
            const DocumentsFilterChanged(kFilterAll),
          );
          _selectTab(HomeTab.documents);
        },
      ),
      HomeTab.profile => const ProfileView(),
    };
  }

  /// Below this window height the library table has no room for fixed
  /// headers plus rows, so it is laid out in the scrolling page.
  static const _minFixedLibraryHeight = 560.0;

  static const _navItems = [
    (icon: Icons.home_outlined, label: 'Home'),
    (icon: Icons.description_outlined, label: 'Documents'),
    (icon: Icons.grid_view_outlined, label: 'Categories'),
    (icon: Icons.person_outline, label: 'Profile'),
  ];

  Widget _buildSidebar(BuildContext context) {
    return Container(
      width: 250,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      // Low windows: the sidebar scrolls instead of overflowing; tall ones
      // keep the user card pinned to the bottom (Spacer).
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 56).clamp(0, double.infinity),
            ),
            child: IntrinsicHeight(child: _buildSidebarContent(context)),
          ),
        ),
      ),
    );
  }

  Widget _buildSidebarContent(BuildContext context) {
    final authRepository = context.read<AuthRepository>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppLogo(),
        const SizedBox(height: 48),
        for (final tab in HomeTab.values) ...[
          _SidebarNavTab(
            icon: _navItems[tab.index].icon,
            label: _navItems[tab.index].label,
            isActive: _tab == tab,
            onTap: () => _selectTab(tab),
          ),
          const SizedBox(height: 6),
        ],
        const Spacer(),
        const Divider(color: AppColors.border),
        const SizedBox(height: 16),
        InkWell(
          onTap: () => _selectTab(HomeTab.profile),
          mouseCursor: SystemMouseCursors.click,
          hoverColor: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: StreamBuilder<User?>(
              stream: authRepository.userChanges,
              initialData: authRepository.currentUser,
              builder: (context, snapshot) =>
                  _UserMiniCard(user: snapshot.data),
            ),
          ),
        ),
        const SizedBox(height: 12),
        AppButton(
          text: 'Sign Out',
          variant: AppButtonVariant.text,
          icon: Icons.logout,
          height: 38,
          onPressed: () =>
              context.read<AuthBloc>().add(const AuthSignOutRequested()),
        ),
      ],
    );
  }
}

/// Avatar + name + email shown at the bottom of the sidebar.
class _UserMiniCard extends StatelessWidget {
  final User? user;

  const _UserMiniCard({required this.user});

  @override
  Widget build(BuildContext context) {
    final photoUrl = user?.photoURL;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;
    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: AppColors.primarySoft,
          backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
          child: hasPhoto
              ? null
              : Text(
                  user.initials,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.nameForDisplay,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              Text(
                user.emailForDisplay,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SidebarNavTab extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _SidebarNavTab({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  State<_SidebarNavTab> createState() => _SidebarNavTabState();
}

class _SidebarNavTabState extends State<_SidebarNavTab> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isActive = widget.isActive;
    final backgroundColor = isActive
        ? AppColors.primarySoft
        // Transparent *surfaceAlt*, not Colors.transparent (transparent black):
        // animating from black flashes a dark background on hover.
        : (_isHovered
              ? AppColors.surfaceAlt
              : AppColors.surfaceAlt.withValues(alpha: 0));
    final contentColor = isActive
        ? AppColors.primary
        : (_isHovered ? AppColors.ink : const Color(0xFF5F6963));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 20, color: contentColor),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: contentColor,
                  ),
                ),
              ),
              if (isActive)
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
