const MODEL = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.1-flash-lite";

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

  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${MODEL}:generateContent`,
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
    }
  );

  if (!res.ok) {
    console.warn("Gemini upstream HTTP status", res.status);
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
