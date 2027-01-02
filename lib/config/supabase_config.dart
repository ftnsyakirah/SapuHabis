/// Supabase project settings.
///
/// Where to find them: Supabase dashboard -> your project -> Project Settings -> API
///   - Project URL        -> url
///   - anon / public key  -> anonKey      (safe to put in the app)
///
/// NEVER put the "service_role" key in the app. It bypasses all security.
class SupabaseConfig {
  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://wqiouwmewqxiigklqgfx.supabase.co',
  );

  static const anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6IndxaW91d21ld3F4aWlna2xxZ2Z4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc0NjQwMzEsImV4cCI6MjExMzA0MDAzMX0.D4qMz26LZW60wShlbll1Xd-nwLyW1ZUulimWU-kMomI',
  );

  static bool get isConfigured =>
      !url.contains('YOUR-PROJECT-ID') && !anonKey.startsWith('YOUR-');
}
