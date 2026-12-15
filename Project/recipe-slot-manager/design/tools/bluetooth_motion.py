"""Builds BtMotion.dc.html: the Bluetooth backup flow (phase 7a) played on
one phone, in the same form as the other motion boards (FinalWait ...).

The phone plays a whole run: press [받기], the sheet slides up, the five
step rows rise in a wave, the camera bar name rolls in, the pairing help
opens, the byte count rolls, then success or a failure. Scenario, speed
and two motion choices (what moves while receiving, the line between the
steps) are picked on the right; the moment that is playing is lit there.

Only the app's motion vocabulary is used (design/README.md): open 440 ms,
close 300 ms, fade 200 ms, press 120 ms to 98 %, the wave 0/30/55/75/90 ms
rising 8 px, the breathing dot 1.6 s, values rolling up in 200 ms, a card
that arrives at 96 % with blur, the ease and spring curves.

The still parts of the screen are the 412x900 capture pieces in bt/
(made by bluetooth_flow.py). Step times are shortened for viewing.

With --index, puts BtMotion first on the page "bluetooth" (x 0) and moves
BtEntry and BtEnd to the right.

Usage:
    python3 tools/bluetooth_motion.py <canvas dir> [--index]
"""
import json
import os
import sys

from wide_choices import C

EASE = 'cubic-bezier(.22,1,.36,1)'
SPRING = 'cubic-bezier(.34,1.56,.64,1)'

CHECK = 'M40 136l56 56 120-120'
WARN = '<circle cx="128" cy="128" r="96"/><path d="M128 80v56"/><circle cx="128" cy="172" r="8" fill="currentColor"/>'
BT = 'M72 80l112 96-56 48V32l56 48L72 176'


def svg(inner, size, width=16, cls=''):
    return (f'<svg class="{cls}" width="{size}" height="{size}" viewBox="0 0 256 256" aria-hidden="true" fill="none" '
            f'stroke="currentColor" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round">{inner}</svg>')


def k(ms):
    return f'calc({ms}ms * var(--k))'


ROLL = ''.join(
    f'@keyframes roll{n}{{from{{opacity:0;transform:translateY(60%)}}to{{opacity:1;transform:none}}}}\n'
    f'.t{n}{{animation:roll{n} {k(200)} {EASE} both}}\n'
    f'@keyframes rise{n}{{from{{opacity:0;transform:translateY(8px)}}to{{opacity:1;transform:none}}}}\n'
    f'.w{n} .st{{animation:rise{n} {k(300)} {EASE} both;animation-delay:calc(var(--d) * var(--k))}}\n'
    for n in (0, 1))

