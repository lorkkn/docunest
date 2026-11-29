import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../categories/bloc/categories_bloc.dart';
import '../../bloc/documents_bloc.dart';
import '../../data/documents_repository.dart';

/// Dialogs are pushed on the root navigator, outside the providers created
/// by `HomeShell`. This re-provides the same instances inside the dialog.
Widget withDocumentScope(BuildContext source, Widget child) {
  return MultiRepositoryProvider(
    providers: [
      RepositoryProvider<DocumentsRepository>.value(
        value: source.read<DocumentsRepository>(),
      ),
    ],
    child: MultiBlocProvider(
      providers: [
        BlocProvider<DocumentsBloc>.value(value: source.read<DocumentsBloc>()),
        BlocProvider<CategoriesBloc>.value(
          value: source.read<CategoriesBloc>(),
        ),
      ],
      child: child,
    ),
  );
}
