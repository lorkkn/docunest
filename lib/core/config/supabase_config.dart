/// Supabase project used for file storage (lab 6).
///
/// Values come from `.env` at build time (not committed, see `.env.example`):
/// `flutter run --dart-define-from-file=.env`. Without them the app still
/// runs, only file attachments are disabled.
///
/// The anon (publishable) key is meant to be shipped in client apps; access
/// is limited by the Storage policies in `supabase/storage_policies.sql`.
abstract final class SupabaseConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}