CSS = f"""
body{{margin:0;background:#0E0D0C;word-break:keep-all;overflow-wrap:break-word;-webkit-font-smoothing:antialiased}}
.page{{width:1920px;padding:40px 48px 56px;box-sizing:border-box;color:{C['text']};font-family:-apple-system,'Noto Sans KR',sans-serif}}
.top{{display:flex;align-items:flex-end;justify-content:space-between;gap:24px;margin-bottom:28px}}
.eyebrow{{font:600 13px 'Barlow Condensed',sans-serif;letter-spacing:.24em;color:{C['accent']}}}
.title{{font:700 60px/1 'Barlow Condensed',sans-serif;margin:6px 0 0}}
.title small{{font-size:.42em;color:{C['muted']};font-weight:500;margin-left:14px;font-family:-apple-system,'Noto Sans KR',sans-serif}}
.lede{{max-width:640px;font-size:14px;line-height:22px;color:{C['muted']};margin:0}}
.lede b{{color:{C['text']};font-weight:600}}
.grid{{display:grid;grid-template-columns:500px minmax(0,1fr);gap:40px;align-items:start}}
.stagewrap{{border-radius:20px;background:radial-gradient(ellipse 80% 60% at 50% 30%,#26241F,#141311 70%);border:1px solid #2A2826;padding:28px 0;display:flex;justify-content:center}}
.phone{{position:relative;width:412px;height:900px;border-radius:32px;border:1px solid {C['strong']};background:{C['bg']};overflow:hidden;box-shadow:0 30px 80px rgba(0,0,0,.55)}}
.screen{{position:absolute;inset:0}}
.stack{{position:absolute;inset:0;display:flex;flex-direction:column}}
.stack>img{{display:block;width:412px;flex:none}}
.navbar{{position:absolute;left:0;bottom:0;width:412px;height:68px;display:block}}
.cbar{{position:absolute;left:60px;top:10px;width:270px;height:40px;background:{C['bg']};display:flex;align-items:center;gap:29px;padding-left:12px;box-sizing:border-box}}
.cdot{{width:8px;height:8px;border-radius:50%;background:{C['faint']};transition:background-color {k(200)}}}
.cdot.pulse{{background:{C['text']};animation:breathe {k(1600)} {EASE} infinite}}
.roll{{display:inline-flex;overflow:hidden;height:24px;align-items:center}}
.roll .v{{display:inline-block;white-space:nowrap}}
.cname{{font-size:14px;font-weight:700;color:{C['muted']}}}
.cname.on{{font:700 16px 'Barlow Condensed',sans-serif;color:{C['text']};letter-spacing:.02em}}
.cname.on i{{font:400 12px -apple-system,'Noto Sans KR',sans-serif;color:{C['muted']};font-style:normal;margin-left:8px;letter-spacing:0}}
.ecard{{margin:4px 16px 12px;height:64px;display:flex;align-items:center;gap:12px;padding:0 8px 0 14px;border:1px solid {C['line']};border-radius:8px;background:{C['surface']};flex:none}}
.ecard .ic{{color:{C['muted']};display:grid}}
.ecard .tx{{flex:1;display:flex;flex-direction:column;gap:2px;min-width:0}}
.ecard .tx b{{font-size:16px;font-weight:600}}
.ecard .tx .roll{{height:18px}}
.ecard .tx small{{font-size:12px;color:{C['muted']}}}
.pill{{appearance:none;height:40px;padding:0 16px;border-radius:999px;border:1px solid {C['strong']};background:transparent;color:{C['text']};font:500 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;transition:transform {k(200)} {SPRING}}}
.pill.f{{background:{C['plate']};color:{C['plateText']};border-color:{C['plate']};font-weight:600}}
.pill.g{{border-color:transparent;color:{C['muted']}}}
.pill.down,.pill:active{{transform:scale(.98);transition:transform {k(120)} {EASE}}}
.scrim{{position:absolute;inset:0;background:rgba(11,10,9,.62);opacity:0;pointer-events:none;transition:opacity {k(200)} {EASE}}}
.open .scrim{{opacity:1}}
.sheet{{position:absolute;left:0;right:0;bottom:0;background:{C['surface']};border-radius:16px 16px 0 0;border-top:1px solid {C['line']};padding:8px 16px 24px;transform:translateY(105%);transition:transform {k(300)} {EASE}}}
.open .sheet{{transform:none;transition-duration:{k(440)}}}
.grab{{width:40px;height:4px;border-radius:2px;background:{C['strong']};margin:0 auto 16px}}
.sheet h3{{margin:0 0 4px;font-size:20px;font-weight:700}}
.sheet .sub{{margin:0 0 12px;font-size:14px;color:{C['muted']}}}
.views{{display:grid}}
.views>*{{grid-area:1/1;transition:opacity {k(200)} {EASE}}}
.views .res{{opacity:0;pointer-events:none}}
.views.done .rows{{opacity:0}}
.views.done .res{{opacity:1}}
.st{{position:relative;height:48px;display:flex;align-items:center;gap:12px;border-top:1px solid {C['divider']};font-size:16px;color:{C['faint']}}}
.st .lb{{transition:color {k(200)} {EASE}}}
.st .ic{{position:relative;width:24px;height:24px;display:grid;place-items:center;flex:none}}
.st .ic>*{{grid-area:1/1}}
.st .o{{width:10px;height:10px;border-radius:50%;border:2px solid {C['strong']};box-sizing:border-box;transition:opacity {k(200)},transform {k(200)} {EASE}}}
.st .bd{{width:8px;height:8px;border-radius:50%;background:{C['accent']};transform:scale(0);transition:transform {k(300)} {SPRING}}}
.st .ck{{color:{C['success']}}}
.st .ck path{{stroke-dasharray:1;stroke-dashoffset:1;transition:stroke-dashoffset {k(300)} {EASE} {k(80)}}}
.st .sk{{width:10px;height:2px;border-radius:1px;background:{C['dim']};transform:scaleX(0);transition:transform {k(300)} {EASE}}}
.st .wn{{color:{C['accent']};opacity:0}}
.st.now,.st.fail{{color:{C['text']};font-weight:600}}
.st.done,.st.skip{{color:{C['muted']}}}
.st.now .o,.st.done .o,.st.skip .o,.st.fail .o{{opacity:0;transform:scale(.5)}}
.st.now .bd{{transform:scale(1);animation:breathe {k(1600)} {EASE} {k(300)} infinite}}
.st.done .ck path{{stroke-dashoffset:0}}
.st.skip .sk{{transform:none}}
.st.fail .wn{{animation:arrive {k(300)} {EASE} both}}
.st .r{{margin-left:auto;font-size:14px;color:{C['muted']};font-weight:400}}
.st .r .roll{{height:20px}}
.st.recv .r .v{{font:600 16px 'Barlow Condensed',sans-serif;color:{C['text']};letter-spacing:.02em}}
.st .ln,.st .fill{{position:absolute;left:11px;top:28px;width:2px;height:16px;border-radius:1px}}
.st .ln{{background:{C['line']}}}
.st .fill{{background:{C['success']};transform:scaleY(0);transform-origin:top;transition:transform {k(300)} {EASE} {k(120)}}}
.st.done .fill{{transform:none}}
.st.skip .fill{{transform:none;background:{C['dim']}}}
.st.last .ln,.st.last .fill,.norail .st .ln,.norail .st .fill{{display:none}}
.feed{{position:absolute;left:36px;right:0;bottom:5px;overflow:hidden;opacity:0;transition:opacity {k(200)} {EASE}}}
.st.recv .feed{{opacity:1}}
.light .feed{{height:2px;background:{C['line']}}}
.light .feed::before{{content:'';position:absolute;top:0;bottom:0;left:0;width:30%;background:linear-gradient(90deg,transparent,{C['muted']},transparent);animation:sweep {k(1600)} linear infinite}}
.film .feed{{height:8px}}
.film .feed::before{{content:'';position:absolute;top:0;bottom:0;left:-24px;right:0;border-radius:2px;background:repeating-linear-gradient(90deg,{C['strong']} 0 8px,transparent 8px 12px);animation:wind {k(480)} linear infinite}}
.hw{{display:grid;grid-template-rows:0fr;opacity:0;transition:grid-template-rows {k(300)} {EASE},opacity {k(200)} {EASE}}}
.hw.on{{grid-template-rows:1fr;opacity:1}}
.hw>div{{overflow:hidden}}
.help{{margin:0 0 12px 36px;padding:12px;border-radius:8px;background:{C['raised']};font-size:14px;line-height:20px;color:{C['muted']}}}
.res{{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;gap:8px}}
.res .big{{width:56px;height:56px;border-radius:50%;display:grid;place-items:center;background:{C['raised']};color:{C['success']}}}
.res b{{font-size:20px}}
.res .fn{{font:600 16px 'Barlow Condensed',sans-serif;letter-spacing:.02em}}
.res small{{font-size:14px;color:{C['muted']}}}
.views.done .res .big{{animation:arrive {k(300)} {EASE} both}}
.views.done .res .big path{{stroke-dasharray:1;stroke-dashoffset:1;animation:draw {k(300)} {EASE} {k(160)} both}}
.views.done .res>*:not(.big){{animation:rise0 {k(300)} {EASE} both}}
.views.done .res>*:nth-child(2){{animation-delay:{k(30)}}}
.views.done .res>*:nth-child(3){{animation-delay:{k(55)}}}
.views.done .res>*:nth-child(4){{animation-delay:{k(75)}}}
.acts{{display:grid;margin-top:16px;height:44px}}
.acts>div{{grid-area:1/1;display:flex;gap:8px;justify-content:flex-end;opacity:0;pointer-events:none;transition:opacity {k(200)} {EASE}}}
.acts>div.on{{opacity:1;pointer-events:auto}}
.acts .pill{{height:44px}}
.sys{{position:absolute;left:28px;right:28px;top:250px;background:#2B2A28;border-radius:24px;padding:24px;box-shadow:0 8px 24px rgba(0,0,0,.5);opacity:0;transform:scale(.9);pointer-events:none;transition:opacity {k(200)} {EASE},transform {k(200)} {EASE}}}
.sys.on{{opacity:1;transform:none}}
.sys h4{{margin:0 0 12px;font-size:20px;font-weight:600}}
.sys p{{margin:0;font-size:14px;color:{C['muted']}}}
.sys .code{{font:600 30px 'Barlow Condensed',sans-serif;letter-spacing:.16em;margin:8px 0 16px}}
.sys .sa{{display:flex;justify-content:flex-end;gap:24px;font-size:14px;font-weight:600;color:#9FC1FF}}
.sysdim{{position:absolute;inset:0;background:rgba(0,0,0,.4);opacity:0;pointer-events:none;transition:opacity {k(200)}}}
.sysdim.on{{opacity:1}}
@keyframes breathe{{45%{{transform:scale(1.35);opacity:.8}}}}
@keyframes arrive{{from{{opacity:0;transform:scale(.96);filter:blur(6px)}}to{{opacity:1;transform:none;filter:none}}}}
@keyframes draw{{to{{stroke-dashoffset:0}}}}
@keyframes sweep{{from{{transform:translateX(-100%)}}to{{transform:translateX(340%)}}}}
@keyframes wind{{from{{transform:none}}to{{transform:translateX(-12px)}}}}
{ROLL}
@media (prefers-reduced-motion: reduce){{.phone *{{animation:none!important;transition-property:opacity!important}}}}
.rail{{display:flex;flex-direction:column;gap:14px}}
.box{{border:1px solid #2F2D2B;border-radius:14px;background:{C['surface']};overflow:hidden}}
.box .h{{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:{C['plateText']};font:700 13px 'Barlow Condensed',sans-serif;letter-spacing:.08em}}
.box .h span{{font:600 11px -apple-system,'Noto Sans KR',sans-serif;letter-spacing:0;color:{C['plateMuted']}}}
.chips{{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:6px;padding:10px}}
.chips.two{{grid-template-columns:repeat(2,minmax(0,1fr))}}
.chip{{appearance:none;border:1px solid #2F2D2B;background:{C['bg']};color:#C9C7C2;border-radius:9px;min-height:44px;font:600 13px -apple-system,'Noto Sans KR',sans-serif;display:flex;align-items:center;gap:8px;padding:0 12px;cursor:pointer;text-align:start;transition:transform 120ms}}
.chip:active{{transform:scale(.98)}}
.chip.on{{background:{C['chip']};border-color:{C['chip']};color:#fff}}
.chip.rec::after{{content:'권장';margin-left:auto;font-size:11px;color:{C['accent']}}}
.chip.on.rec::after{{color:#FFD9D2}}
.chip:focus-visible,.play:focus-visible{{outline:2px solid {C['accent']};outline-offset:2px}}
.play{{appearance:none;border:0;min-height:44px;padding:0 18px;border-radius:10px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:{C['plateText']};font:700 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.acts2{{display:flex;gap:8px;align-items:center;padding:10px}}
.acts2 .sp{{flex:1}}
.moments{{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:0}}
.mo{{display:grid;grid-template-columns:28px 1fr;gap:4px 10px;padding:10px 14px;border-top:1px solid {C['divider']};font-size:13px;line-height:20px;color:{C['muted']};transition:background-color 200ms}}
.mo:nth-child(odd){{border-right:1px solid {C['divider']}}}
.mo i{{font:700 14px 'Barlow Condensed',sans-serif;font-style:normal;color:{C['dim']};grid-row:span 2}}
.mo b{{color:{C['text']};font-weight:600;font-size:14px}}
.mo em{{font-style:normal;font-family:'Barlow Condensed',sans-serif;font-size:13px;letter-spacing:.04em;color:#C9C7C2}}
.mo.cur{{background:{C['tint']}}}
.mo.cur i{{color:{C['accent']}}}
.notes{{border:1px solid #2A2826;border-radius:14px;padding:14px 16px;font-size:13px;line-height:21px;color:{C['muted']};background:#141311}}
.notes b{{color:{C['text']}}}
"""

