import express from "express";
import path from "path";
import { fileURLToPath } from "url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const PORT = Number(process.env.PORT || 8080);
const app = express();

const sanitizeConfiguredValue = (raw) => {
  const trimmed = raw?.trim();
  if (!trimmed) return undefined;
  if (trimmed.startsWith("$(") && trimmed.endsWith(")")) return undefined;
  return trimmed;
};

const configuredValue = (...keys) => {
  for (const key of keys) {
    const value = sanitizeConfiguredValue(process.env[key]);
    if (value) return value;
  }
  return undefined;
};

const validatedHTTPURL = (raw) => {
  try {
    const url = new URL(raw);
    if (!["http:", "https:"].includes(url.protocol) || !url.host) return undefined;
    return url.toString();
  } catch {
    return undefined;
  }
};

const resolveQwenEndpoint = () => {
  const fullOverride = configuredValue("QWEN_CHAT_COMPLETIONS_URL");
  if (fullOverride) {
    const url = validatedHTTPURL(fullOverride);
    if (!url) throw new Error("Invalid QWEN_CHAT_COMPLETIONS_URL.");
    return url;
  }

  const baseURL = configuredValue("QWEN_BASE_URL") ?? "https://dashscope-intl.aliyuncs.com/compatible-mode/v1";
  const normalizedBase = baseURL.endsWith("/") ? baseURL.slice(0, -1) : baseURL;
  const endpoint = normalizedBase.endsWith("/chat/completions")
    ? normalizedBase
    : `${normalizedBase}/chat/completions`;
  const url = validatedHTTPURL(endpoint);
  if (!url) throw new Error("Invalid QWEN_BASE_URL.");
  return url;
};

const resolveQwenConfig = () => {
  const apiKey = configuredValue("QWEN_API_KEY", "DASHSCOPE_API_KEY");
  if (!apiKey) {
    return {
      ok: false,
      message: "Missing QWEN_API_KEY (or DASHSCOPE_API_KEY).",
    };
  }

  return {
    ok: true,
    endpoint: resolveQwenEndpoint(),
    model: configuredValue("QWEN_MODEL") ?? "qwen3.5-plus",
    apiKey,
  };
};

app.disable("x-powered-by");
app.use(express.json({ limit: "1mb" }));

app.get("/api/health", (_req, res) => {
  res.json({ ok: true });
});

app.post("/api/ai/chat", async (req, res) => {
  const config = resolveQwenConfig();
  if (!config.ok) {
    return res.status(500).json({
      error: {
        type: "misconfigured",
        message: config.message,
      },
    });
  }

  const { prompt, jsonMode = false, temperature = 0.4 } = req.body ?? {};
  if (typeof prompt !== "string" || !prompt.trim()) {
    return res.status(400).json({
      error: {
        type: "invalid_request",
        message: "Missing prompt.",
      },
    });
  }

  try {
    const upstream = await fetch(config.endpoint, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${config.apiKey}`,
      },
      body: JSON.stringify({
        model: config.model,
        messages: [{ role: "user", content: prompt }],
        temperature,
        response_format: jsonMode ? { type: "json_object" } : undefined,
        enable_thinking: false,
      }),
    });

    const data = await upstream.json();
    return res.status(upstream.status).json(data);
  } catch (error) {
    return res.status(502).json({
      error: {
        type: "upstream",
        message: error instanceof Error ? `Upstream fetch failed: ${error.message}` : "Upstream fetch failed.",
      },
    });
  }
});

const distDir = path.join(__dirname, "dist");
app.use(express.static(distDir, { extensions: ["html"] }));

app.get("*", (req, res, next) => {
  if (req.path.startsWith("/api/")) return next();
  res.sendFile(path.join(distDir, "index.html"));
});

app.listen(PORT, "0.0.0.0", () => {
  console.log(`Echoknot web listening on ${PORT}`);
});
