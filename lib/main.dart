import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'firebase_options.dart';
import 'core/config/app_bloc_observer.dart';
import 'core/config/app_config.dart';
import 'core/config/supabase_config.dart';
import 'core/storage/app_preferences.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/home/presentation/screens/home_shell.dart';

Future<void> main() async {
  await SentryFlutter.init(
    (options) {
      options.dsn = 'https://5e3094841a3cdfd51b7fc046b3f876f5@o4512398335410176.ingest.de.sentry.io/4512398338359376';
      options.environment = AppConfig.environment;
      options.tracesSampleRate = AppConfig.isProduction ? 0.2 : 1.0;
    },
    appRunner: () async {
      WidgetsFlutterBinding.ensureInitialized();
      if (AppConfig.enableLogging) {
        Bloc.observer = const AppBlocObserver();
        debugPrint('[config] ${AppConfig.appName} (${AppConfig.environment})');
      }
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Offline cache for Firestore (NFR "local caching"): reads come from
      // the cache when offline and writes are synced after reconnecting.
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
      );
      if (SupabaseConfig.isConfigured) {
        await Supabase.initialize(
          url: SupabaseConfig.url,
          publishableKey: SupabaseConfig.anonKey,
        );
      }
      await _logAppOpen();
      final prefs = await SharedPreferences.getInstance();
      runApp(MyApp(prefs: prefs));
    },
  );
}

/// Firebase Analytics has no Windows implementation (the call fails with
/// `channel-error`), so the event is sent on Web only. Analytics must never
/// stop the app from starting.
Future<void> _logAppOpen() async {
  if (!kIsWeb) return;
  try {
    await FirebaseAnalytics.instance.logAppOpen();
  } catch (_) {}
}

class MyApp extends StatelessWidget {
  final SharedPreferences prefs;

  const MyApp({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    // App-wide dependencies: repositories are injected with
    // RepositoryProvider and read by BLoCs via context.read<T>().
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<SharedPreferences>.value(value: prefs),
        RepositoryProvider(create: (_) => AppPreferences(prefs)),
        RepositoryProvider<AuthRepository>(
          create: (_) => FirebaseAuthRepository(),
        ),
        RepositoryProvider<FirebaseFirestore>.value(
          value: FirebaseFirestore.instance,
        ),
      ],
      child: BlocProvider(
        create: (context) =>
            AuthBloc(context.read<AuthRepository>())..add(const AuthStarted()),
        child: MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: const AuthGate(),
        ),
      ),
    );
  }
}

/// Chooses between the login flow and the app from [AuthBloc]'s state.
///
/// On Web/Windows the saved session is restored asynchronously, so the
/// first state is [AuthUnknown] until Firebase reports the restored user.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      // Close screens pushed on top (sign-up, reset, dialogs) when the
      // session changes, so the gate's own screen becomes visible.
      listenWhen: (previous, current) =>
          previous.runtimeType != current.runtimeType,
      listener: (context, state) =>
          Navigator.of(context).popUntil((route) => route.isFirst),
      builder: (context, state) => switch (state) {
        AuthUnknown() => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        AuthAuthenticated(:final user) => HomeShell(
          key: ValueKey(user.uid),
          userId: user.uid,
        ),
        AuthUnauthenticated() => const LoginScreen(),
      },
    );
  }
}