# number, name, what moves, time/curve
MOMENTS = [
    ('누름', '[받기] 단추가 98% 로 눌렸다 튀어나옴', '120 · 뗄 때 spring'),
    ('판 열기', '판이 아래에서 올라오고 뒤가 어두워짐. 단계 줄 다섯이 물결로 8px 떠오름', '440 ease · 200 · 0/30/55/75/90'),
    ('찾는 중', '지금 줄의 빨간 점만 숨쉼. 카메라 막대 점도 "연결 중"처럼 숨쉼', '1600 숨쉼'),
    ('찾음', '카메라 막대 이름이 굴러 들어옴 "X-T5 블루투스"', '200 ease (RollSwitcher)'),
    ('단계 넘김', '점이 줄고 체크를 그림. 다음 점이 튀어나옴. 연결선이 차오름', '300 ease · spring'),
    ('페어링', '도움말이 높이와 함께 펼쳐짐. 숫자 창은 안드로이드 것', '300 ease'),
    ('받는 중', '받은 크기 숫자가 바뀔 때마다 아래서 올라옴. 줄 아래 흐름(오른쪽에서 고름)', '200 ease · 1600'),
    ('끝남', '줄이 사라지고 체크 원이 96% 에서 흐림과 함께 커짐, 글은 물결', '200 · 300 ease'),
    ('실패', '그 줄의 점이 느낌표로 96% 등장, 도움말 펼침, 단추가 바뀜', '300 ease · 200'),
    ('닫기', '판이 내려가고 입구 카드 둘째 줄이 굴러 바뀜', '300 ease · 200'),
]

