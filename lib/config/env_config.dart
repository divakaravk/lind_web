import 'package:flutter/services.dart';

// Loads Supabase URL and anon key from assets/.env (or dart-define in production).
// Copy assets/.env.example to assets/.env and fill in values from web_developer_understand_guide.md.
class EnvConfig {
  static String? _supabaseUrl;
  static String? _supabaseAnonKey;

  static Future<void> load() async {
    try {
      final str = await rootBundle.loadString('assets/.env');
      final lines = str.split('\n');
      for (final line in lines) {
        final t = line.trim();
        if (t.isEmpty || t.startsWith('#')) continue;
        final i = t.indexOf('=');
        if (i <= 0) continue;
        final key = t.substring(0, i).trim();
        var value = t.substring(i + 1).trim();
        if (value.startsWith('"') || value.startsWith("'")) value = value.substring(1);
        if (value.endsWith('"') || value.endsWith("'")) value = value.substring(0, value.length - 1);
        if (key == 'SUPABASE_URL') _supabaseUrl = value;
        if (key == 'SUPABASE_ANON_KEY') _supabaseAnonKey = value;
      }
    } catch (_) {
      _supabaseUrl = null;
      _supabaseAnonKey = null;
    }
  }

  static String get supabaseUrl =>
      _supabaseUrl ??
      const String.fromEnvironment(
        'SUPABASE_URL',
        defaultValue: 'https://vmaeopmdsgftaimiljqr.supabase.co',
      );

  static String get supabaseAnonKey =>
      _supabaseAnonKey ??
      const String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZtYWVvcG1kc2dmdGFpbWlsanFyIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDc0OTI2MjgsImV4cCI6MjA2MzA2ODYyOH0.0Szm-AawRu_VYRt0BQSBxHIc8iafsEXRs2WQUTyURMM');
}
