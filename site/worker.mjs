// Static asset server for the Elemental Arena web build (build/site).
// Sites rejects files over 25 MiB and Godot's index.wasm is ~32 MB, so the
// wasm is stored as index.wasm.gz and streamed back decompressed with the
// MIME type that WebAssembly.instantiateStreaming needs.
const WASM_PATHS = ["/index.wasm", "/build/web/index.wasm"];

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if ((request.method === "GET" || request.method === "HEAD") && WASM_PATHS.includes(url.pathname)) {
      const gzUrl = new URL("/index.wasm.gz", url.origin);
      const gz = await env.ASSETS.fetch(new Request(gzUrl.toString(), { method: "GET" }));
      if (!gz.ok || !gz.body) return gz;
      const headers = {
        "Content-Type": "application/wasm",
        "Cache-Control": "public, max-age=3600",
        "X-Content-Type-Options": "nosniff",
      };
      if (request.method === "HEAD") return new Response(null, { status: 200, headers });
      if (typeof DecompressionStream === "undefined") {
        return new Response("DecompressionStream not supported", { status: 500 });
      }
      const body = gz.body.pipeThrough(new DecompressionStream("gzip"));
      return new Response(body, { status: 200, headers });
    }
    return env.ASSETS.fetch(request);
  },
};