HEAD = r"""const L = ['카메라 찾기', '연결', '페어링', '카메라에 등록', '받기'];
const WAVE = [0, 30, 55, 75, 90];
const PAIR = '카메라와 휴대폰에 같은 6자리 숫자가 뜹니다. 같으면 두 곳 모두 확인을 누르세요.';
const BUSY = '카메라가 바쁩니다. USB 케이블을 빼고 카메라 메뉴를 닫은 뒤 다시 하세요.';
const NF = '카메라를 찾지 못했습니다. 카메라 블루투스를 켜고, 처음이면 카메라에서 페어링을 시작하세요.';
const BYTES = ['1.9 KB', '6.4 KB', '12.8 KB', '21.5 KB', '30.2 KB', '41.7 KB', '52.0 KB', '61.2 KB'];
const MOMENTS = __MOMENTS__;
const FIRST_SUB = '설정 백업만 · 슬롯 바꾸기는 USB 로';
const LAST_SUB = '마지막 오늘 09:30 · 61.2 KB';
const START = { s: ['done', 'done', 'now', 'todo', 'todo'], open: true, helpAt: 2, helpText: PAIR, helpOn: true,
  name: 'X-T5', dot: 'pulse', mo: 5, btn: 'cancel', bytes: '', res: false, sys: false, press: false,
  sub: FIRST_SUB, w: 0, tb: 0, tn: 0, ts: 0, k: 1, kind: 'first', feed: 'light', rail: 'line' };

function flow(kind, reopen) {
  const ev = [];
  let t = 0;
  const at = (dt, p) => { t += dt; ev.push([t, p]); };
  const fresh = { s: ['now', 'todo', 'todo', 'todo', 'todo'], helpOn: false, res: false, btn: 'cancel',
    bytes: '', name: '', dot: 'pulse', sys: false, run: 1, mo: 1 };
  if (reopen) {
    at(0, { press: true, mo: 0, open: false, res: false });
    at(260, Object.assign({ press: false, open: true }, fresh));
  } else {
    at(0, fresh);
  }
  at(500, { mo: 2 });
  if (kind === 'notFound') {
    at(2600, { s: ['fail', 'todo', 'todo', 'todo', 'todo'], helpAt: 0, helpText: NF, helpOn: true, btn: 'retry', mo: 8, dot: 'off' });
    return ev;
  }
  at(1500, { s: ['done', 'now', 'todo', 'todo', 'todo'], name: 'X-T5', mo: 3 });
  const p = kind === 'first' ? 'done' : 'skip';
  if (kind === 'first') {
    at(900, { s: ['done', 'done', 'now', 'todo', 'todo'], helpAt: 2, helpText: PAIR, helpOn: true, mo: 5 });
    at(900, { sys: true });
    at(2400, { sys: false });
    at(300, { helpOn: false, s: ['done', 'done', 'done', 'now', 'todo'], mo: 4 });
  } else {
    at(900, { s: ['done', 'done', 'skip', 'now', 'todo'], mo: 4 });
  }
  at(1000, { s: ['done', 'done', p, 'done', 'now'], bytes: '0 B', mo: 6 });
  if (kind === 'busy') {
    at(1800, { s: ['done', 'done', p, 'done', 'fail'], helpAt: 4, helpText: BUSY, helpOn: true, btn: 'retry', mo: 8, dot: 'off', bytes: '' });
    return ev;
  }
  BYTES.forEach((b) => at(320, { bytes: b }));
  at(500, { s: ['done', 'done', p, 'done', 'done'], res: true, btn: 'close', mo: 7 });
  return ev;
}"""

