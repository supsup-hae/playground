"""Builds FilmDetail.dc.html: how the picked set shows on a wide window.

Four layouts (D1-D4), none of them a popup; all reuse the phone motion
(press, lamp, unfold 440ms, C1-C7 lines rising 40ms apart). Usage:
    python3 tools/film_detail.py canvas
"""
import json
import os
import re
import sys

EASE = 'cubic-bezier(.22,1,.36,1)'
CELL_W = (60 - 1.2 * 6) / 7
FILM_COLOR = {
    'Classic Neg.': '#8C9A4B', 'Eterna': '#3E8A8A', 'Classic Chrome': '#7A8C8E', 'Astia': '#B85C7A',
    'Acros + R': '#B4B4B4', 'Acros + Ye': '#B4B4B4', 'PRO Neg. Hi': '#C98F6B', 'Velvia': '#C8553D',
    'Nostalgic Neg.': '#D98A3A', 'Eterna Bleach Bypass': '#6E7780', 'Reala Ace': '#5C8F6E',
}
FILM = {
    'Night (Vintage Memory)': 'Classic Neg.', 'NIGHT (DREAMSCAPE 400)': 'Classic Neg.', 'CAFE-ETERNA': 'Eterna',
    'DAY (LEICA X)': 'Classic Chrome', 'Clear Blue': 'Astia', 'Kodachrome 64': 'Classic Chrome',
    'Acros Street': 'Acros + R', 'Portra 400': 'PRO Neg. Hi', 'Kodak Gold 200': 'Classic Chrome',
    'Cinestill 800T': 'Eterna', 'Tri-X Push': 'Acros + Ye', 'Velvia Summer': 'Velvia', 'Superia Snap': 'Classic Neg.',
    'Ektar Blue': 'Velvia', 'Nostalgic Print': 'Nostalgic Neg.', 'Bleach Bypass Street': 'Eterna Bleach Bypass',
    'Reala Daylight': 'Reala Ace',
}
SETS = [
    ('도쿄 밤 산책', ['Night (Vintage Memory)', 'NIGHT (DREAMSCAPE 400)', 'CAFE-ETERNA', 'DAY (LEICA X)', 'Clear Blue', None, None], '도쿄   10. 26  21:40', True),
    ('카페 투어', ['CAFE-ETERNA', 'Portra 400', 'Nostalgic Print', 'Kodachrome 64', 'Superia Snap', 'Cinestill 800T', None], '서울   09. 30  15:22', False),
    ('여름 바다', ['Clear Blue', 'Velvia Summer', 'Ektar Blue', 'Reala Daylight', 'Kodak Gold 200', None, None], '부산   08. 14  10:05', False),
    ('흑백 거리', ['Acros Street', 'Tri-X Push', 'Bleach Bypass Street', None, None, None, None], '—', False),
]

MODES = [
    ('D1', '선반 아래로 펼침', {
        'what': '누른 통이 있는 선반 줄 바로 아래로 상세가 펼쳐진다. 휴대폰에서 줄 아래로 펼쳐지는 것과 같은 구조라, 창 크기가 바뀌어도 같은 동작으로 읽힌다. 뾰족한 표시가 누른 통을 가리킨다',
        'good': '휴대폰과 구조·움직임이 같다. 상세 폭이 넓어 C1–C7 을 두 줄로 놓을 수 있다',
        'bad': '세트가 많으면 아래 줄 통이 밀려 내려간다'}),
    ('D2', '통에서 옆으로 풀림', {
        'what': '누른 통 오른쪽으로 필름이 풀려 나오듯 상세가 옆으로 펼쳐지고, 뒤의 통들은 그만큼 밀려난다',
        'good': '필름 통 비유가 가장 잘 산다',
        'bad': '통 자리가 좌우로 크게 움직여 눈이 따라가야 한다. 휴대폰과는 펼치는 방향이 다르다'}),
    ('D3', '같은 틀 두 칸', {
        'what': '레시피 화면처럼 한 틀 안에 왼쪽 통 목록, 오른쪽 상세. 상세는 떠 있는 카드가 아니라 틀의 한 칸이고, 고를 때마다 내용만 바뀐다(줄이 차례로 떠오름)',
        'good': '다른 넓은 화면(레시피·세트 편집)과 틀이 같아 앱 전체가 한 모양이 된다. 자리가 흔들리지 않는다',
        'bad': '"펼친다"는 느낌은 휴대폰보다 약하다'}),
    ('D4', '위 띠 + 아래 상세', {
        'what': '통은 위쪽 한 줄 띠로 작게 늘어서고, 아래 넓은 칸에 고른 세트의 상세가 가득 찬다. 띠에서 통을 고르면 상세가 바뀐다',
        'good': '상세가 가장 넓다(C1–C7 두 줄 + 저장 기록 자리)',
        'bad': '통이 작아져 선반의 맛이 줄고, 세트가 많으면 띠를 옆으로 밀어야 한다'}),
]
SPECS = {k: dict(v, title=t) for k, t, v in MODES}


