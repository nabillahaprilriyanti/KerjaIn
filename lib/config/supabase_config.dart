/// Konfigurasi Supabase untuk sinkronisasi online KerjaIn.
/// Isi [supabaseUrl] dan [supabaseAnonKey] dari Supabase Dashboard:
/// Project Settings -> API -> Project URL & anon public key.
class SupabaseConfig {
  SupabaseConfig._();

  static const String supabaseUrl =
      'https://tsymoplehnpqjbsdavil.supabase.co/rest/v1/';
  static const String supabaseAnonKey =
      'sb_publishable_KaQWDWv423cp7vZg0SI7Dg_RfL3GqbK';

  static bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;
}