LOGIC = r"""renderVals() {
    const st = Object.assign({}, START, this.state || {});
    const stop = () => { (this._ts || []).forEach(clearTimeout); this._ts = []; };
    const apply = (p) => {
      const cur = Object.assign({}, START, this.state || {});
      const n = Object.assign({}, cur, p);
      if ('bytes' in p && p.bytes !== cur.bytes) n.tb = cur.tb + 1;
      if ('name' in p && p.name !== cur.name) n.tn = cur.tn + 1;
      if ('sub' in p && p.sub !== cur.sub) n.ts = cur.ts + 1;
      if (p.run) n.w = cur.w + 1;
      delete n.run;
      this.setState(n);
    };
    const run = (ev) => {
      stop();
      ev.forEach(([t, p]) => this._ts.push(setTimeout(() => apply(p), t * st.k)));
    };
    const play = (kind) => { apply({ kind }); run(flow(kind, true)); };
    const close = () => {
      const ok = st.res;
      run([[0, { open: false, sys: false, mo: 9, dot: 'off', name: '' }],
        [320, ok ? { sub: LAST_SUB } : {}],
        [400, { s: ['todo', 'todo', 'todo', 'todo', 'todo'], res: false, helpOn: false, bytes: '', btn: 'cancel' }]]);
    };
    const s = st.s;
    const steps = L.map((t, i) => {
      let r = '';
      if (i === 2) r = s[2] === 'skip' ? '페어링됨 · 건너뜀' : (s[2] === 'todo' ? '처음 한 번만' : '');
      if (i === 4) r = st.bytes;
      return {
        t, r,
        cls: ['st', s[i], i === 4 && s[4] === 'now' && st.bytes ? 'recv' : '', i === 4 ? 'last' : ''].join(' '),
        d: WAVE[i] + 'ms',
        rc: i === 4 ? 'v t' + (st.tb % 2) : 'v',
        hcls: st.helpOn && st.helpAt === i ? 'hw on' : 'hw',
        help: st.helpAt === i ? st.helpText : '',
      };
    });
    const chip = (on, rec) => ['chip', on ? 'on' : '', rec ? 'rec' : ''].join(' ');
    return {
      k: st.k,
      screenCls: ['screen', st.open ? 'open' : '', st.feed, st.rail === 'none' ? 'norail' : ''].join(' '),
      rowsCls: 'rows w' + (st.w % 2),
      viewsCls: st.res ? 'views done' : 'views',
      steps,
      dotCls: 'cdot ' + (st.dot === 'pulse' ? 'pulse' : ''),
      nameCls: 'v cname t' + (st.tn % 2) + (st.name ? ' on' : ''),
      name: st.name || '카메라 없음',
      nameTag: st.name ? '블루투스' : '',
      subCls: 'v t' + (st.ts % 2),
      sub: st.sub,
      pressCls: 'pill' + (st.press ? ' down' : ''),
      sysCls: st.sys ? 'sys on' : 'sys',
      sysDim: st.sys ? 'sysdim on' : 'sysdim',
      bCancel: st.btn === 'cancel' ? 'on' : '',
      bRetry: st.btn === 'retry' ? 'on' : '',
      bClose: st.btn === 'close' ? 'on' : '',
      moments: MOMENTS.map(([b, what, time], i) => ({ n: i + 1, b, what, time, cls: 'mo' + (st.mo === i ? ' cur' : '') })),
      scen: [['first', '처음 연결 · 페어링'], ['again', '두 번째부터'], ['busy', '실패 · 바쁨'], ['notFound', '실패 · 못 찾음']]
        .map(([id, t]) => ({ t, cls: chip(st.kind === id, false), pick: () => play(id) })),
      speeds: [[1, '보통 속도'], [4, '4배 느리게']].map(([v, t]) => ({ t, cls: chip(st.k === v, false), pick: () => apply({ k: v }) })),
      feeds: [['light', 'A 빛 흐름', true], ['film', 'B 필름 감기', false]].map(([v, t, rec]) => ({ t, cls: chip(st.feed === v, rec), pick: () => apply({ feed: v }) })),
      rails: [['line', 'A 연결선이 차오름', true], ['none', 'B 체크만', false]].map(([v, t, rec]) => ({ t, cls: chip(st.rail === v, rec), pick: () => apply({ rail: v }) })),
      replay: () => play(st.kind),
      start: () => play(st.kind),
      cancel: () => { stop(); close(); },
      retry: () => run(flow(st.kind === 'notFound' || st.kind === 'busy' ? 'again' : st.kind, false)),
      closeIt: () => close(),
    };
  }"""


