const { chromium } = require('playwright');
const http = require('http'); const fs = require('fs'); const path = require('path');
const [dir, file, width, expr] = process.argv.slice(2);
const shim = fs.readFileSync(path.join(__dirname, 'shim.js'));
const server = http.createServer((req, res) => {
  const name = path.basename(decodeURIComponent(req.url.split('?')[0]));
  if (name === 'support.js') { res.writeHead(200, { 'content-type': 'text/javascript' }); return res.end(shim); }
  res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }); res.end(fs.readFileSync(path.join(dir, name)));
});
server.listen(0, async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: Number(width), height: 900 } });
  await page.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  await page.goto(`http://127.0.0.1:${server.address().port}/${file}`);
  await page.waitForTimeout(1500);
  console.log(JSON.stringify(await page.evaluate(expr), null, 1));
  await browser.close(); server.close();
});
