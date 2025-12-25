import fs from "node:fs";
import path from "node:path";

const API = process.env.VITE_API_BASE_URL || "http://localhost:7000";
const outFile = path.resolve("src/api/schema.d.ts");

const res = await fetch(`${API}/openapi.json`);
if (!res.ok) {
  console.error(`[err] failed to fetch openapi: ${res.status} ${res.statusText}`);
  process.exit(1);
}
const schema = await res.json();

const { default: openapiTS } = await import("openapi-typescript");
const dts = await openapiTS(schema, { exportType: true });

fs.mkdirSync(path.dirname(outFile), { recursive: true });
fs.writeFileSync(outFile, dts);
console.log(`[ok] wrote: ${outFile}`);
