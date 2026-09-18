/// Supabase project connection details. The anon/publishable key is safe to
/// ship in the client — it's a public key, access is enforced by Postgres
/// Row Level Security (see supabase/migrations/) and the Edge Functions
/// requiring a valid user JWT, never by keeping this key secret.
class SupabaseConfig {
  SupabaseConfig._();

  static const String url = 'https://nwxzyottoeaigkkxbidm.supabase.co';
  static const String publishableKey =
      'sb_publishable_9ZV6yrhZFDcjRGRmQ1ZInA_0kt51U6F';
}
