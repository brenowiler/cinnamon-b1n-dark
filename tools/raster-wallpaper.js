const { chromium } = require('playwright');
(async () => {
  const [svg, out] = process.argv.slice(2);
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 3840, height: 2160 }, deviceScaleFactor: 1 });
  await p.goto('file://' + svg);
  await p.screenshot({ path: out });
  await b.close();
})();
