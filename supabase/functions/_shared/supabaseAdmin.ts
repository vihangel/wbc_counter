import {createClient} from "npm:@supabase/supabase-js@2";

/** Service-role client — bypasses RLS. Only ever used server-side inside
 * Edge Functions, never exposed to the app. */
export function supabaseAdmin() {
  return createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  );
}

/** Verifies the caller's JWT (the anon-key client sends its session token
 * in the Authorization header) and returns their user id, or null. */
export async function getCallerUid(req: Request): Promise<string | null> {
  const authHeader = req.headers.get("Authorization");
  if (!authHeader) return null;

  const client = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    {global: {headers: {Authorization: authHeader}}}
  );
  const {data, error} = await client.auth.getUser();
  if (error || !data.user) return null;
  return data.user.id;
}
