"""Builds FilmPhone.dc.html: phone motion candidates for the film-canister set list.

Pick a motion (P1-P5), then tap a row in the phone to play it; tap the open
row again to fold it. Usage:
    python3 tools/film_phone.py canvas
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from film_studio import CELL_W, DATA  # noqa: E402

EASE = 'cubic-bezier(.22,1,.36,1)'

MODES = [
    ('P1', '지금 앱', {
        'what': '뚜껑 점이 켜지고 카드가 아래로 펼쳐진다. 나머지 줄은 흐려진다. 지금 앱에 들어간 그대로',
        'time': '점 160ms · 펼침 440ms', 'feel': '가장 조용함. 기준'}),
    ('P2', '눌림 + 차례로', {
        'what': '누르는 순간 줄이 98% 로 눌렸다 돌아오고, 펼쳐진 C1–C7 줄이 40ms 간격으로 12px 떠오르며 나타난다',
        'time': '눌림 120ms · 펼침 440ms · 줄 300ms × 40ms 간격', 'feel': '앱의 다른 목록(차례로 나타남)과 같은 말. 권장'}),
    ('P3', '필름 당김', {
        'what': '작은 통에서 필름 끝이 나오고, 슬롯 줄이 통 쪽(왼쪽)에서 당겨져 나오듯 미끄러져 들어온다',
        'time': '끝 240ms · 줄 260ms × 30ms 간격', 'feel': '필름 통 비유가 가장 잘 산다. 조금 눈에 띔'}),
    ('P4', '통이 머리로', {
        'what': '줄의 작은 통이 카드 머리의 큰 통으로 커지며 자리를 옮기고, 이어서 줄이 나타난다. 같은 물건이 가까이 오는 느낌',
        'time': '통 360ms · 줄 300ms × 40ms(120ms 뒤)', 'feel': '가장 고급스러움. 처음 여는 순간에 어울림'}),
    ('P5', '아래 판', {
        'what': '목록은 그대로 두고 아래에서 판이 올라와 큰 통과 슬롯을 보여 준다. 바깥을 누르거나 다시 누르면 내려간다',
        'time': '어둠 200ms · 판 440ms', 'feel': '한 손 조작에 편함. 목록 위치가 흔들리지 않음'}),
]
SPECS = {k: dict(v, title=t) for k, t, v in MODES}


def mini_svg():
    cells = ''.join(
        f'<rect x="{20 + k * (CELL_W + 1.2):.2f}" y="56" width="{CELL_W:.2f}" height="40" rx="2" '
        f'fill="{{{{s.cf{k}}}}}" stroke="{{{{s.cs{k}}}}}" stroke-width="3"/>' for k in range(7))
    return f'''<svg class="mini" width="30" height="42" viewBox="0 0 100 140" aria-hidden="true">
<rect x="40" y="2" width="20" height="9" rx="2" fill="#9C9A96"/><rect x="10" y="10" width="80" height="11" rx="3.5" fill="#DCD9D2"/>
<circle class="led" cx="78" cy="15.5" r="5" fill="#E85A47"/>
<rect x="14" y="21" width="72" height="102" fill="#2F2D2B"/>{cells}
<rect class="tongue" x="90" y="52" width="9" height="24" rx="2" fill="#5E5C59"/>
<rect x="10" y="123" width="80" height="11" rx="3.5" fill="#DCD9D2"/></svg>'''


def big_svg(cls, w):
    cells = ''.join(
        f'<rect x="{20 + k * (CELL_W + 1.2):.2f}" y="90" width="{CELL_W:.2f}" height="12" rx="1" '
        f'fill="{{{{s.cf{k}}}}}" stroke="{{{{s.cs{k}}}}}" stroke-width=".8"/>' for k in range(7))
    return f'''<svg class="{cls}" width="{w}" height="{w * 1.4:.0f}" viewBox="0 0 100 140" aria-hidden="true">
<rect x="40" y="2" width="20" height="9" rx="2" fill="#9C9A96"/><rect x="10" y="10" width="80" height="11" rx="3.5" fill="#DCD9D2"/>
<circle cx="78" cy="15.5" r="2.4" fill="#E85A47"/>
<rect x="14" y="21" width="72" height="102" fill="#2F2D2B"/>
<rect x="14" y="21" width="72" height="102" fill="none" stroke="#E85A47" stroke-width="2"/>
<text x="22" y="74" font-family="Barlow Condensed" font-weight="700" font-size="34" fill="#EDEDEB" style="font-variant-numeric:tabular-nums">{{{{s.n}}}}<tspan font-size="11" fill="#9C9A96">/7</tspan></text>
{cells}
<rect x="86" y="44" width="4" height="56" fill="#131210"/><rect x="90" y="52" width="7" height="20" rx="2" fill="#5E5C59"/>
<rect x="10" y="123" width="80" height="11" rx="3.5" fill="#DCD9D2"/></svg>'''


LINES = '''<sc-for list="{{s.lines}}" as="r" hint-placeholder-count="7"><div class="ln {{r.cls}}" style="--i:{{r.i}}"><span class="c" style="background:{{r.c}}"></span><span class="n">{{r.n}}</span><span class="nm">{{r.name}}</span><span class="f">{{r.film}}</span></div></sc-for>'''

FOOT = '<div class="foot"><span class="ic" aria-hidden="true">✎</span><span class="ic" aria-hidden="true">⇆</span><span class="save">카메라에 저장</span></div>'


def keyframes():
    css = ''
    for p in (0, 1):
        css += f'''
@keyframes led{p}{{0%{{opacity:0;transform:scale(.4)}}50%{{opacity:1;transform:scale(1.25)}}100%{{opacity:1;transform:scale(1)}}}}
@keyframes press{p}{{0%{{transform:scale(1)}}35%{{transform:scale(.98)}}100%{{transform:scale(1)}}}}
@keyframes open{p}{{from{{clip-path:inset(0 0 100% 0)}}to{{clip-path:inset(0 0 0 0)}}}}
@keyframes rise{p}{{from{{opacity:0;transform:translateY(12px)}}to{{opacity:1;transform:translateY(0)}}}}
@keyframes pull{p}{{from{{opacity:0;transform:translateX(-28px)}}to{{opacity:1;transform:translateX(0)}}}}
@keyframes tongue{p}{{from{{transform:translateX(0)}}to{{transform:translateX(7px)}}}}
@keyframes grow{p}{{from{{opacity:.4;transform:translate(-18px,-58px) scale(.42)}}to{{opacity:1;transform:translate(0,0) scale(1)}}}}
@keyframes scrim{p}{{from{{opacity:0}}to{{opacity:1}}}}
@keyframes sheet{p}{{from{{transform:translateY(100%)}}to{{transform:translateY(0)}}}}
.p{p} .row.on .led{{animation:led{p} 160ms {EASE} both}}
.p{p}.P2 .row.on{{animation:press{p} 220ms {EASE} both}}
.p{p} .open{{animation:open{p} 440ms {EASE} both}}
.p{p}.P2 .open .ln,.p{p}.P4 .open .ln,.p{p}.P5 .sheet .ln{{animation:rise{p} 300ms {EASE} both;animation-delay:calc(var(--i) * 40ms + var(--wait, 0ms))}}
.p{p}.P4 .open .ln{{--wait:120ms}}
.p{p}.P5 .sheet .ln{{--wait:200ms}}
.p{p}.P3 .open .ln{{animation:pull{p} 260ms {EASE} both;animation-delay:calc(var(--i) * 30ms + 80ms)}}
.p{p}.P3 .row.on .tongue{{animation:tongue{p} 240ms {EASE} both}}
.p{p}.P4 .hero{{animation:grow{p} 360ms {EASE} both}}
.p{p} .scrim{{animation:scrim{p} 200ms linear both}}
.p{p} .sheet{{animation:sheet{p} 440ms {EASE} both}}
'''
    return css


CSS = '''
body{margin:0;background:#0E0D0C;word-break:keep-all;overflow-wrap:break-word;-webkit-font-smoothing:antialiased}
.page{max-width:1920px;margin:0 auto;padding:40px 48px 56px;box-sizing:border-box;color:#EDEDEB;font-family:-apple-system,'Noto Sans KR',sans-serif}
.top{display:flex;align-items:flex-end;justify-content:space-between;gap:24px;flex-wrap:wrap;margin-bottom:28px}
.eyebrow{font-family:'Barlow Condensed',sans-serif;font-size:13px;letter-spacing:.24em;color:#E85A47;font-weight:600}
.title{font-family:'Barlow Condensed',sans-serif;font-size:60px;line-height:1;font-weight:700;margin:6px 0 0}
.title small{font-size:.42em;color:#9C9A96;font-weight:500;margin-left:14px}
.lede{max-width:560px;font-size:14px;line-height:22px;color:#9C9A96}
.lede b{color:#EDEDEB;font-weight:600}
.grid{display:grid;grid-template-columns:440px minmax(0,1fr);gap:40px;align-items:start}
.stagewrap{border-radius:20px;background:radial-gradient(ellipse 80% 60% at 50% 30%,#26241F,#141311 70%);border:1px solid #2A2826;padding:28px 0;display:flex;justify-content:center}
.phone{position:relative;width:390px;height:820px;border-radius:44px;border:1px solid #3B3936;background:#131210;overflow:hidden;box-shadow:0 30px 80px rgba(0,0,0,.55)}
.screen{position:absolute;inset:0;padding:22px 14px;overflow:hidden;display:flex;flex-direction:column;gap:8px}
.bar{display:flex;justify-content:space-between;align-items:center;font-weight:700;font-size:18px;padding:6px 6px 10px}
.bar i{font-style:normal;color:#9C9A96;font-weight:400}
.item{display:flex;flex-direction:column;transition:opacity 300ms cubic-bezier(.22,1,.36,1)}
.item.dim{opacity:.45}
.row{appearance:none;font:inherit;color:inherit;text-align:start;width:100%;display:flex;align-items:center;gap:12px;border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;padding:6px 14px;min-height:58px;cursor:pointer;position:relative;z-index:1;transition:border-color 120ms}
.row.on{border-color:#E85A47}
.row:focus-visible{outline:2px solid #E85A47;outline-offset:2px}
.row .mid{flex:1;min-width:0;display:flex;flex-direction:column}
.row .mid b{font-size:15px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.row .mid span{font-family:'Barlow Condensed',sans-serif;font-size:11px;letter-spacing:.06em;color:#6E6C68}
.row .cnt{font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:22px;font-variant-numeric:tabular-nums}
.row .cnt small{font-size:12px;color:#9C9A96}
.mini{display:block;overflow:visible;flex:none}
.mini .led{opacity:0;transform-box:fill-box;transform-origin:center}
.row.on .mini .led{opacity:1}
.mini .tongue{transform-box:fill-box}
.open{border:1px solid #2F2D2B;border-top:0;border-radius:0 0 12px 12px;margin-top:-14px;padding-top:10px;background:#1A1917;overflow:hidden}
.head{display:flex;align-items:center;gap:14px;padding:4px 14px 8px}
.hero{display:block;overflow:visible;transform-origin:0 0}
.head b{font-size:16px}
.head span{display:block;font-family:'Barlow Condensed',sans-serif;font-size:11px;letter-spacing:.06em;color:#6E6C68}
.ln{height:32px;display:flex;align-items:center;gap:10px;padding-right:12px;font-size:12.5px;border-top:1px solid #262523}
.ln .c{width:4px;align-self:stretch}
.ln .n{font-family:'Barlow Condensed',sans-serif;font-weight:700;color:#9C9A96;width:20px}
.ln .nm{flex:1;font-weight:600}
.ln .f{font-family:'Barlow Condensed',sans-serif;font-size:11px;color:#9C9A96}
.ln.e{color:#5E5C59}.ln.e .nm{font-weight:400}
.foot{display:flex;justify-content:flex-end;align-items:center;gap:12px;height:48px;padding:0 12px;border-top:1px solid #262523}
.foot .ic{width:36px;text-align:center;color:#C9C7C2;font-size:16px}
.save{height:32px;padding:0 14px;border-radius:8px;display:flex;align-items:center;font-size:12px;font-weight:700;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210}
.scrim{position:absolute;inset:0;background:rgba(0,0,0,.5);z-index:5;border:0;padding:0;cursor:pointer}
.sheet{position:absolute;left:0;right:0;bottom:0;z-index:6;background:#1A1917;border-top:1px solid #3B3936;border-radius:24px 24px 0 0;padding:10px 0 20px;box-shadow:0 -20px 50px rgba(0,0,0,.5)}
.grab{width:40px;height:4px;border-radius:2px;background:#3B3936;margin:0 auto 10px}
.rail{display:flex;flex-direction:column;gap:14px}
.plate{border:1px solid #2F2D2B;border-radius:14px;background:#1A1917;overflow:hidden}
.plate .h{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:13px;letter-spacing:.08em}
.plate .h span{font-family:-apple-system,'Noto Sans KR',sans-serif;font-weight:600;font-size:11px;letter-spacing:0;color:#5C5954}
.chips{display:grid;grid-template-columns:repeat(auto-fill,minmax(180px,1fr));gap:6px;padding:10px}
.chip{appearance:none;border:1px solid #2F2D2B;background:#131210;color:#C9C7C2;border-radius:9px;height:40px;font:600 13px -apple-system,'Noto Sans KR',sans-serif;display:flex;align-items:center;gap:8px;padding:0 12px;cursor:pointer;transition:background-color 120ms,border-color 120ms,transform 120ms}
.chip i{font-style:normal;font-family:'Barlow Condensed',sans-serif;font-weight:700;color:#9C9A96}
.chip:active{transform:scale(.98)}
.chip.on{background:#B8331F;border-color:#B8331F;color:#fff}
.chip.on i{color:#FFD9D2}
.chip.rec::after{content:'권장';margin-left:auto;font-size:10px;color:#E85A47}
.chip.on.rec::after{color:#FFD9D2}
.spec{padding:14px 16px;display:grid;grid-template-columns:62px 1fr;gap:8px 12px;font-size:13px;line-height:20px;color:#C9C7C2}
.spec dt{color:#6E6C68;font-family:'Barlow Condensed',sans-serif;letter-spacing:.06em}
.spec dd{margin:0}
.spec .what{grid-column:1/-1;color:#EDEDEB;font-size:15px;line-height:23px}
.replay{appearance:none;border:0;height:44px;border-radius:10px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}
.notes{border:1px solid #2A2826;border-radius:14px;padding:14px 16px;font-size:13px;line-height:21px;color:#9C9A96;background:#141311}
.notes b{color:#EDEDEB}
.notes code{font-size:12px;color:#C9C7C2}
@media (prefers-reduced-motion: reduce){
  .phone *{animation:none!important;transition:none!important}
}
'''


def build():
    films = ['PROVIA/STANDARD', 'Velvia/VIVID', 'ASTIA/SOFT', 'ETERNA/CINEMA', '', '', '']
    sets = []
    for s in DATA:
        lines = [{'i': k, 'c': r['c'], 'n': r['n'], 'name': r['name'], 'cls': r['cls'],
                  'film': (films[k] if r['cls'] == '' and k < 4 else ('' if r['cls'] else 'PROVIA'))}
                 for k, r in enumerate(s['recipes'])]
        sets.append({k: v for k, v in s.items() if k in ('i', 'name', 'n', 'set') or re.fullmatch(r'c[fs]\d', k)} | {'lines': lines})
    data = json.dumps({'sets': sets, 'modes': [{'k': k, 't': t} for k, t, _ in MODES], 'specs': SPECS}, ensure_ascii=False)

    item = f'''<sc-for list="{{{{sets}}}}" as="s" hint-placeholder-count="4"><div class="item {{{{s.itemCls}}}}">
<button type="button" class="row {{{{s.rowCls}}}}" aria-label="{{{{s.label}}}}" onClick="{{{{s.pick}}}}">{mini_svg()}<div class="mid"><b>{{{{s.name}}}}</b><span>{{{{s.set}}}}</span></div><span class="cnt">{{{{s.n}}}}<small>/7</small></span></button>
<sc-if value="{{{{s.inline}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="open">
<sc-if value="{{{{showHero}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="head">{big_svg('hero', 64)}<div><b>{{{{s.name}}}}</b><span>{{{{s.set}}}} · {{{{s.n}}}}/7</span></div></div></sc-if>
{LINES}{FOOT}</div></sc-if></div></sc-for>'''

    sheet = f'''<sc-if value="{{{{sheet}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="scrim" aria-label="닫기" onClick="{{{{close}}}}"></button>
<div class="sheet" role="dialog" aria-label="{{{{sheetSet.name}}}}"><div class="grab"></div><div class="head">{big_svg('hero', 72).replace('s.', 'sheetSet.')}<div><b>{{{{sheetSet.name}}}}</b><span>{{{{sheetSet.set}}}} · {{{{sheetSet.n}}}}/7</span></div></div>
{LINES.replace('s.lines', 'sheetSet.lines')}{FOOT}</div></sc-if>'''

    chips = '''<div class="chips"><sc-for list="{{modes}}" as="o" hint-placeholder-count="5"><button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>'''

    html = f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>필름 통 휴대폰 움직임</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&display=swap" rel="stylesheet">
<style>{CSS}{keyframes()}</style>
</helmet>
<div class="page">
  <div class="top">
    <div><div class="eyebrow">FILM CANISTER · PHONE MOTION</div><h1 class="title">휴대폰에서 세트 열기<small>{{{{spec.title}}}}</small></h1></div>
    <p class="lede">오른쪽에서 움직임을 고르고, 휴대폰 안의 <b>세트 줄을 누르면</b> 한 번 재생된다. 열린 줄을 다시 누르면 접히고, 다른 줄을 누르면 그 세트가 열린다.</p>
  </div>
  <div class="grid">
    <div class="stagewrap"><div class="phone"><div class="screen {{{{stageCls}}}}"><div class="bar">세트<i>+</i></div>{item}{sheet}</div></div></div>
    <div class="rail">
      <div class="plate"><div class="h">PHONE MOTION<span>휴대폰에서 열 때</span></div>{chips}
        <dl class="spec"><dd class="what">{{{{spec.what}}}}</dd><dt>시간</dt><dd>{{{{spec.time}}}}</dd><dt>느낌</dt><dd>{{{{spec.feel}}}}</dd></dl></div>
      <button class="replay" type="button" onClick="{{{{replay}}}}">다시 재생</button>
      <div class="notes"><b>모두 같은 규칙</b> · <code>design-motion-principles</code> 의 휴대폰 앱 기준(Jakub 중심): 튐 없는 감속 곡선, transform·opacity·clip 만 움직임, 누를 때 한 번만 재생, 나머지 줄은 흐려지기만(글자가 흐리거나 작아지지 않게). <code>microinteractions</code>: 누른 즉시(120ms 안) 뚜껑 점과 빨간 테두리가 반응. 기기에서 움직임 줄이기를 켜면 움직임 없이 바로 열림. 시간과 곡선은 앱의 움직임 값(press 120 · move 300 · open 440 · stagger 40).</div>
    </div>
  </div>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":1040}}}}'>
const DATA = {data};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'P2', tick = st.tick || 0;
    const sel = st.sel ?? 0, open = st.open ?? true;
    const go = (patch) => this.setState({{ ...patch, tick: tick + 1 }});
    const sheetMode = mode === 'P5';
    const sets = DATA.sets.map((s) => {{
      const picked = open && s.i === sel;
      return {{
        ...s,
        itemCls: open && !picked && !sheetMode ? 'dim' : '',
        rowCls: picked ? 'on' : '',
        inline: picked && !sheetMode,
        label: s.name + ', ' + s.n + '/7' + (picked ? ', 열림' : ''),
        pick: () => go(picked ? {{ open: false }} : {{ sel: s.i, open: true }}),
      }};
    }});
    return {{
      sets,
      stageCls: ['p' + (tick % 2), mode].join(' '),
      showHero: mode === 'P4',
      sheet: open && sheetMode,
      sheetSet: sets[sel],
      close: () => this.setState({{ open: false }}),
      spec: DATA.specs[mode],
      modes: DATA.modes.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === 'P2' ? 'rec' : ''].join(' '), pick: () => go({{ mode: o.k, open: true }}) }})),
      replay: () => go({{ open: true }}),
    }};
  }}
}}
</script>
</body>
</html>
'''
    return html


if __name__ == '__main__':
    html = build()
    holes = re.findall(r'\{\{([^}]*)\}\}', html.split('<script type="text/x-dc"')[0])
    bad = [h for h in holes if not re.fullmatch(r"\s*(\$?[A-Za-z_][\w$]*(\.[\w$]+)*|true|false|null|-?\d+(\.\d+)?|'[^']*')\s*", h)]
    assert not bad, bad
    with open(os.path.join(sys.argv[1], 'FilmPhone.dc.html'), 'w') as f:
        f.write(html)
    print('ok', len(html))
