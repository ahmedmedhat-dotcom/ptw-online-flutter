/// Backend selection, set at build time:
///
/// ```
/// flutter build web --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
///                   --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable or anon key>
/// ```
///
/// Without both values the app runs in local demo mode (data on this device,
/// role picked from the menu). The publishable (anon) key is public by design: access is
/// enforced by sign-in, RLS and the Edge Functions. Never put the service
/// role key in the app.
class BackendConfig {
  const BackendConfig._();

  /// The shared demo is published on the same web address as the live site
  /// (`/demo/`), so it keeps its own browser storage.
  static const bool isSharedDemo = bool.fromEnvironment('PTW_DEMO');
  static const String demoStoragePrefix = 'ptwdemo.';

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: String.fromEnvironment('SUPABASE_ANON_KEY'),
  );

  static bool get isRemote => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
}
