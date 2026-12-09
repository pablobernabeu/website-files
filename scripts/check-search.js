// Usage: node scripts/check-search.js <built site>, after hugo --minify --destination <built site>.
// Runs the queries below through the site search and fails if an expected page is not near the top.
//
// The search code is the site's own (themes/hugo-academic/assets/js/academic-search.js),
// run on the built /search-text.json with the copy of MiniSearch the pages load, so
// that a change to the search, its settings or the indexed text can be checked for
// regressions before it is deployed. Each case names the pages that should be among
// the first `within` results, or none for a query that no page should match.
"use strict";

const fs = require("fs");
const path = require("path");

const CASES = [
  { query: "maxeval", expect: ["/2023/faqs-on-mixed-effects-models/"], within: 1 },
  { query: "lme4 convergence", expect: ["/2023/how-to-visually-assess-the-convergence-of-a-mixed-effects-model-by-plotting-various-optimizers/"] },
  { query: "large language models", expect: ["/2026/you-shall-know-a-word-by-the-company-it-keeps/", "/2026/reproducible-research-with-generative-ai/"] },
  { query: "ChatGPT", expect: ["/2026/reproducible-research-with-generative-ai/", "/2025/speech-transcription-python/"] },
  { query: "Bayesian", expect: ["/2022/bayesian-workflow-prior-determination-predictive-checks-and-sensitivity-analyses/"] },
  { query: "power analysis", expect: ["/2023/ggplotting-power-curves-from-simr-package/"] },
  { query: "vision language", expect: ["/publication/language-vision-conceptual-processing/"], within: 1 },
  { query: "Dutch norms", expect: ["/publication/dutch-modality-exclusivity-norms-for-336-properties-and-411-concepts/"] },
  { query: "transcription", expect: ["/software/secure-local-hpc-speech-transcription/"] },
  { query: "Gemini", expect: ["/presentation/scaling-systematic-reviews-a-solo-researchers-workflow-with-gemini/", "/2025/speech-transcription-python/"] },
  { query: "mixed efects", expect: ["/2023/faqs-on-mixed-effects-models/"] },
  { query: "bayesain", expect: ["/2022/bayesian-workflow-prior-determination-predictive-checks-and-sensitivity-analyses/"] },
  // The thesis page says 'doctoral', not 'PhD', so the two home-page sections that
  // have both words come first.
  { query: "PhD thesis", expect: ["/publication/pablo-bernabeu-2022-phd-thesis/"] },
  { query: "scopusflow", expect: ["/software/scopusflow/", "/2026/scopusflow-a-literature-search-you-can-rerun/"] },
  { query: "allFit", expect: ["/2023/a-new-function-to-plot-convergence-diagnostics-from-lme4-allfit/"] },
  { query: "jsPsych", expect: ["/2024/how-to-end-trial-after-timeout-in-jspsych/"] },
  { query: "EEG triggers", expect: ["/2023/an-inline-script-for-opensesame-to-send-eeg-triggers-via-serial-port/"], within: 1 },
  { query: "interaction plot", expect: ["/2022/plotting-two-way-interactions-from-mixed-effects-models-using-ten-or-six-bins/"], within: 5 },
  { query: "R package to download Scopus records", expect: ["/software/scopusflow/"] },
  { query: "how to reduce noise in EEG recordings", expect: ["/2020/event-related-potentials-why-and-how-i-used-them/"] },
  { query: "Machler", expect: ["/2026/publications-that-used-allfit-to-compare-optimisers/"] },
  // Only home-page sections have every word: they come before pages with some.
  { query: "teaching assistant", expect: ["/#teaching-supervision"], within: 1 },
  { query: "research assistant Lancaster", expect: ["/#funding-awards"], within: 1 },
  // A word found only on the home page, with a typing error too large to forgive.
  { query: "Bodleian lirbary", expect: ["/#funding-awards"], within: 1 },
  // Only a dashboard outside the search mentions Turnstile, so nothing should match.
  { query: "Turnstile", expect: [] }
];

function main() {
  const site = process.argv[2];
  if (!site || !fs.existsSync(path.join(site, "search-text.json"))) {
    console.error("Usage: node scripts/check-search.js <built site>");
    process.exit(2);
  }
  const vendor = path.join(site, "vendor", "minisearch");
  const versions = fs.readdirSync(vendor);
  const MiniSearch = require(path.resolve(vendor, versions[versions.length - 1], "umd", "index.min.js"));
  const core = require(path.join(__dirname, "..", "themes", "hugo-academic", "assets", "js", "academic-search.js"));
  const docs = JSON.parse(fs.readFileSync(path.join(site, "search-text.json"), "utf8"));

  let start = process.hrtime.bigint();
  const index = core.createIndex(MiniSearch);
  core.addDocuments(index, docs);
  const ms = () => Number(process.hrtime.bigint() - start) / 1e6;
  console.log(`MiniSearch ${versions[versions.length - 1]}, ${docs.length} entries, index built in ${ms().toFixed(0)} ms\n`);

  let failures = 0;
  for (const c of CASES) {
    start = process.hrtime.bigint();
    const found = core.search(index, docs, c.query, MiniSearch);
    const took = ms();
    const top = found.results.map((r) => r.doc.relpermalink);
    const within = c.within || 3;
    const ok = c.expect.length
      ? c.expect.every((p) => top.slice(0, within).includes(p))
      : top.length === 0;
    if (!ok) failures++;
    const note = found.allWords ? "" : found.complete ? `, any word after ${found.complete} with every word` : ", any word";
    console.log(`${ok ? "ok  " : "FAIL"} '${c.query}': ${top.length} results${note}, ${took.toFixed(1)} ms`);
    found.results.slice(0, 5).forEach((r, i) => {
      const mark = c.expect.includes(r.doc.relpermalink) ? "*" : " ";
      console.log(`     ${mark}${i + 1}. ${r.doc.title}  ${r.doc.relpermalink}`);
    });
    if (!ok) {
      c.expect.filter((p) => !top.slice(0, within).includes(p)).forEach((p) => {
        console.log(`      expected within the first ${within}: ${p} (rank ${top.indexOf(p) + 1 || "none"})`);
      });
      if (!c.expect.length) console.log("      expected no results");
    }
  }
  console.log(`\n${CASES.length - failures} of ${CASES.length} queries as expected.`);
  process.exit(failures ? 1 : 0);
}

main();