CK = svg(f'<path pathLength="1" d="{CHECK}"/>', 20, 20, 'ck')
CK_BIG = svg(f'<path pathLength="1" d="{CHECK}"/>', 28, 20)
BT_ICON = svg(f'<path d="{BT}"/>', 22)
WN = svg(WARN, 20, 16, 'wn')


def phone():
    row = ('<sc-for list="{{steps}}" as="s" hint-placeholder-count="5">'
           '<div class="{{s.cls}}" style="--d:{{s.d}}"><span class="ic"><i class="ln"></i><i class="fill"></i>'
           '<i class="o"></i><i class="bd"></i>'
           f'{CK}<i class="sk"></i>{WN}</span>'
           '<span class="lb">{{s.t}}</span><span class="r"><span class="roll"><span class="{{s.rc}}">{{s.r}}</span></span></span>'
           '<i class="feed"></i></div>'
           '<div class="{{s.hcls}}"><div><div class="help">{{s.help}}</div></div></div></sc-for>')
    res = (f'<div class="res"><span class="big">{CK_BIG}</span>'
           '<b>백업을 받았습니다</b><span class="fn">camera-X-T5-20261215-003012.dat</span>'
           '<small>X-T5 · 61.2 KB · 12초</small></div>')
    acts = ('<div class="acts"><div class="{{bCancel}}"><button class="pill" type="button" onClick="{{cancel}}">그만두기</button></div>'
            '<div class="{{bRetry}}"><button class="pill g" type="button" onClick="{{closeIt}}">닫기</button>'
            '<button class="pill f" type="button" onClick="{{retry}}">다시</button></div>'
            '<div class="{{bClose}}"><button class="pill f" type="button" onClick="{{closeIt}}">닫기</button></div></div>')
    sheet = (f'<div class="sheet"><div class="grab"></div><h3>블루투스로 백업 받기</h3><p class="sub">X-T5 · 설정 백업</p>'
             f'<div class="{{{{viewsCls}}}}"><div class="{{{{rowsCls}}}}">{row}</div>{res}</div>{acts}</div>')
    card = (f'<div class="ecard"><span class="ic">{BT_ICON}</span><span class="tx"><b>블루투스로 백업 받기</b>'
            '<span class="roll"><small class="{{subCls}}">{{sub}}</small></span></span>'
            '<button class="{{pressCls}}" type="button" onClick="{{start}}">받기</button></div>')
    bar = ('<div class="cbar"><i class="{{dotCls}}"></i><span class="roll"><span class="{{nameCls}}">{{name}}'
           '<i>{{nameTag}}</i></span></span></div>')
    sys_ = ('<div class="{{sysDim}}"></div><div class="{{sysCls}}"><h4>X-T5 과(와) 페어링할까요?</h4><p>블루투스 페어링 코드</p>'
            '<div class="code">482 913</div><div class="sa"><span>취소</span><span>페어링</span></div></div>')
    return (f'<div class="phone"><div class="{{{{screenCls}}}}" style="--k:{{{{k}}}}">'
            f'<div class="stack"><img src="bt/top.png" alt="">{card}<img src="bt/slots.png" alt=""></div>'
            f'<img class="navbar" src="bt/nav.png" alt="">{bar}<div class="scrim"></div>{sheet}{sys_}</div></div>')


