// Usage: node audit.js <projectDir> <out.json> <File.dc.html>...
// 화면마다 1280/390 폭에서 렌더하고 터치 영역, 글자 대비, 이름 없는 버튼, 글자 크기, 애니메이션을 모은다.
const { chromium } = require('playwright');
const http = require('http'); const fs = require('fs'); const path = require('path');
const [dir, out, ...files] = process.argv.slice(2);
const shim = fs.readFileSync(path.join(__dirname, 'shim.js'));
const server = http.createServer((req, res) => {
  const name = path.basename(decodeURIComponent(req.url.split('?')[0]));
  if (name === 'support.js') { res.writeHead(200, { 'content-type': 'text/javascript' }); return res.end(shim); }
  const p = path.join(dir, name);
  if (!fs.existsSync(p)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }); res.end(fs.readFileSync(p));
});

function inPage() {
  const parse = (c) => {
    const m = c && c.match(/rgba?\(([^)]+)\)/);
    if (!m) return null;
    const [r, g, b, a = '1'] = m[1].split(/[ ,/]+/).filter(Boolean);
    return [Number(r), Number(g), Number(b), Number(a)];
  };
  const lum = ([r, g, b]) => {
    const f = (v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); };
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
  };
  const ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); };
  const bgOf = (el) => {
    for (let e = el; e; e = e.parentElement) {
      const cs = getComputedStyle(e);
      if (cs.backgroundImage && cs.backgroundImage.includes('gradient')) {
        const m = cs.backgroundImage.match(/rgba?\([^)]+\)/g);
        if (m) { const c = parse(m[m.length - 1]); if (c && c[3] > 0.5) return c; }
      }
      const c = parse(cs.backgroundColor);
      if (c && c[3] > 0.5) return c;
    }
    return [18, 18, 18, 1];
  };
  const hidden = (el) => !!el.closest('[aria-hidden="true"]');
  const visible = (el) => { const r = el.getBoundingClientRect(); const cs = getComputedStyle(el); return r.width > 0 && r.height > 0 && cs.visibility !== 'hidden' && cs.display !== 'none'; };
  const opacityChain = (el) => { let o = 1; for (let e = el; e; e = e.parentElement) o *= Number(getComputedStyle(e).opacity); return o; };
  const desc = (el) => (el.getAttribute('aria-label') || el.textContent || el.tagName).trim().replace(/\s+/g, ' ').slice(0, 40);

  const contrast = []; const sizes = {}; const fams = {};
  for (const el of document.querySelectorAll('body *')) {
    const own = [...el.childNodes].filter((n) => n.nodeType === 3 && n.textContent.trim()).map((n) => n.textContent.trim()).join(' ');
    if (!own || !visible(el) || hidden(el)) continue;
    const cs = getComputedStyle(el);
    const fs = parseFloat(cs.fontSize); const fw = Number(cs.fontWeight);
    sizes[fs] = (sizes[fs] || 0) + 1;
    const fam = cs.fontFamily.split(',')[0].replace(/['"]/g, ''); fams[fam] = (fams[fam] || 0) + 1;
    if (opacityChain(el) < 0.6) continue; // 일부러 흐리게 한 비활성 영역은 따로 본다
    const fg = parse(cs.color); const bg = bgOf(el);
    if (!fg) continue;
    const r = ratio(fg, bg);
    const large = fs >= 24 || (fs >= 18.66 && fw >= 700);
    const need = large ? 3 : 4.5;
    if (r < need) contrast.push({ text: own.slice(0, 30), fs, color: cs.color, bg: 'rgb(' + bg.slice(0, 3).join(',') + ')', ratio: Math.round(r * 100) / 100, need, strike: cs.textDecorationLine.includes('line-through') });
  }

  const targets = []; const unnamed = [];
  const inter = [...document.querySelectorAll('button, a, input, select, [role=option], [role=radio], [role=tab], [tabindex]')]
    .concat([...document.querySelectorAll('body *')].filter((e) => getComputedStyle(e).cursor === "pointer" && !e.closest("button") && getComputedStyle(e.parentElement).cursor !== "pointer"));
  const seen = new Set();
  for (const el of inter) {
    if (seen.has(el) || !visible(el)) continue; seen.add(el);
    if (el.closest('[role=status]')) continue; // 저장 팝업 배경
    const r = el.getBoundingClientRect();
    const af = getComputedStyle(el, '::after'); const hit = af.content !== 'none' && af.position === 'absolute';
    targets.push({ name: desc(el), w: Math.round(Math.max(r.width, hit ? parseFloat(af.width) : 0)), h: Math.round(Math.max(r.height, hit ? parseFloat(af.height) : 0)), tag: el.tagName.toLowerCase(), focusable: el.tabIndex >= 0 });
    if ((el.tagName === 'BUTTON') && !el.textContent.trim() && !el.getAttribute('aria-label') && !el.getAttribute('title')) unnamed.push(el.outerHTML.slice(0, 120));
  }
  const anims = {};
  for (const el of document.querySelectorAll('body *')) {
    const cs = getComputedStyle(el);
    if (cs.animationName && cs.animationName !== 'none') {
      const key = cs.animationName.replace(/[AB]$/, '') + ' ' + cs.animationDuration + ' ' + cs.animationTimingFunction;
      anims[key] = (anims[key] || 0) + 1;
    }
    if (cs.transitionProperty === 'all' && cs.transitionDuration !== '0s') anims['TRANSITION-ALL ' + el.tagName] = (anims['TRANSITION-ALL ' + el.tagName] || 0) + 1;
  }
  const h = [...document.querySelectorAll('h1,h2,h3')].map((e) => e.tagName + ':' + e.textContent.trim().slice(0, 20));
  const scrollX = document.documentElement.scrollWidth > window.innerWidth + 1;
  return { contrast, sizes, fams, targets, unnamed, anims, headings: h, scrollX, title: document.title };
}

server.listen(0, async () => {
  const browser = await chromium.launch();
  const result = {};
  for (const file of files) {
    for (const width of [1280, 390]) {
      const page = await browser.newPage({ viewport: { width, height: 900 } });
      const errs = [];
      page.on('pageerror', (e) => errs.push(e.message));
      await page.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
      await page.goto(`http://127.0.0.1:${server.address().port}/${file}`);
      await page.waitForTimeout(1500);
      const r = await page.evaluate(inPage);
      r.errors = errs;
      result[file + '@' + width] = r;
      await page.close();
    }
  }
  fs.writeFileSync(out, JSON.stringify(result, null, 1));
  await browser.close(); server.close(); console.log('saved', out);
});
