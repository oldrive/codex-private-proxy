export const DEFAULT_API_KEYWORDS = [
  "models",
  "chat",
  "completions",
  "embeddings",
  "files",
  "images",
  "audio",
  "fine_tuning",
  "moderations",
  "assistants",
  "threads",
  "messages",
  "runs",
  "responses",
];

type ProxyHandlerOptions = {
  targetApiHost?: string;
  getApiKey?: () => string;
  apiKeywords?: string[];
  tokenHelperHtml?: string;
};

const DEFAULT_TARGET_API_HOST = "https://api.openai.com";
const HOP_BY_HOP_HEADERS = new Set([
  "connection",
  "content-length",
  "host",
  "keep-alive",
  "proxy-authenticate",
  "proxy-authorization",
  "te",
  "trailer",
  "transfer-encoding",
  "upgrade",
]);
const WEBSOCKET_HANDSHAKE_HEADERS = new Set([
  "sec-websocket-accept",
  "sec-websocket-extensions",
  "sec-websocket-key",
  "sec-websocket-protocol",
  "sec-websocket-version",
]);

function logRequest(req: Request, body: string) {
  console.log(`[${new Date().toISOString()}] ${req.method} ${new URL(req.url).pathname}`);
  if (body && body !== "No Body") {
    console.log("Body:", body.substring(0, 500));
  }
}

function logResponse(pathname: string, status: number, body?: string) {
  console.log(`[${new Date().toISOString()}] Response ${status} ${pathname}`);
  if (body) {
    console.log("Body:", body.substring(0, 500));
  }
}

function hasRequestBody(req: Request): boolean {
  return !["GET", "HEAD"].includes(req.method.toUpperCase());
}

function isTextLikeContentType(contentType: string | null): boolean {
  if (!contentType) {
    return false;
  }

  const normalized = contentType.toLowerCase();
  return normalized.startsWith("application/json") ||
    normalized.startsWith("application/xml") ||
    normalized.startsWith("application/x-www-form-urlencoded") ||
    normalized.startsWith("text/");
}

function isWebSocketUpgrade(req: Request): boolean {
  return req.headers.get("upgrade")?.toLowerCase() === "websocket";
}

function buildTargetPath(pathname: string, apiKeywords: readonly string[]): string {
  const pathParts = pathname.split("/").filter(Boolean);
  if (pathParts.length === 0) {
    return pathname;
  }

  const [firstPart] = pathParts;
  if (firstPart === "v1") {
    return `/${pathParts.join("/")}`;
  }

  if (apiKeywords.includes(firstPart)) {
    return `/v1/${pathParts.join("/")}`;
  }

  return pathname;
}

function buildForwardHeaders(req: Request, targetUrl: URL, apiKey?: string): Headers {
  const headers = new Headers();

  req.headers.forEach((value, key) => {
    const lowerKey = key.toLowerCase();
    if (HOP_BY_HOP_HEADERS.has(lowerKey) || WEBSOCKET_HANDSHAKE_HEADERS.has(lowerKey)) {
      return;
    }
    headers.set(key, value);
  });

  headers.set("host", targetUrl.host);

  if (!headers.has("authorization") && apiKey) {
    headers.set("authorization", `Bearer ${apiKey}`);
  }

  return headers;
}

async function readRequestBodyForLog(req: Request): Promise<string> {
  if (!hasRequestBody(req)) {
    return "No Body";
  }

  const contentType = req.headers.get("content-type");
  if (!isTextLikeContentType(contentType)) {
    return "[non-text body omitted]";
  }

  try {
    return await req.clone().text();
  } catch {
    return "[unavailable body]";
  }
}

async function maybeLogResponseBody(pathname: string, response: Response): Promise<void> {
  const contentType = response.headers.get("content-type");
  if (!isTextLikeContentType(contentType) || contentType?.toLowerCase().includes("text/event-stream")) {
    logResponse(pathname, response.status);
    return;
  }

  try {
    const body = await response.clone().text();
    logResponse(pathname, response.status, body);
  } catch {
    logResponse(pathname, response.status);
  }
}

function parseWebSocketProtocols(header: string | null): string[] {
  if (!header) {
    return [];
  }

  return header
    .split(",")
    .map((value) => value.trim())
    .filter(Boolean);
}

function toWebSocketUrl(targetUrl: URL): string {
  const wsProtocol = targetUrl.protocol === "https:" ? "wss:" : "ws:";
  return `${wsProtocol}//${targetUrl.host}${targetUrl.pathname}${targetUrl.search}`;
}

function canSend(socket: WebSocket): boolean {
  return socket.readyState === WebSocket.OPEN;
}

