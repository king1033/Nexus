// Serves the built website with clean URLs.
import { createServer } from "node:http";
import { existsSync, readFileSync, statSync } from "node:fs";
import { extname, join, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(fileURLToPath(new URL("../../build/site/", import.meta.url)));
if (!existsSync(join(root, "index.html"))) {
  throw new Error("Run node site/_source/build.mjs first");
}
const port = Number(process.env.PORT || 4322);
const TYPES = { ".html": "text/html; charset=utf-8", ".css": "text/css", ".js": "text/javascript", ".json": "application/json",
  ".svg": "image/svg+xml", ".png": "image/png", ".webp": "image/webp", ".woff2": "font/woff2", ".mp3": "audio/mpeg", ".wav": "audio/wav" };

// The headers _headers gives every page (/*), the policy above all, so
// what it would block on the site is blocked here too. Read each time, as
// build.mjs rewrites it.
function common() {
  const headers = {};
  const rules = readFileSync(join(root, "_headers"), "utf8").split(/\n\s*\n/).find((b) => /^\/\*\s*$/m.test(b)) ?? "";
  for (const [, name, value] of rules.matchAll(/^\s+([A-Za-z-]+):\s*(.+)$/gm)) {
    if (name !== "Strict-Transport-Security") headers[name] = value;
  }
  return headers;
}

createServer((req, res) => {
  const url = new URL(req.url, "http://127.0.0.1");
  let path;
  try {
    path = decodeURIComponent(url.pathname);
  } catch {
    res.writeHead(400);
    return res.end("Bad request");
  }
  const file = resolve(join(root, path));
  if (file !== root && !file.startsWith(root + sep)) { res.writeHead(403); return res.end(); }
  const candidates = file === root ? [join(file, "index.html")] : [file, `${file}.html`, join(file, "index.html")];
  const pick = candidates.find((f) => existsSync(f) && statSync(f).isFile());
  if (!pick) { res.writeHead(404); return res.end("404"); }
  res.writeHead(200, { ...common(), "content-type": TYPES[extname(pick)] || "application/octet-stream", "cache-control": "no-store" });
  res.end(readFileSync(pick));
}).listen(port, "127.0.0.1", () => console.log(`http://127.0.0.1:${port}/`));
