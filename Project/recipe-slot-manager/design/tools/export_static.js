// Usage: node export_static.js <canvasDir> <outDir> <width> <File.dc.html>...
//   상태 하나를 뽑을 때: CLICKS='["button[aria-haspopup=listbox]"]' WAIT=1500 SUFFIX=menu node export_static.js canvas out 1280 SlotsScreen.dc.html
//   CLICKS 는 차례로 누를 Playwright 선택자(JSON 배열), WAIT 은 누른 뒤 기다릴 ms, SUFFIX 는 파일 이름 끝.
// 보드를 브라우저에서 열어 움직임이 끝난 모습으로 고정한 뒤, 스크립트 없는 정적 HTML(와 확인용 PNG)로 저장한다.
// Figma MCP 의 html_to_figma 에 그대로 보낼 수 있다(README "Figma 로 옮기기").
// - 아이콘 SVG 는 SVG 이미지(data:)로 바꾼다. 변환기가 인라인 SVG 의 viewBox 를 크기에 맞추지 못한다.
// - 원뿔 그라데이션 다이얼과 그라데이션·잘라내기 SVG 는 2배 그림으로 바꾼다. 변환기가 그리지 못한다.
const { chromium } = require('playwright');
const http = require('http'); const fs = require('fs'); const path = require('path');
const [dir, outDir, width, ...files] = process.argv.slice(2);
const clicks = JSON.parse(process.env.CLICKS || '[]');
const wait = Number(process.env.WAIT || 4000);
const suffix = process.env.SUFFIX ? '-' + process.env.SUFFIX : '';

