import {corsHeaders, jsonResponse} from "../_shared/cors.ts";
import {supabaseAdmin, getCallerUid} from "../_shared/supabaseAdmin.ts";
import {generateJson} from "../_shared/gemini.ts";
import {assertHasCredit, spendCredit, ensureUser} from "../_shared/credits.ts";

const RESPONSE_SCHEMA = {
  type: "OBJECT",
  properties: {
    predictions: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          className: {type: "STRING"},
          confidence: {type: "NUMBER"},
          description: {type: "STRING"},
          possibleDeformation: {
            type: "STRING",
            nullable: true,
            description:
              "A visible deformation/abnormality of the cell, if any (e.g. hypersegmentation, toxic granulation). Null if the cell looks normal.",
          },
          resemblesAlso: {
            type: "ARRAY",
            items: {type: "STRING"},
            description:
              "Other cell types this one could plausibly be confused with by someone learning to read a leukogram.",
          },
        },
        required: ["className", "confidence", "description", "resemblesAlso"],
      },
    },
  },
  required: ["predictions"],
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", {headers: corsHeaders});
  }

  const uid = await getCallerUid(req);
  if (!uid) return jsonResponse({error: "Login anônimo necessário."}, 401);

  const {imageBase64, mimeType, languageCode} = await req.json();
  if (!imageBase64 || !mimeType) {
    return jsonResponse({error: "Imagem ausente."}, 400);
  }

  const db = supabaseAdmin();

  try {
    await ensureUser(db, uid);
    await assertHasCredit(db, uid, "cellIdentification");

    const prompt =
      "You are a hematology assistant helping a medical professional (or a " +
      "student learning to read a leukogram) identify white/red blood " +
      "cells and platelets in a microscope image. Analyze the image and " +
      "list every distinct cell type you can identify. For each one, " +
      `give a className (in ${languageCode || "pt"}), a confidence between ` +
      "0 and 1, a short description explaining the identifying visual " +
      "features, any possible deformation/abnormality visible " +
      "(possibleDeformation, or null if it looks normal), and which other " +
      "cell types it could realistically be confused with by a learner " +
      `(resemblesAlso). Respond in ${languageCode || "pt"}.`;

    const parsed = await generateJson({
      apiKey: Deno.env.get("GEMINI_API_KEY")!,
      prompt,
      imageBase64,
      mimeType,
      responseSchema: RESPONSE_SCHEMA,
    });

    // Only spend the credit once we know Gemini actually answered.
    await spendCredit(db, uid, "cellIdentification");

    return jsonResponse(parsed);
  } catch (e) {
    const status = (e as Error).name === "InsufficientCreditError" ? 402 : 500;
    return jsonResponse({error: (e as Error).message}, status);
  }
});