def can_svg(w, cls_hole='s.canCls'):
    cells = ''.join(
        f'<rect x="{20 + k * (CELL_W + 1.2):.2f}" y="90" width="{CELL_W:.2f}" height="12" rx="1" fill="{{{{s.cf{k}}}}}" stroke="{{{{s.cs{k}}}}}" stroke-width=".8"/>'
        for k in range(7))
    return f'''<svg class="can {{{{{cls_hole}}}}}" width="{w}" height="{w * 1.4:.0f}" viewBox="0 0 100 140" aria-hidden="true">
<rect x="40" y="2" width="20" height="9" rx="2" fill="#9C9A96"/><rect x="10" y="10" width="80" height="11" rx="3.5" fill="#DCD9D2"/>
<circle class="glow" cx="78" cy="15.5" r="7" fill="#E85A47"/><circle class="led" cx="78" cy="15.5" r="2.6" fill="#E85A47"/>
<rect x="14" y="21" width="72" height="102" fill="#2F2D2B"/>
<text x="22" y="74" font-family="Barlow Condensed" font-weight="700" font-size="34" fill="#EDEDEB">{{{{s.n}}}}<tspan font-size="11" fill="#9C9A96">/7</tspan></text>
{cells}
<rect class="edge" x="14" y="21" width="72" height="102" fill="none" stroke="#E85A47" stroke-width="2"/>
<rect x="86" y="44" width="4" height="56" fill="#131210"/><rect x="90" y="52" width="7" height="20" rx="2" fill="#5E5C59"/>
<rect x="10" y="123" width="80" height="11" rx="3.5" fill="#DCD9D2"/></svg>'''


def shelf_item(w, name_cls='nm'):
    return f'''<button type="button" class="pick" aria-label="{{{{s.label}}}}" aria-pressed="{{{{s.on}}}}" onClick="{{{{s.pick}}}}">{can_svg(w)}<span class="{name_cls} {{{{s.nameCls}}}}">{{{{s.name}}}}</span></button>'''


def lines(cols_cls=''):
    return f'''<div class="lines {cols_cls}"><sc-for list="{{{{p.rows}}}}" as="r" hint-placeholder-count="7"><div class="ln {{{{r.cls}}}}" style="--i:{{{{r.i}}}}"><span class="c" style="background:{{{{r.color}}}}"></span><span class="n">{{{{r.slot}}}}</span><span class="rn">{{{{r.name}}}}</span><span class="f">{{{{r.film}}}}</span></div></sc-for></div>'''


ICON_EDIT = '<svg width="20" height="20" viewBox="0 0 256 256" aria-hidden="true"><path d="M92.7 216H48a8 8 0 0 1-8-8v-44.7a8 8 0 0 1 2.3-5.6L163.3 37.7a8 8 0 0 1 11.3 0l43.7 43.7a8 8 0 0 1 0 11.3L97.3 213.7a8 8 0 0 1-4.6 2.3ZM136 64l56 56" fill="none" stroke="currentColor" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/></svg>'
ICON_CMP = '<svg width="20" height="20" viewBox="0 0 256 256" aria-hidden="true"><path d="M184 160l32 32-32 32M40 192h176M72 32 40 64l32 32M216 64H40" fill="none" stroke="currentColor" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/></svg>'
FOOT = f'<div class="foot"><span class="last">{{{{p.last}}}}</span><button type="button" class="ic" aria-label="편집">{ICON_EDIT}</button><button type="button" class="ic" aria-label="비교">{ICON_CMP}</button><button type="button" class="save">카메라에 저장</button></div>'