def rail():
    def chips(lst, cls='chips'):
        return (f'<div class="{cls}"><sc-for list="{{{{{lst}}}}}" as="c" hint-placeholder-count="2">'
                '<button type="button" class="{{c.cls}}" onClick="{{c.pick}}">{{c.t}}</button></sc-for></div>')
    moments = ('<div class="moments"><sc-for list="{{moments}}" as="m" hint-placeholder-count="10">'
               '<div class="{{m.cls}}"><i>{{m.n}}</i><b>{{m.b}}</b><span>{{m.what}} · <em>{{m.time}}</em></span></div></sc-for></div>')
    return (
        '<div class="rail">'
        f'<div class="box"><div class="h">상황<span>누르면 처음부터 재생</span></div>{chips("scen")}'
        '<div class="acts2"><button class="play" type="button" onClick="{{replay}}">다시 재생</button><span class="sp"></span>'
        f'</div>{chips("speeds", "chips two")}</div>'
        f'<div class="box"><div class="h">받는 중 · 무엇이 움직이나<span>크기를 몰라 % 막대는 없음</span></div>{chips("feeds", "chips two")}</div>'
        f'<div class="box"><div class="h">단계 넘김 · 줄 사이<span>체크는 둘 다 그림</span></div>{chips("rails", "chips two")}</div>'
        f'<div class="box"><div class="h">순간별 움직임<span>지금 재생 중인 순간이 빨갛게</span></div>{moments}</div>'
        '<div class="notes"><b>기존 움직임 규칙만 씀</b>(design/README.md): 열기 440·닫기 300·흐림 200·누름 120, ease 와 spring 곡선, '
        '물결 0/30/55/75/90ms 8px, 작업 중은 빨간 점만 1.6초 숨쉼, 값 바뀜은 200ms 에 아래서 올라옴, 제자리 등장은 96% + 흐림. '
        '움직임 줄이기가 켜져 있으면 흐림만 남깁니다. <b>단계 시간은 보기 좋게 줄였습니다</b>(실기기 시간은 모름). '
        '파일 이름·크기·숫자는 예입니다. 페어링 창의 모양과 움직임은 안드로이드 것이라 앱이 바꿀 수 없습니다. '
        '카메라 막대는 블루투스 중에도 USB 연결로 보이지 않게 초록 "연결됨" 대신 숨쉬는 점 + "블루투스" 표시만 씁니다.</div>'
        '</div>')


