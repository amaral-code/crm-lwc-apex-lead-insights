// Lê a saída de `sf apex run --json` do custo_e_falhas.apex e grava medicoes/custo.json.
// sf apex run -f scripts/apex/custo_e_falhas.apex -o novatech --json > run.json && node scripts/custo.mjs run.json
import { readFileSync, writeFileSync } from "node:fs";

const j = JSON.parse(readFileSync(process.argv[2], "utf8"));
if (!j.result?.success) {
  console.error(j.result?.compileProblem || j.result?.exceptionMessage || j.message);
  process.exit(1);
}
const linha = j.result.logs.split("\n").find((l) => l.includes("USER_DEBUG") && l.includes("RESULTADO {"));
const r = JSON.parse(linha.slice(linha.indexOf("RESULTADO {") + 10));
const t = [...r.componente_cpu_ms].sort((a, b) => a - b);
r.componente = { chamadas: t.length, mediana_cpu_ms: t[Math.floor(t.length / 2)], p95_cpu_ms: t[Math.ceil(t.length * 0.95) - 1], max_cpu_ms: t.at(-1) };
writeFileSync("medicoes/custo.json", JSON.stringify(r, null, 2) + "\n");
console.log(JSON.stringify(r, null, 2));
