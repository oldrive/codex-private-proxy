function assert(condition: unknown, message: string): asserts condition {
  if (!condition) {
    throw new Error(message);
  }
}

function getServerBaseUrl(server: Deno.HttpServer): string {
  const addr = server.addr;
  if (typeof addr === "string") {
    return addr;
  }
  if ("hostname" in addr && "port" in addr) {
    return `http://${addr.hostname}:${addr.port}`;
  }
  throw new Error("Expected a TCP server address");
}

function waitForMessage(socket: WebSocket, predicate: (data: string) => boolean): Promise<string> {
  return new Promise((resolve, reject) => {
    const timeout = setTimeout(() => {
      cleanup();
      reject(new Error("Timed out waiting for websocket message"));
    }, 5000);

    const handleMessage = (event: MessageEvent) => {
      const data = String(event.data);
      if (predicate(data)) {
        cleanup();
        resolve(data);
      }
    };

    const handleError = () => {
      cleanup();
      reject(new Error("WebSocket errored before expected message arrived"));
    };

    const cleanup = () => {
      clearTimeout(timeout);
      socket.removeEventListener("message", handleMessage);
      socket.removeEventListener("error", handleError);
    };

    socket.addEventListener("message", handleMessage);
    socket.addEventListener("error", handleError);
  });
}

Deno.test("proxy relays websocket traffic for realtime Codex transport", async () => {
  const { createProxyHandler } = await import("./proxy.ts");

  let upstreamAuthorization = "";
  let upstreamReceivedMessage = "";

  const upstreamServer = Deno.serve({ hostname: "127.0.0.1", port: 0 }, (req) => {
    upstreamAuthorization = req.headers.get("authorization") ?? "";

    if (req.headers.get("upgrade")?.toLowerCase() !== "websocket") {
      return new Response("expected websocket upgrade", { status: 400 });
    }

    const { socket, response } = Deno.upgradeWebSocket(req);
    socket.onmessage = (event) => {
      upstreamReceivedMessage = String(event.data);
      socket.send(`echo:${upstreamReceivedMessage}`);
    };
    return response;
  });

  const proxyServer = Deno.serve(
    { hostname: "127.0.0.1", port: 0 },
    createProxyHandler({
      targetApiHost: getServerBaseUrl(upstreamServer),
      getApiKey: () => "",
    }),
  );

  const proxyBaseUrl = new URL(getServerBaseUrl(proxyServer));
  const ws = new WebSocket(`ws://${proxyBaseUrl.host}/v1/responses`, {
    headers: {
      authorization: "Bearer client-token",
    },
  });

  await new Promise<void>((resolve, reject) => {
    ws.addEventListener("open", () => resolve(), { once: true });
    ws.addEventListener("error", () => reject(new Error("client websocket failed to open")), {
      once: true,
    });
  });

  ws.send("ping");
  const echoedMessage = await waitForMessage(ws, (data) => data === "echo:ping");

  assert(echoedMessage === "echo:ping", "proxy should deliver upstream websocket responses");
  assert(upstreamReceivedMessage === "ping", "proxy should deliver client websocket messages upstream");
  assert(
    upstreamAuthorization === "Bearer client-token",
    "proxy should forward Authorization for realtime websocket upgrades",
  );

  ws.close();
  await proxyServer.shutdown();
  await upstreamServer.shutdown();
});