def board():
    head = HEAD.replace('__MOMENTS__', json.dumps(MOMENTS, ensure_ascii=False))
    body = (
        '<div class="page"><div class="top"><div><div class="eyebrow">MOTION · BLUETOOTH BACKUP</div>'
        '<h1 class="title">블루투스 백업<small>T2 안 A 를 움직여 본 것</small></h1></div>'
        '<p class="lede">휴대폰의 <b>[받기]</b>부터 끝까지 한 번에 재생합니다. 판 안의 <b>그만두기·다시·닫기</b>도 눌러집니다. '
        '오른쪽에서 상황·속도와 움직임 두 가지(받는 중, 단계 사이)를 고르면 바로 바뀝니다.</p></div>'
        f'<div class="grid"><div class="stagewrap">{phone()}</div>{rail()}</div></div>')
    return f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>블루투스 백업 움직임</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&amp;display=swap" rel="stylesheet">
<style>{CSS}</style>
</helmet>
{body}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":{HEIGHT}}}}}'>
{head}

class Component extends DCLogic {{
  {LOGIC}
}}
</script>
</body>
</html>
'''


HEIGHT = 1140
NAME = 'BtMotion.dc.html'
TITLE = '블루투스 백업 움직임 · 재생해 보기 (T2 안 A)'


def add_index(path):
    c = json.load(open(path))
    prefix = 'project/' if any(k.startswith('project/') for k in c['boards']) else ''
    c['boards'][prefix + NAME] = {'x': 0, 'y': 260, 'w': 1920, 'h': HEIGHT, 'title': TITLE,
                                  'page': 'bluetooth', 'expand': 'fill', 'is_interactive': True}
    if prefix + NAME not in c['order']:
        c['order'].append(prefix + NAME)
    for i, name in enumerate(['BtEntry.dc.html', 'BtEnd.dc.html']):
        if prefix + name in c['boards']:
            c['boards'][prefix + name]['x'] = 2000 * (i + 1)
    note = c.get('notes', {}).get('bluetooth-1')
    if note:
        note['maxW'] = 5920
        note['text'] = ('블루투스 백업 화면 제안 · 움직임(재생해 보기) · T1 입구 · T2 진행 · T3 페어링 · '
                        'T4 끝남과 실패별 단추')
    c['launch'] = {'view': 'canvas', 'page': 'bluetooth'}
    with open(path, 'w') as f:
        json.dump(c, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    canvas = sys.argv[1]
    with open(os.path.join(canvas, NAME), 'w') as f:
        f.write(board())
    if '--index' in sys.argv[2:]:
        add_index(os.path.join(canvas, 'canvas.json'))
    print('ok', HEIGHT)
