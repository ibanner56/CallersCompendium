// node render.js OUTDIR : writes title.png and end.png (1920x1080) from cards.html.
const { chromium } = require('playwright');
const path = require('path');
(async () => {
  const out = process.argv[2] || '.';
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1920, height: 1080 } });
  for (const card of ['title', 'end']) {
    await p.goto('file://' + path.join(__dirname, 'cards.html') + '?card=' + card);
    await p.evaluate(() => document.fonts.ready);
    await p.waitForTimeout(300);
    await p.screenshot({ path: path.join(out, card + '.png') });
  }
  await b.close();
})();
