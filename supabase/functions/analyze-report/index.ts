import {corsHeaders, jsonResponse} from "../_shared/cors.ts";
import {supabaseAdmin, getCallerUid} from "../_shared/supabaseAdmin.ts";
import {generateJson} from "../_shared/gemini.ts";
import {assertHasCredit, spendCredit, ensureUser} from "../_shared/credits.ts";

const RESPONSE_SCHEMA = {
  type: "OBJECT",
  properties: {
    summary: {
      type: "STRING",
      description: "Plain-language overview of the differential count.",
    },
    possibleFindings: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          finding: {type: "STRING"},
          explanation: {type: "STRING"},
        },
        required: ["finding", "explanation"],
      },
      description:
        "Educational, non-diagnostic notes about patterns in the counts " +
        "(e.g. 'monocitose leve' -> possible infectious/inflammatory " +
        "process). Empty array if nothing notable stands out.",
    },
    possibleMisidentifications: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          cellA: {type: "STRING"},
          cellB: {type: "STRING"},
          reason: {type: "STRING"},
        },
        required: ["cellA", "cellB", "reason"],
      },
      description:
        "Pairs of cell types whose counts look unusual enough that a " +
        "learner may have mixed them up, with the distinguishing feature " +
        "to double check. Empty array if counts look internally " +
        "consistent.",
    },
  },
  required: ["summary", "possibleFindings", "possibleMisidentifications"],
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", {headers: corsHeaders});
  }

  const uid = await getCallerUid(req);
  if (!uid) return jsonResponse({error: "Login anônimo necessário."}, 401);

  const {reportText, totalWbcCount, patientAge, languageCode} =
    await req.json();
  if (!reportText) return jsonResponse({error: "Laudo ausente."}, 400);

  const db = supabaseAdmin();

  try {
    await ensureUser(db, uid);
    await assertHasCredit(db, uid, "reportAnalysis");

    const prompt =
      "You are a hematology teaching assistant reviewing a leukogram " +
      "(differential blood cell count) built by a student or lab " +
      "professional using a manual counting app. This is for EDUCATIONAL " +
      "purposes only, never a diagnosis. Given the cell counts below" +
      (patientAge ? ` (patient age: ${patientAge})` : "") +
      `:\n\n${reportText}\n\nTotal WBC counted: ${totalWbcCount}.\n\n` +
      "Write a plain-language summary of what stands out. List any " +
      "notable patterns as educational, non-diagnostic notes (e.g. " +
      "elevated monocytes can be associated with certain infectious or " +
      "inflammatory processes) — always hedge with 'possible'/'pode " +
      "indicar', never assert a diagnosis. Also flag any pair of cell " +
      "types whose relative counts look unusual enough that the person " +
      "counting may have confused one for the other, explaining what " +
      "visual feature to double check. If nothing stands out, say so " +
      `plainly instead of inventing findings. Respond in ${languageCode || "pt"}.`;

    const parsed = await generateJson({
      apiKey: Deno.env.get("GEMINI_API_KEY")!,
      prompt,
      responseSchema: RESPONSE_SCHEMA,
    });

    await spendCredit(db, uid, "reportAnalysis");

    return jsonResponse(parsed);
  } catch (e) {
    const status = (e as Error).name === "InsufficientCreditError" ? 402 : 500;
    return jsonResponse({error: (e as Error).message}, status);
  }
});
