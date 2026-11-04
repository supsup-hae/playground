// Usage: node shoot.js <projectDir> <outDir> <File.dc.html> [widths...] [--state '{"k":v}']
const { chromium } = require('playwright');
const http = require('http');
const fs = require('fs');
const path = require('path');

const [projectDir, outDir, file, ...rest] = process.argv.slice(2);
const stateIdx = rest.indexOf('--state');
const state = stateIdx >= 0 ? JSON.parse(rest[stateIdx + 1]) : null;
const widths = (stateIdx >= 0 ? rest.slice(0, stateIdx) : rest).map(Number);
const shim = fs.readFileSync(path.join(__dirname, 'shim.js'));

const server = http.createServer((req, res) => {
  const name = decodeURIComponent(req.url.split('?')[0]).replace(/^\//, '');
  if (name.endsWith('support.js')) { res.writeHead(200, { 'content-type': 'text/javascript' }); return res.end(shim); }
  const p = path.join(projectDir, path.basename(name));
  if (!fs.existsSync(p)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
  res.end(fs.readFileSync(p));
});

server.listen(0, async () => {
  const port = server.address().port;
  const browser = await chromium.launch();
  for (const w of widths.length ? widths : [1280, 820, 390]) {
    const page = await browser.newPage({ viewport: { width: w, height: 900 } });
    const errors = [];
    page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
    page.on('pageerror', (e) => errors.push(e.message));
    await page.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
    await page.goto(`http://127.0.0.1:${port}/${file}`);
    if (state) await page.evaluate((s) => window.__dc.setState(s), state);
    await page.waitForTimeout(900);
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
    const tag = state ? '-s' : '';
    await page.screenshot({ path: path.join(outDir, `${file.replace('.dc.html', '')}-${w}${tag}.png`), fullPage: true });
    console.log(`${file} @${w}: horizontal overflow ${overflow}px${errors.length ? ', errors: ' + errors.join(' | ') : ''}`);
    await page.close();
  }
  await browser.close();
  server.close();
});
