import {corsHeaders, jsonResponse} from "../_shared/cors.ts";
import {supabaseAdmin, getCallerUid} from "../_shared/supabaseAdmin.ts";
import {ensureUser} from "../_shared/credits.ts";

/** Called once right after sign-in so the free-trial row exists before the
 * user's first AI call — otherwise the credits UI would show 0 instead of
 * the free trial balance until they actually use the feature. */
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", {headers: corsHeaders});
  }

  const uid = await getCallerUid(req);
  if (!uid) return jsonResponse({error: "Login anônimo necessário."}, 401);

  try {
    await ensureUser(supabaseAdmin(), uid);
    return jsonResponse({ok: true});
  } catch (e) {
    return jsonResponse({error: (e as Error).message}, 500);
  }
});
