import {verify} from "node:crypto";
import {Buffer} from "node:buffer";
import {supabaseAdmin} from "../_shared/supabaseAdmin.ts";

const KEY_URL = "https://www.gstatic.com/admob/reward/verifier-keys.json";
let keys: {keyId: number; pem: string}[] = [];
let refreshAt = 0;

async function publicKey(id: string): Promise<string | undefined> {
  if (Date.now() >= refreshAt) {
    const response = await fetch(KEY_URL, {signal: AbortSignal.timeout(3000)});
    if (!response.ok) throw new Error("Could not retrieve AdMob keys");
    keys = (await response.json()).keys;
    refreshAt = Date.now() + 15 * 60 * 1000;
  }
  return keys.find((key) => String(key.keyId) === id)?.pem;
}

Deno.serve(async (req) => {
  if (req.method !== "GET") return new Response(null, {status: 405});
  const rawQuery = new URL(req.url).search.slice(1);
  const request = /^(.*)&signature=([A-Za-z0-9_%=-]+)&key_id=(\d+)$/.exec(rawQuery);
  if (!request || rawQuery.length > 4096) return new Response(null, {status: 400});
  const [, signed, signature, keyId] = request;
  try {
    const key = await publicKey(keyId);
    if (!key || !verify("sha256", Buffer.from(signed), key,
        Buffer.from(decodeURIComponent(signature), "base64url"))) {
      return new Response(null, {status: 403});
    }
    const params = new URLSearchParams(signed);
    const attempt = params.get("custom_data");
    const unit = params.get("ad_unit");
    const transaction = params.get("transaction_id");
    // The AdMob console's signed verification request does not have an app attempt.
    if (!attempt || !/^[0-9a-f-]{36}$/i.test(attempt) ||
        !unit || !/^\d+$/.test(unit) || !transaction ||
        !/^[0-9a-f]{16,128}$/i.test(transaction) || params.get("reward_amount") !== "1") {
      console.info("WBC reward callback ignored", {
        hasAttempt: Boolean(attempt),
        numericAdUnit: Boolean(unit && /^\d+$/.test(unit)),
        hasTransaction: Boolean(transaction),
        hexTransaction: Boolean(transaction && /^[0-9a-f]{16,128}$/i.test(transaction)),
        oneCredit: params.get("reward_amount") === "1",
      });
      return new Response("ok");
    }
    const {data, error} = await supabaseAdmin().rpc("wbc_grant_ad_reward", {
      p_attempt_id: attempt,
      p_ad_unit: unit,
      p_transaction_id: transaction,
    });
    if (error) throw error;
    console.info("WBC reward callback credited", data === true);
    return new Response("ok");
  } catch (error) {
    console.error("WBC reward callback failed", (error as Error).name);
    return new Response(null, {status: 503});
  }
});