def head(small_can=False):
    can = ''
    if small_can:
        can = can_svg(56, 'p.canCls').replace('{{s.', '{{p.')
    return f'<div class="dhead">{can}<div class="dtitle"><b>{{{{p.name}}}}</b><span>{{{{p.meta}}}}</span></div></div>'


def build():
    sets = []
    for i, (name, slots, last, cam) in enumerate(SETS):
        n = sum(1 for s in slots if s)
        d = {'i': i, 'name': name, 'n': n, 'last': last, 'meta': f'SET {i + 1:02d} · {n}/7' + (' · 카메라' if cam else '')}
        for k, s in enumerate(slots):
            d[f'cf{k}'] = FILM_COLOR[FILM[s]] if s else 'none'
            d[f'cs{k}'] = '#8A8781' if s else '#5E5C59'
        d['rows'] = [{'i': k, 'slot': f'C{k + 1}', 'name': s or '비워 둠', 'film': FILM[s] if s else '',
                      'color': FILM_COLOR[FILM[s]] if s else 'transparent', 'cls': '' if s else 'e'} for k, s in enumerate(slots)]
        sets.append(d)
    data = json.dumps({'sets': sets, 'modes': [{'k': k, 't': t} for k, t, _ in MODES], 'specs': SPECS}, ensure_ascii=False)

    d1 = f'''<sc-if value="{{{{isD1}}}}" hint-placeholder-val="{{{{ true }}}}"><div class="d1">
<div class="shelf"><sc-for list="{{{{sets}}}}" as="s" hint-placeholder-count="4">{shelf_item(104)}</sc-for></div>
<div class="unfold"><span class="notch" style="left:{{{{notchLeft}}}}px"></span>{head()}{lines('two')}{FOOT}</div></div></sc-if>'''

    d2 = f'''<sc-if value="{{{{isD2}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="shelf d2"><sc-for list="{{{{sets}}}}" as="s" hint-placeholder-count="4">{shelf_item(104)}
<sc-if value="{{{{s.open}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="strip">{head()}{lines()}{FOOT}</div></sc-if></sc-for></div></sc-if>'''

    d3 = f'''<sc-if value="{{{{isD3}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="frame3"><div class="side3"><sc-for list="{{{{sets}}}}" as="s" hint-placeholder-count="4">{shelf_item(80)}</sc-for></div>
<div class="main3"><div class="swap">{head(True)}{lines('two')}{FOOT}</div></div></div></sc-if>'''

    d4 = f'''<sc-if value="{{{{isD4}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="d4"><div class="band"><sc-for list="{{{{sets}}}}" as="s" hint-placeholder-count="4">{shelf_item(56, 'nm sm')}</sc-for></div>
<div class="wide4"><div class="swap">{head(True)}{lines('two')}{FOOT}</div></div></div></sc-if>'''

    chips = '''<div class="chips"><sc-for list="{{modes}}" as="o" hint-placeholder-count="4"><button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>'''

    keyframes = ''
    for q in (0, 1):
        keyframes += f'''
@keyframes led{q}{{0%{{opacity:0;transform:scale(.4)}}55%{{opacity:1;transform:scale(1.3)}}100%{{opacity:1;transform:scale(1)}}}}
@keyframes glow{q}{{0%{{opacity:0;transform:scale(.5)}}35%{{opacity:.55}}100%{{opacity:0;transform:scale(2.4)}}}}
@keyframes press{q}{{0%{{transform:scale(1)}}35%{{transform:scale(.98)}}100%{{transform:scale(1)}}}}
@keyframes down{q}{{from{{clip-path:inset(0 0 100% 0)}}to{{clip-path:inset(0 0 0 0)}}}}
@keyframes side{q}{{from{{clip-path:inset(0 100% 0 0);opacity:.6}}to{{clip-path:inset(0 0 0 0);opacity:1}}}}
@keyframes rise{q}{{from{{opacity:0;transform:translateY(12px)}}to{{opacity:1;transform:translateY(0)}}}}
.p{q} .sel .led{{animation:led{q} 200ms {EASE} both}}
.p{q} .sel .glow{{animation:glow{q} 320ms {EASE} both}}
.p{q} .pick.on{{animation:press{q} 220ms {EASE} both}}
.p{q} .unfold{{animation:down{q} 440ms {EASE} both}}
.p{q} .strip{{animation:side{q} 440ms {EASE} both}}
.p{q} .ln{{animation:rise{q} 300ms {EASE} both;animation-delay:calc(var(--i) * 40ms + 120ms)}}
'''

    css = f'''
body{{margin:0;background:#0E0D0C;word-break:keep-all;overflow-wrap:break-word;-webkit-font-smoothing:antialiased}}
.page{{max-width:1920px;margin:0 auto;padding:40px 48px 56px;box-sizing:border-box;color:#EDEDEB;font-family:-apple-system,'Noto Sans KR',sans-serif}}
.top{{display:flex;align-items:flex-end;justify-content:space-between;gap:24px;flex-wrap:wrap;margin-bottom:24px}}
.eyebrow{{font-family:'Barlow Condensed',sans-serif;font-size:13px;letter-spacing:.24em;color:#E85A47;font-weight:600}}
.title{{font-family:'Barlow Condensed',sans-serif;font-size:56px;line-height:1;font-weight:700;margin:6px 0 0}}
.title small{{font-size:.42em;color:#9C9A96;font-weight:500;margin-left:14px}}
.lede{{max-width:600px;font-size:14px;line-height:22px;color:#9C9A96}}
.lede b{{color:#EDEDEB;font-weight:600}}
.grid{{display:grid;grid-template-columns:minmax(0,1fr) 400px;gap:32px;align-items:start}}
.win{{width:1280px;max-width:100%;height:780px;border-radius:14px;border:1px solid #3B3936;background:#131210;overflow:hidden;display:flex;flex-direction:column;box-shadow:0 30px 80px rgba(0,0,0,.5)}}
.chrome{{height:36px;display:flex;align-items:center;gap:8px;padding:0 14px;border-bottom:1px solid #262523;background:#0B0A09}}
.chrome i{{width:11px;height:11px;border-radius:50%;background:#2F2D2B}}
.screen{{flex:1;overflow:auto;padding:16px 24px 24px;display:flex;flex-direction:column;gap:16px}}
.hdr{{display:flex;align-items:center;gap:12px}}
.hdr h2{{margin:0;font-size:20px}}
.hdr h2 span{{font-family:'Barlow Condensed',sans-serif;font-size:18px;color:#9C9A96;font-weight:600}}
.hdr .sort{{margin-left:auto;display:flex;gap:4px;padding:4px;border-radius:12px;background:#1A1917;border:1px solid #2F2D2B;font-size:12px;font-weight:700}}
.hdr .sort span{{padding:7px 12px;border-radius:8px;color:#9C9A96}}
.hdr .sort span.on{{background:#B8331F;color:#fff}}
.pick{{appearance:none;border:0;background:transparent;color:inherit;font:inherit;cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:8px;padding:6px;border-radius:12px}}
.pick:focus-visible{{outline:2px solid #EDEDEB;outline-offset:2px}}
.can{{display:block;overflow:visible;transition:opacity 300ms {EASE},filter 300ms {EASE},transform 300ms {EASE}}}
.can .led,.can .glow{{transform-box:fill-box;transform-origin:center;opacity:0}}
.can .edge{{opacity:0;transition:opacity 120ms linear}}
.can.sel .edge,.can.sel .led{{opacity:1}}
.can.sel{{transform:scale(1.03)}}
.can.dim{{opacity:.45;filter:blur(2px);transform:scale(.97)}}
.nm{{max-width:110px;font-size:13px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:#9C9A96}}
.nm.on{{color:#EDEDEB}}
.nm.sm{{max-width:80px;font-size:12px}}
.shelf{{display:flex;flex-wrap:wrap;gap:20px;align-items:flex-start}}
.unfold{{position:relative;border:1px solid #2F2D2B;border-radius:12px;background:#1A1917}}
.notch{{position:absolute;top:-8px;width:14px;height:14px;background:#1A1917;border-left:1px solid #2F2D2B;border-top:1px solid #2F2D2B;transform:rotate(45deg);transition:left 300ms {EASE}}}
.strip{{width:560px;border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;overflow:hidden;align-self:stretch}}
.frame3{{flex:1;display:flex;border:1px solid #2F2D2B;border-radius:12px;overflow:hidden;min-height:0}}
.side3{{width:250px;display:grid;grid-template-columns:repeat(2,1fr);align-content:start;gap:6px;padding:14px;border-right:1px solid #262523;background:#161513}}
.main3{{flex:1;background:#1A1917;overflow:auto}}
.d4{{display:flex;flex-direction:column;gap:12px;flex:1;min-height:0}}
.band{{display:flex;gap:6px;padding:8px 10px;border:1px solid #2F2D2B;border-radius:12px;background:#161513;overflow-x:auto}}
.band .pick{{flex-direction:row;gap:10px;padding:6px 12px}}
.wide4{{flex:1;border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;overflow:auto}}
.dhead{{display:flex;align-items:center;gap:14px;padding:14px 16px 10px}}
.dhead .can{{transform:none;filter:none;opacity:1}}
.dtitle b{{display:block;font-size:17px}}
.dtitle span{{font-family:'Barlow Condensed',sans-serif;font-size:12px;letter-spacing:.06em;color:#6E6C68}}
.lines{{display:flex;flex-direction:column;padding:2px 0 6px}}
.lines.two{{display:grid;grid-template-columns:1fr 1fr;column-gap:24px;grid-auto-flow:column;grid-template-rows:repeat(4,auto)}}
.ln{{height:34px;display:flex;align-items:center;gap:12px;padding-right:12px;font-size:13px;border-top:1px solid #262523}}
.ln .c{{width:4px;align-self:stretch}}
.ln .n{{font-family:'Barlow Condensed',sans-serif;font-weight:700;color:#8A8781;width:22px}}
.ln .rn{{flex:1;min-width:0;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.ln .f{{font-size:12px;color:#8A8781}}
.ln.e{{color:#8A8781}}.ln.e .rn{{font-weight:500}}
.foot{{display:flex;align-items:center;gap:8px;padding:8px 12px 12px;border-top:1px solid #262523}}
.last{{flex:1;min-width:0;font-family:'Barlow Condensed',sans-serif;font-size:14px;font-weight:600;color:#9C9A96;white-space:pre}}
.ic{{width:40px;height:40px;border:0;border-radius:8px;background:transparent;color:#EDEDEB;display:flex;align-items:center;justify-content:center}}
.save{{height:34px;padding:0 12px;border:0;border-radius:8px;background:#E6E3DD;color:#131210;font:inherit;font-size:12px;font-weight:700}}
.rail{{display:flex;flex-direction:column;gap:14px}}
.plate{{border:1px solid #2F2D2B;border-radius:14px;background:#1A1917;overflow:hidden}}
.plate .h{{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:13px;letter-spacing:.08em}}
.plate .h span{{font-family:-apple-system,'Noto Sans KR',sans-serif;font-weight:600;font-size:11px;letter-spacing:0;color:#5C5954}}
.chips{{display:grid;grid-template-columns:1fr 1fr;gap:6px;padding:10px}}
.chip{{appearance:none;border:1px solid #2F2D2B;background:#131210;color:#C9C7C2;border-radius:9px;height:40px;font:600 13px -apple-system,'Noto Sans KR',sans-serif;display:flex;align-items:center;gap:8px;padding:0 12px;cursor:pointer}}
.chip i{{font-style:normal;font-family:'Barlow Condensed',sans-serif;font-weight:700;color:#9C9A96}}
.chip.on{{background:#B8331F;border-color:#B8331F;color:#fff}}
.chip.on i{{color:#FFD9D2}}
.chip.rec::after{{content:'권장';margin-left:auto;font-size:10px;color:#E85A47}}
.chip.on.rec::after{{color:#FFD9D2}}
.spec{{padding:14px 16px;display:grid;grid-template-columns:52px 1fr;gap:8px 12px;font-size:13px;line-height:20px;color:#C9C7C2;margin:0}}
.spec dt{{color:#6E6C68;font-family:'Barlow Condensed',sans-serif;letter-spacing:.06em}}
.spec dd{{margin:0}}
.spec .what{{grid-column:1/-1;color:#EDEDEB;font-size:14.5px;line-height:23px}}
.same{{border:1px solid #2A2826;border-radius:14px;padding:14px 16px;font-size:13px;line-height:21px;color:#9C9A96;background:#141311}}
.same b{{color:#EDEDEB}}
@media (prefers-reduced-motion: reduce){{.win *{{animation:none!important;transition:none!important}}.can.dim{{filter:none;transform:none}}}}
{keyframes}'''

    html = f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>필름 통 상세 배치</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&display=swap" rel="stylesheet">
