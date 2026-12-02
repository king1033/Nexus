// Serves the built website with clean URLs.
import { createServer } from "node:http";
import { existsSync, readFileSync, statSync } from "node:fs";
import { extname, join, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(fileURLToPath(new URL("../../build/site/", import.meta.url)));
const legacySite = resolve(fileURLToPath(new URL("../", import.meta.url)));
const legacyShots = process.argv.includes("--legacy-shots");
const assetRoot = legacyShots ? legacySite : root;
if (!legacyShots && !existsSync(join(root, "index.html"))) {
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
  const rules = readFileSync(join(assetRoot, "_headers"), "utf8").split(/\n\s*\n/).find((b) => /^\/\*\s*$/m.test(b)) ?? "";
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
  // Keep the legacy demo available to the README screenshot script.
  //   /__shots?usage=35&ide=20&mode=ide
  if (legacyShots && path === "/__shots") {
    const html = readFileSync(join(legacySite, "index.html"), "utf8")
      .replaceAll('"/home/', '"/__shot-home/')
      .replace('<script src="/head.js"></script>',
        `<script src="/__shot.js?${url.searchParams}"></script>\n  <script src="/head.js"></script>\n  <link rel="stylesheet" href="/__shot.css" />`);
    res.writeHead(200, { ...common(), "content-type": TYPES[".html"], "cache-control": "no-store" });
    return res.end(html);
  }
  if (legacyShots && path === "/__shot.js") {
    const q = new URL(req.url, "http://x").searchParams;
    const steps = Object.fromEntries(["usage", "ide"].filter((k) => q.has(k)).map((k) => [k, Number(q.get(k))]));
    res.writeHead(200, { "content-type": TYPES[".js"], "cache-control": "no-store" });
    return res.end(`window.baoShot = ${JSON.stringify(steps)};
try { localStorage.setItem("baocode.lang", "en"); } catch {}
addEventListener("load", () => {
  ${q.get("mode") === "ide" ? 'document.getElementById("tbToIde")?.click();' : ""}
  document.getElementById("ideCtxClose")?.click();
  document.getElementById("desktopWindow")?.scrollIntoView({ block: "center" });
});
`);
  }
  if (legacyShots && path === "/__shot.css") {
    res.writeHead(200, { "content-type": TYPES[".css"], "cache-control": "no-store" });
    return res.end(`.hdr { display: none !important; }
#baocodeWindowMount { opacity: 1 !important; transform: none !important; filter: none !important; transition: none !important; }
html { scroll-behavior: auto !important; }
`);
  }
  const shotAsset = legacyShots && path.match(/^\/__shot-home\/([a-f0-9]{10}\.(?:css|js))$/);
  const file = shotAsset ? join(legacySite, "home", shotAsset[1]) : resolve(join(assetRoot, path));
  if (file !== assetRoot && !file.startsWith(assetRoot + sep)) { res.writeHead(403); return res.end(); }
  const candidates = file === assetRoot ? [join(file, "index.html")] : [file, `${file}.html`, join(file, "index.html")];
  const pick = candidates.find((f) => existsSync(f) && statSync(f).isFile());
  if (!pick) { res.writeHead(404); return res.end("404"); }
  res.writeHead(200, { ...common(), "content-type": TYPES[extname(pick)] || "application/octet-stream", "cache-control": "no-store" });
  res.end(readFileSync(pick));
}).listen(port, "127.0.0.1", () => console.log(`http://127.0.0.1:${port}/`));
