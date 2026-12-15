const fs = require("node:fs");
const vm = require("node:vm");

for (const file of ["index.html", "messenger.html", "performance.html"]) {
  const html = fs.readFileSync(file, "utf8");
  const blocks = [...html.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script>/gi)]
    .map(match => match[1])
    .filter(code => code.trim());

  if (!blocks.length) throw new Error("No inline JavaScript found in " + file);
  blocks.forEach((code, index) => {
    new vm.Script(code, { filename: file + "#inline-" + (index + 1) });
  });
  console.log("✓ " + file + ": " + blocks.length + " inline script(s) passed syntax check");
}

const performanceCode = fs.readFileSync("performance-lite.js", "utf8");
new vm.Script(performanceCode, { filename: "performance-lite.js" });
console.log("✓ performance-lite.js: syntax check passed");
