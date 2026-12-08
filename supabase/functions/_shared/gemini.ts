const MODEL = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.1-flash-lite";
// Used when the main model is overloaded, so one busy model doesn't take the
// AI features down.
const FALLBACK_MODEL = Deno.env.get("GEMINI_FALLBACK_MODEL") ?? "gemini-3.5-flash-lite";

interface GenerateJsonParams {
  apiKey: string;
  prompt: string;
  imageBase64?: string;
  mimeType?: string;
  responseSchema: object;
}

/**
 * Calls Gemini's generateContent with structured JSON output and returns
 * the parsed response. Throws on any HTTP or parsing failure — callers
 * must not deduct a credit until this resolves successfully.
 */
export async function generateJson(params: GenerateJsonParams): Promise<unknown> {
  const parts: Record<string, unknown>[] = [{text: params.prompt}];
  if (params.imageBase64 && params.mimeType) {
    parts.push({
      inline_data: {mime_type: params.mimeType, data: params.imageBase64},
    });
  }

  const request = (model: string) =>
    fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
      {
        method: "POST",
        signal: AbortSignal.timeout(50_000),
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": params.apiKey,
        },
        body: JSON.stringify({
          contents: [{parts}],
          generationConfig: {
            responseMimeType: "application/json",
            responseSchema: params.responseSchema,
          },
        }),
      },
    );

  let res = await request(MODEL);
  if (res.status === 429 || res.status >= 500) {
    console.warn("Gemini primary model status", res.status);
    res = await request(FALLBACK_MODEL);
  }

  if (!res.ok) {
    // Google's error body explains quota/billing problems and holds no secrets.
    const detail = (await res.text()).slice(0, 300);
    console.warn("Gemini upstream HTTP status", res.status, detail);
    throw new Error(`Gemini API error ${res.status}`);
  }

  const data = (await res.json()) as {
    candidates?: {finishReason?: string; content?: {parts?: {text?: string; thought?: boolean}[]}}[];
    promptFeedback?: {blockReason?: string};
  };
  const candidate = data.candidates?.[0];
  const text = candidate?.content?.parts
    ?.filter((part) => !part.thought)
    .map((part) => part.text ?? "")
    .join("");
  if (!text) {
    console.warn("Gemini response missing text", candidate?.finishReason ?? data.promptFeedback?.blockReason ?? "unknown");
    throw new Error("Gemini response missing text content");
  }
  return JSON.parse(text);
}
