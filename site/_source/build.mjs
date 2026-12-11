// Builds only the Nexus product pages and their assets into build/site.
import { createHash } from "node:crypto";
import { copyFileSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const site = dirname(here);
const dist = join(site, "..", "build", "site");
// Files for the download pages and shared website assets. BaoCode source
// pages, feeds and launch routes are deliberately not part of this output.
const staticFiles = [
  "download.html", "zh/download.html", "head.js", "style.css", "icon.png",
  "assets/logo.svg", "assets/theme-auto.svg", "assets/theme-light.svg",
  "assets/theme-dark.svg", "assets/nexus-windows-workbench.webp",
];
const template = readFileSync(join(here, "home.html"), "utf8");
const block = /\s*<script type="application\/json" id="i18n">([\s\S]*?)<\/script>/;
const words = JSON.parse(template.match(block)[1]);
const page = template.replace(block, "");

const escapeText = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
const escapeAttr = (s) => escapeText(s).replace(/"/g, "&quot;");

function make(lang) {
  const dict = words[lang];
  const zh = lang === "zh";
  let html = page;
  const missing = new Set();

  html = html.replace(/<html lang="[^"]*">/, `<html lang="${zh ? "zh-CN" : "en"}">`);
  html = html.replace(/<title>[^<]*<\/title>/, `<title>${escapeText(dict.title)}</title>`);
  html = html.replace("<!-- build:head -->", [
    `<meta name="description" content="${escapeAttr(dict.metaDesc)}" />`,
    `  <link rel="alternate" hreflang="en" href="/" />`,
    `  <link rel="alternate" hreflang="zh" href="/zh/" />`,
  ].join("\n"));

  // Words: an element's text (it holds no other element), then attributes.
  html = html.replace(/(<([a-z0-9]+)\b[^>]*\bdata-i18n="([^"]+)"[^>]*>)([^<]*)(<\/\2>)/g, (all, open, tag, key, text, close) => {
    if (dict[key] === undefined) { missing.add(key); return all; }
    return open + escapeText(dict[key]) + close;
  });
  html = html.replace(/<[a-z0-9]+\b[^>]*\bdata-i18n-attr="([^"]+)"[^>]*>/g, (tag, spec) => {
    for (const pair of spec.split(";")) {
      const [attr, key] = pair.split(":");
      if (dict[key] === undefined) { missing.add(key); continue; }
      tag = tag.replace(new RegExp(`\\b${attr}="[^"]*"`), `${attr}="${escapeAttr(dict[key])}"`);
    }
    return tag;
  });
  if (missing.size) throw new Error(`${lang}: no words for ${[...missing].join(", ")}`);

  // Links: home, the other language, and the site's pages in this one.
  html = html.replaceAll('href="/" data-home', `href="${zh ? "/zh/" : "/"}"`);
  html = html.replace(/<a class="lang" href="\/" hreflang="en" lang="en" data-lang-link>/,
    zh ? '<a class="lang" href="/" hreflang="en" lang="en">' : '<a class="lang" href="/zh/" hreflang="zh" lang="zh-CN">');
  if (zh) html = html.replace(/href="\/(download|changelog)([#"])/g, 'href="/zh/$1$2');

  return html;
}

// The homepage uses local scripts and styles with content-hashed URLs.
const resources = new Map();
const hashed = (text, ext) => {
  const name = `/home/${createHash("sha256").update(text).digest("hex").slice(0, 10)}.${ext}`;
  resources.set(name.slice(1), text);
  return name;
};
function ownFiles(html) {
  html = html.replace(/<style>([\s\S]*?)<\/style>/g, (all, css) => `<link rel="stylesheet" href="${hashed(css, "css")}" />`);
  return html.replace(/<script>([\s\S]*?)<\/script>/g, (all, js) => `<script src="${hashed(js, "js")}"></script>`);
}

for (const [lang, file] of [["en", "index.html"], ["zh", "zh/index.html"]]) {
  const html = ownFiles(make(lang));
  if (/<script>|<style>|https:\/\/(code\.iconify|cdn\.jsdelivr)/.test(html)) {
    throw new Error(`${file}: homepage assets were not bundled`);
  }
  resources.set(file, html);
}

// Clean the generated output so files from older builds are no longer served.
rmSync(dist, { recursive: true, force: true });
for (const file of staticFiles) {
  const target = join(dist, file);
  mkdirSync(dirname(target), { recursive: true });
  copyFileSync(join(site, file), target);
}
copyFileSync(join(here, "changelog-en.html"), join(dist, "changelog.html"));
copyFileSync(join(here, "changelog-zh.html"), join(dist, "zh", "changelog.html"));
copyFileSync(join(here, "headers"), join(dist, "_headers"));
for (const [file, text] of resources) {
  const target = join(dist, file);
  mkdirSync(dirname(target), { recursive: true });
  writeFileSync(target, text);
}
console.log("Built build/site");
