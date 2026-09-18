import {onCall, HttpsError} from "firebase-functions/v2/https";
import {generateJson} from "./lib/gemini";
import {assertHasCredit, spendCredit, ensureUserDoc} from "./lib/credits";
import {geminiApiKey} from "./lib/secrets";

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

interface AnalyzeCellImageRequest {
  imageBase64: string;
  mimeType: string;
  languageCode: string;
}

export const analyzeCellImage = onCall(
  {secrets: [geminiApiKey], region: "southamerica-east1"},
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError("unauthenticated", "Login anônimo necessário.");
    }

    const {imageBase64, mimeType, languageCode} =
      (request.data as AnalyzeCellImageRequest) ?? {};
    if (!imageBase64 || !mimeType) {
      throw new HttpsError("invalid-argument", "Imagem ausente.");
    }

    await ensureUserDoc(uid);
    await assertHasCredit(uid, "cellIdentification");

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

    let parsed: unknown;
    try {
      parsed = await generateJson({
        apiKey: geminiApiKey.value(),
        prompt,
        imageBase64,
        mimeType,
        responseSchema: RESPONSE_SCHEMA,
      });
    } catch (e) {
      throw new HttpsError("internal", `Falha ao consultar a IA: ${e}`);
    }

    // Only spend the credit once we know Gemini actually answered.
    await spendCredit(uid, "cellIdentification");

    return parsed;
  }
);
