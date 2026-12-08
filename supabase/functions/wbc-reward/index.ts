import {corsHeaders, jsonResponse} from "../_shared/cors.ts";
import {getCallerUid, supabaseAdmin} from "../_shared/supabaseAdmin.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", {headers: corsHeaders});
  if (req.method !== "POST") return jsonResponse({error: "method"}, 405);
  const uid = await getCallerUid(req);
  if (!uid) return jsonResponse({error: "session"}, 401);
  const body = await req.json().catch(() => null);
  const db = supabaseAdmin();
  if (typeof body?.attempt === "string" &&
      /^[0-9a-f-]{36}$/i.test(body.attempt)) {
    const {data, error} = await db.from("wbc_reward_attempts")
      .select("transaction_id, rewarded").eq("id", body.attempt).eq("user_id", uid)
      .maybeSingle();
    if (error) return jsonResponse({error: "unavailable"}, 503);
    return jsonResponse({state: data?.rewarded ? "credited" :
      data?.transaction_id ? "limit" : "pending"});
  }
  const platform = body?.platform;
  const unit = platform === "android" ? "ca-app-pub-8949237085831318/4461169232" :
    platform === "ios" ? "ca-app-pub-8949237085831318/3922325215" : undefined;
  if (!unit || !/^ca-app-pub-\d+\/\d+$/.test(unit)) {
    return jsonResponse({error: "unavailable"}, 503);
  }
  const {data, error} = await db.rpc("wbc_begin_reward", {
    p_user_id: uid,
    p_ad_unit: unit.split("/")[1],
  });
  if (error) return jsonResponse({error: "unavailable"}, 503);
  if (!data) return jsonResponse({error: "limit"}, 429);
  return jsonResponse({attempt: data, adUnitId: unit});
});
