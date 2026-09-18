import {onCall, HttpsError} from "firebase-functions/v2/https";
import {generateJson} from "./lib/gemini";
import {assertHasCredit, spendCredit, ensureUserDoc} from "./lib/credits";
import {geminiApiKey} from "./lib/secrets";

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

interface AnalyzeReportRequest {
  reportText: string;
  totalWbcCount: number;
  patientAge?: number;
  languageCode: string;
}

export const analyzeReport = onCall(
  {secrets: [geminiApiKey], region: "southamerica-east1"},
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError("unauthenticated", "Login anônimo necessário.");
    }

    const {reportText, totalWbcCount, patientAge, languageCode} =
      (request.data as AnalyzeReportRequest) ?? {};
    if (!reportText) {
      throw new HttpsError("invalid-argument", "Laudo ausente.");
    }

    await ensureUserDoc(uid);
    await assertHasCredit(uid, "reportAnalysis");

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

    let parsed: unknown;
    try {
      parsed = await generateJson({
        apiKey: geminiApiKey.value(),
        prompt,
        responseSchema: RESPONSE_SCHEMA,
      });
    } catch (e) {
      throw new HttpsError("internal", `Falha ao consultar a IA: ${e}`);
    }

    await spendCredit(uid, "reportAnalysis");

    return parsed;
  }
);