<style>{css}</style>
</helmet>
<div class="page">
  <div class="top">
    <div><div class="eyebrow">FILM CANISTER · WIDE WINDOW</div><h1 class="title">넓은 창에서 고른 세트 보기<small>{{{{spec.title}}}}</small></h1></div>
    <p class="lede">상세가 <b>떠 있는 카드(팝업)로 뜨지 않는</b> 배치 네 가지. 오른쪽에서 고르고 창 안의 <b>통을 누르면</b> 휴대폰과 같은 움직임(누름 → 점등 → 펼침 → 줄 차례로)이 재생된다.</p>
  </div>
  <div class="grid">
    <div class="win"><div class="chrome"><i></i><i></i><i></i></div>
      <div class="screen {{{{stageCls}}}}"><div class="hdr"><h2>세트 <span>4</span></h2><div class="sort"><span class="on">최근 저장</span><span>이름</span></div></div>{d1}{d2}{d3}{d4}</div></div>
    <div class="rail">
      <div class="plate"><div class="h">DETAIL LAYOUT<span>고른 세트 보기</span></div>{chips}
        <dl class="spec"><dd class="what">{{{{spec.what}}}}</dd><dt>좋은 점</dt><dd>{{{{spec.good}}}}</dd><dt>아쉬운 점</dt><dd>{{{{spec.bad}}}}</dd></dl></div>
      <div class="same"><b>네 안 모두 같은 움직임(휴대폰 P2 와 같음)</b> · 통을 누르면 98% 로 눌렸다 돌아오고, 뚜껑 점이 튀어나오듯 켜지며 빛이 퍼진다. 나머지 통은 흐려지며 물러나고, 상세는 펼쳐지거나(D1·D2) 내용이 바뀌며, C1–C7 줄이 40ms 간격으로 12px 떠오른다. 떠 있는 그림자·가림막은 없다. 움직임 줄이기를 켜면 바로 바뀐다.</div>
    </div>
  </div>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":960}}}}'>
const DATA = {data};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'D1', tick = st.tick || 0, sel = st.sel ?? 0;
    const go = (patch) => this.setState({{ ...patch, tick: tick + 1 }});
    const sets = DATA.sets.map((s) => {{
      const on = s.i === sel;
      return {{
        ...s,
        on: on ? 'true' : 'false',
        open: on,
        canCls: on ? 'sel' : 'dim',
        nameCls: on ? 'on' : '',
        label: s.name + ', 슬롯 ' + s.n + '개',
        pick: () => go({{ sel: s.i }}),
      }};
    }});
    const p = {{ ...sets[sel], canCls: 'sel' }};
    return {{
      sets, p,
      stageCls: 'p' + (tick % 2),
      isD1: mode === 'D1', isD2: mode === 'D2', isD3: mode === 'D3', isD4: mode === 'D4',
      notchLeft: 6 + sel * 136 + 52 - 7,
      spec: DATA.specs[mode],
      modes: DATA.modes.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === 'D1' ? 'rec' : ''].join(' '), pick: () => go({{ mode: o.k }}) }})),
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
    with open(os.path.join(sys.argv[1], 'FilmDetail.dc.html'), 'w') as f:
        f.write(html)
    print('ok', len(html))
