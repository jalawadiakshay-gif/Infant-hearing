// Renders an SVG to PNG with sharp (taken from the admin dashboard's node_modules).
// Usage: node branding/render.mjs <in.svg> <out.png> <width> [height]
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import path from "node:path";

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(path.join(here, "..", "admin_dashboard", "package.json"));
const sharp = require("sharp");

const [, , input, output, width = "512", height = width] = process.argv;
const w = Number(width);
const h = Number(height);
await sharp(input, { density: Math.min(2400, Math.max(72, Math.round((72 * Math.max(w, h)) / 256))) })
  .resize(w, h, { fit: "contain", background: { r: 0, g: 0, b: 0, alpha: 0 } })
  .png()
  .toFile(output);
