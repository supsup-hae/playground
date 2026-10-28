// Usage: node click.js <projectDir> <out.png> <File.dc.html> <width> <text to click>...
const { chromium } = require('playwright');
const http = require('http'); const fs = require('fs'); const path = require('path');
const [dir, out, file, width, ...clicks] = process.argv.slice(2);
const shim = fs.readFileSync(path.join(__dirname, 'shim.js'));
const server = http.createServer((req, res) => {
  const name = path.basename(decodeURIComponent(req.url.split('?')[0]));
  if (name === 'support.js') { res.writeHead(200, { 'content-type': 'text/javascript' }); return res.end(shim); }
  const p = path.join(dir, name);
  if (!fs.existsSync(p)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }); res.end(fs.readFileSync(p));
});
server.listen(0, async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: Number(width), height: 900 } });
  page.on('pageerror', (e) => console.log('pageerror', e.message));
  await page.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  await page.goto(`http://127.0.0.1:${server.address().port}/${file}`);
  for (const c of clicks) { await page.locator(c).first().click(); await page.waitForTimeout(300); }
  await page.waitForTimeout(700);
  await page.screenshot({ path: out, fullPage: true });
  await browser.close(); server.close(); console.log('saved', out);
});
