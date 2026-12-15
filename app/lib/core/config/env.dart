/// Configuración de entorno. Los valores se inyectan en compilación:
///
/// ```sh
/// flutter run \
///   --dart-define=SUPABASE_URL=http://127.0.0.1:54321 \
///   --dart-define=SUPABASE_ANON_KEY=la-clave-anon
/// ```
abstract final class Env {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://knsjjqekebhwpucwzlsv.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_uuVzuUZPuUnPS-O1BV1yRg_hJvI7kBw',
  );
}