function canClose(socket: WebSocket): boolean {
  return socket.readyState === WebSocket.CONNECTING || socket.readyState === WebSocket.OPEN;
}

function isValidCloseCode(code: number): boolean {
  return code === 1000 || (code >= 1001 && code <= 1014 && ![1004, 1005, 1006].includes(code)) ||
    (code >= 3000 && code <= 4999);
}

function closeSocket(socket: WebSocket, code?: number, reason?: string) {
  if (!canClose(socket)) {
    return;
  }

  if (code !== undefined && isValidCloseCode(code)) {
    socket.close(code, reason);
    return;
  }

  socket.close();
}

function proxyWebSocketRequest(req: Request, targetUrl: URL, apiKey?: string): Response {
  const requestedProtocols = parseWebSocketProtocols(req.headers.get("sec-websocket-protocol"));
  const acceptedProtocol = requestedProtocols[0];
  const { socket: clientSocket, response } = Deno.upgradeWebSocket(
    req,
    acceptedProtocol ? { protocol: acceptedProtocol } : undefined,
  );

  const upstreamHeaders = buildForwardHeaders(req, targetUrl, apiKey);
  const upstreamSocket = new WebSocket(
    toWebSocketUrl(targetUrl),
    {
      headers: upstreamHeaders,
      protocols: requestedProtocols.length > 0 ? requestedProtocols : undefined,
    },
  );

  const pendingClientMessages: Array<string | Blob | ArrayBuffer> = [];

  clientSocket.onmessage = (event) => {
    if (canSend(upstreamSocket)) {
      upstreamSocket.send(event.data);
      return;
    }

    if (upstreamSocket.readyState === WebSocket.CONNECTING) {
      pendingClientMessages.push(event.data);
    }
  };

  clientSocket.onclose = (event) => {
    closeSocket(upstreamSocket, event.code, event.reason);
  };

  clientSocket.onerror = () => {
    closeSocket(upstreamSocket, 1011, "client websocket error");
  };

  upstreamSocket.onopen = () => {
    for (const message of pendingClientMessages) {
      upstreamSocket.send(message);
    }
    pendingClientMessages.length = 0;
  };

  upstreamSocket.onmessage = (event) => {
    if (canSend(clientSocket)) {
      clientSocket.send(event.data);
    }
  };

  upstreamSocket.onclose = (event) => {
    closeSocket(clientSocket, event.code, event.reason);
  };

  upstreamSocket.onerror = () => {
    closeSocket(clientSocket, 1011, "upstream websocket error");
  };

  return response;
}

export function createProxyHandler(options: ProxyHandlerOptions = {}) {
  const targetApiHost = options.targetApiHost ?? DEFAULT_TARGET_API_HOST;
  const apiKeywords = options.apiKeywords ?? DEFAULT_API_KEYWORDS;
  const getApiKey = options.getApiKey ?? (() => "");
  const tokenHelperHtml = options.tokenHelperHtml ?? "";

  return async function handleRequest(req: Request): Promise<Response> {
    const url = new URL(req.url);
    const pathname = url.pathname;

    if (pathname === "/" || pathname === "/health") {
      return new Response(JSON.stringify({
        status: "ok",
        service: "OpenAI API Proxy",
        timestamp: new Date().toISOString(),
        endpoints: ["/v1/chat/completions", "/v1/models", "/v1/responses"],
        tokenHelper: "/token-helper",
      }), {
        headers: { "Content-Type": "application/json" },
      });
    }

    if (pathname === "/token-helper") {
      return new Response(tokenHelperHtml, {
        headers: { "Content-Type": "text/html; charset=utf-8" },
      });
    }

    const requestBody = await readRequestBodyForLog(req);
    logRequest(req, requestBody);

    const targetPath = buildTargetPath(pathname, apiKeywords);
    const targetUrl = new URL(targetApiHost + targetPath + url.search);
    const apiKey = getApiKey();

    if (isWebSocketUpgrade(req)) {
      return proxyWebSocketRequest(req, targetUrl, apiKey);
    }

    try {
      const response = await fetch(targetUrl, {
        method: req.method,
        headers: buildForwardHeaders(req, targetUrl, apiKey),
        body: hasRequestBody(req) ? req.body : undefined,
      });

      await maybeLogResponseBody(pathname, response);
      return response;
    } catch (error) {
      console.error("Proxy Error:", error);
      return new Response(JSON.stringify({
        error: "Proxy Error",
        message: error instanceof Error ? error.message : "Unknown error",
      }), {
        status: 500,
        headers: { "Content-Type": "application/json" },
      });
    }
  };
}
