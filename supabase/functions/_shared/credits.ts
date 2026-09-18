import type {SupabaseClient} from "npm:@supabase/supabase-js@2";

const CREDIT_COSTS = {
  cellIdentification: 1,
  reportAnalysis: 2,
} as const;

export type CreditAction = keyof typeof CREDIT_COSTS;

const INSUFFICIENT_CREDIT_MESSAGE =
  "Você não tem créditos suficientes. Assine um plano ou aguarde a renovação.";

/** Idempotent — creates the free-trial row for a brand-new user. */
export async function ensureUser(db: SupabaseClient, userId: string) {
  const {error} = await db.rpc("wbc_ensure_user", {p_user_id: userId});
  if (error) throw error;
}

/** Checks (without deducting) that the caller can afford `action`. */
export async function assertHasCredit(
  db: SupabaseClient,
  userId: string,
  action: CreditAction
): Promise<void> {
  const {data, error} = await db.rpc("wbc_has_credit", {
    p_user_id: userId,
    p_cost: CREDIT_COSTS[action],
  });
  if (error) throw error;
  if (!data) {
    const err = new Error(INSUFFICIENT_CREDIT_MESSAGE);
    err.name = "InsufficientCreditError";
    throw err;
  }
}

/** Deducts the credit for `action`. Call ONLY after the paid Gemini call
 * already succeeded, so a Gemini failure never costs the user a credit. */
export async function spendCredit(
  db: SupabaseClient,
  userId: string,
  action: CreditAction
): Promise<void> {
  const {data, error} = await db.rpc("wbc_spend_credit", {
    p_user_id: userId,
    p_cost: CREDIT_COSTS[action],
  });
  if (error) throw error;
  if (!data) {
    const err = new Error(INSUFFICIENT_CREDIT_MESSAGE);
    err.name = "InsufficientCreditError";
    throw err;
  }
}