const shim = fs.readFileSync(path.join(__dirname, 'shim.js'));
const server = http.createServer((req, res) => {
  const name = path.basename(decodeURIComponent(req.url.split('?')[0]));
  if (name === 'support.js') { res.writeHead(200, { 'content-type': 'text/javascript' }); return res.end(shim); }
  const p = path.join(dir, name);
  if (!fs.existsSync(p) || !fs.statSync(p).isFile()) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }); res.end(fs.readFileSync(p));
});
fs.mkdirSync(outDir, { recursive: true });
// 이 컴퓨터에서만 열리게 127.0.0.1 에만 묶는다.
server.listen(0, '127.0.0.1', async () => {
  // 도중에 실패해도 브라우저와 서버를 닫고 실패로 끝낸다.
  let browser;
  try {
    browser = await chromium.launch();
    for (const file of files) {
      const page = await browser.newPage({ viewport: { width: Number(width), height: 900 }, deviceScaleFactor: 2 });
      page.on('pageerror', (e) => console.log(file, 'pageerror', e.message));
      await page.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
      const response = await page.goto(`http://127.0.0.1:${server.address().port}/${file}`);
      // 없는 보드(404)를 빈 문서로 저장하지 않는다.
      if (!response || !response.ok()) throw new Error(`${file}: HTTP ${response ? response.status() : '응답 없음'}`);
      if (clicks.length) await page.waitForTimeout(1500);
      for (const c of clicks) { await page.locator(c).first().click(); await page.waitForTimeout(300); }
      await page.waitForTimeout(wait);
      // 1) 움직임을 끝난 모습으로 고정한다.
      await page.evaluate(() => {
        for (const a of document.getAnimations()) {
          try { const t = a.effect.getComputedTiming(); if (t.iterations !== Infinity) a.finish(); else a.pause(); } catch (e) {}
        }
      });
      // 2) SVG 색을 계산된 값으로 채우고(Figma 변환기는 currentColor 를 풀지 못한다),
      //    요소가 많거나 돌린 SVG(다이얼·마크)는 그림으로 바꿀 표시를 한다.
      const rasterCount = await page.evaluate(() => {
        for (const el of document.querySelectorAll('svg, svg *')) {
          const cs = getComputedStyle(el);
          if (cs.fill && cs.fill !== 'none') el.setAttribute('fill', cs.fill);
          if (cs.stroke && cs.stroke !== 'none') el.setAttribute('stroke', cs.stroke);
        }
        let n = 0;
        const mark = (el) => {
          if (el.closest('[data-raster]') || el.querySelector('[data-raster]')) return;
          const r = el.getBoundingClientRect();
          if (r.width > 0 && r.height > 0) el.setAttribute('data-raster', String(n++));
        };
        // 원뿔 그라데이션·회전 기준점으로 그린 다이얼은 다이얼 통째로 그림으로 바꾼다.
        for (const el of document.querySelectorAll('[style*="conic-gradient"]')) {
          // Inside an SVG (e.g. a foreignObject in the Google mark), rasterize the outermost SVG instead.
          let svg = el.closest('svg');
          while (svg && svg.parentElement && svg.parentElement.closest('svg')) svg = svg.parentElement.closest('svg');
          mark(svg || el.closest('[role="slider"]') || el.parentElement);
        }
        // 그라데이션·잘라내기·요소가 많은 SVG(마크·지도)도 그림으로 바꾼다.
        for (const svg of document.querySelectorAll('svg')) {
          if (svg.parentElement.closest('svg')) continue;
          if (svg.querySelectorAll('*').length > 8 || svg.querySelector('defs, clipPath, linearGradient, radialGradient, mask, filter, [transform]')) mark(svg);
        }
        return n;
      });
      const rasters = [];
      for (let i = 0; i < rasterCount; i++) {
        const buf = await page.locator(`[data-raster="${i}"]`).screenshot({ omitBackground: true });
        rasters.push(buf.toString('base64'));
      }
      await page.evaluate((rasters) => {
        rasters.forEach((b64, i) => {
          const el = document.querySelector(`[data-raster="${i}"]`);
          const r = el.getBoundingClientRect();
          const img = document.createElement('img');
          img.src = 'data:image/png;base64,' + b64;
          const keep = el.tagName.toLowerCase() === 'svg' ? (el.getAttribute('style') || '') : '';
          img.setAttribute('style', keep + `;width:${r.width}px;height:${r.height}px;display:block;flex:0 0 auto`);
          if (el.getAttribute('role') === 'slider') img.setAttribute('alt', el.getAttribute('aria-label') || '');
          el.replaceWith(img);
        });
        // 남은 아이콘 SVG 는 SVG 이미지로 바꾼다(Figma 에서 크기에 맞는 벡터가 된다).
        for (const svg of document.querySelectorAll('svg')) {
          if (svg.parentElement.closest('svg')) continue;
          const r = svg.getBoundingClientRect();
          const copy = svg.cloneNode(true);
          copy.setAttribute('xmlns', 'http://www.w3.org/2000/svg');
          copy.setAttribute('width', String(r.width));
          copy.setAttribute('height', String(r.height));
          copy.removeAttribute('style');
          const img = document.createElement('img');
          img.src = 'data:image/svg+xml;base64,' + btoa(unescape(encodeURIComponent(copy.outerHTML)));
          img.setAttribute('style', (svg.getAttribute('style') || '') + `;width:${r.width}px;height:${r.height}px;display:block`);
          svg.replaceWith(img);
        }
      }, rasters);
      const html = await page.evaluate((w) => {
        // 계산된 transform·opacity 를 인라인으로 옮겨 움직임 없이도 같은 모습이 되게 한다.
        for (const el of document.querySelectorAll('*')) {
          const cs = getComputedStyle(el);
          if (cs.animationName && cs.animationName !== 'none') {
            el.style.opacity = cs.opacity;
            if (cs.transform && cs.transform !== 'none') el.style.transform = cs.transform;
            if (el instanceof SVGElement && cs.fill) el.style.fill = cs.fill;
            el.style.color = cs.color;
            el.style.animation = 'none';
          }
        }
        document.querySelectorAll('script, link[rel=stylesheet], helmet > link').forEach((s) => s.remove());
        const style = document.createElement('style');
        style.textContent = `*{animation:none!important;transition:none!important}
  body{font-family:Inter,'Noto Sans KR',sans-serif}
  [style*="-apple-system"]{font-family:Inter,'Noto Sans KR',sans-serif!important}`;
        document.head.appendChild(style);
        document.body.style.width = w + 'px';
        return '<!doctype html>\n' + document.documentElement.outerHTML;
      }, Number(width));
      const out = path.join(outDir, file.replace('.dc.html', `-${width}${suffix}.html`));
      fs.writeFileSync(out, html);
      await page.screenshot({ path: out.replace('.html', '.png'), fullPage: true });
      console.log('saved', out, Math.round(html.length / 1024) + 'KB');
      await page.close();
    }
  } catch (e) {
    console.error(e.message);
    process.exitCode = 1;
  } finally {
    if (browser) await browser.close();
    server.close();
  }
});
