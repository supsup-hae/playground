"""Builds FilmStudio.dc.html: one interactive board to try the S1 film canister.

Pick the lettering (T1-T4), colour (C1-C4) and selection motion (A1-A5), then
press a canister (or a phone row) to play the motion. Usage:
    python3 tools/film_studio.py canvas
"""
import json
import re
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from film_boards import (BODY, CELL_EDGE, LONG, SETS, SILVER, contrast, filled,  # noqa: E402
                         first, short, to_lab, tone)

COLOR_MODES = ['C1', 'C2', 'C3', 'C4']
CELL_W = (60 - 1.2 * 6) / 7


def set_data(i, name, cols):
    f = first(cols)
    body = {'C1': BODY, 'C2': tone(f, 0.32, 0.55), 'C3': BODY, 'C4': BODY}
    cap = {m: (tone(f, 0.72, 0.9) if m == 'C3' else SILVER) for m in COLOR_MODES}
    nub = {m: (tone(cap[m], to_lab(cap[m])[0] - 0.22) if m == 'C3' else '#9C9A96') for m in COLOR_MODES}
    deep = {m: (tone(body[m], max(to_lab(body[m])[0] - 0.08, 0.12)) if body[m] != BODY else '#1C1B19') for m in COLOR_MODES}
    chars = list(short(name.replace(' ', ''), 6))
    return {
        'i': i, 'name': name, 'n': filled(cols), 'set': f'SET {i + 1:02d}',
        'short7': short(name, 7), 'chars': chars + [''] * (6 - len(chars)),
        'body': body, 'cap': cap, 'nub': nub, 'deep': deep,
        'stripes': [tone(c, 0.34, 0.6) if c else BODY for c in cols],
        'cells': [{'fill': c or 'none', 'stroke': CELL_EDGE if c else '#5E5C59', 'on': bool(c)} for c in cols],
        'recipes': [{'c': c or 'transparent', 'n': f'C{k + 1}', 'cls': '' if c else 'e', 'name': (['Recipe 1', 'Recipe 2', 'Recipe 3', 'CAFE-ETERNA', 'Recipe 5', 'Recipe 6', 'Recipe 7'][k] if c else '비워 둠')} for k, c in enumerate(cols)],
        **{f'cf{k}': (c or 'none') for k, c in enumerate(cols)},
        **{f'cs{k}': (CELL_EDGE if c else '#5E5C59') for k, c in enumerate(cols)},
        **{f'st{k}': (tone(c, 0.34, 0.6) if c else BODY) for k, c in enumerate(cols)},
        **{f'ch{k}': ch for k, ch in enumerate(chars + [''] * (6 - len(chars)))},
    }


DATA = [set_data(i, n, c) for i, (n, c) in enumerate(SETS[:3] + [LONG])]

LETTERS = [('T1', '숫자만'), ('T2', '세로쓰기'), ('T3', '실버 라벨'), ('T4', '음각')]
COLORS = [('C1', '칸에만'), ('C2', '몸체 톤'), ('C3', '뚜껑 색'), ('C4', '세로 줄')]
ANIMS = [
    ('A1', '들어 올림', {'time': '260ms', 'curve': 'AppMotion.ease (튐 없음)', 'what': '누른 통이 8px 떠오르고 바닥 그림자가 줄어든다', 'freq': '하루 여러 번 → 짧게. 통과', 'reduce': '떠오름 없이 테두리·점만'}),
    ('A2', '뚜껑 점등', {'time': '점 160ms · 빛 퍼짐 320ms', 'curve': 'AppMotion.ease', 'what': '움직임 없이 뚜껑의 빨간 점이 켜지며 빛이 한 번 퍼진다', 'freq': '가장 작은 피드백, 자주 눌러도 거슬리지 않음. 통과', 'reduce': '점·테두리만'}),
    ('A3', '필름 당김', {'time': '끝 나옴 240ms + 칸 30ms 간격 ≈ 420ms', 'curve': 'AppMotion.ease, 칸은 흐림→선명', 'what': '필름 끝이 나오고 C1–C7 칸이 차례로 또렷해진다', 'freq': '조금 길다. 세트 편집을 처음 열 때 알맞음', 'reduce': '칸이 한 번에 켜짐'}),
    ('A4', '초점 당기기', {'time': '300ms', 'curve': 'AppMotion.ease', 'what': '고른 통은 또렷하게 3% 커지고, 나머지는 흐려지며(2px) 물러난다. 앱의 "상세 열기 = 초점 당기기"와 같은 말', 'freq': '세트를 고르는 순간에만, 한 번. 통과', 'reduce': '흐림·크기 없이 테두리·점만'}),
    ('A5', '빛 지나감', {'time': '560ms, 한 번', 'curve': 'AppMotion.ease', 'what': '고른 통 위로 옅은 빛 띠가 한 번 지나간다. 제품 사진의 반사광처럼', 'freq': '드물게 쓰는 곳(저장 성공 등)에 더 맞음', 'reduce': '빛 없이 테두리·점만'}),
]
SPECS = {k: dict(v, title=t) for k, t, v in ANIMS}

EASE = 'cubic-bezier(.22,1,.36,1)'


def keyframes():
    css = ''
    for p in (0, 1):
        css += f'''
@keyframes lift{p}{{from{{transform:translateY(0)}}to{{transform:translateY(-8px)}}}}
@keyframes floor{p}{{from{{transform:scaleX(1);opacity:.5}}to{{transform:scaleX(.78);opacity:.22}}}}
@keyframes edge{p}{{from{{opacity:0}}to{{opacity:1}}}}
@keyframes led{p}{{from{{opacity:0;transform:scale(.6)}}to{{opacity:1;transform:scale(1)}}}}
@keyframes glow{p}{{0%{{opacity:0;transform:scale(.8)}}35%{{opacity:.55}}100%{{opacity:0;transform:scale(2.6)}}}}
@keyframes tongue{p}{{from{{transform:translateX(0)}}to{{transform:translateX(8px)}}}}
@keyframes cell{p}{{from{{opacity:.15;filter:blur(1.2px)}}to{{opacity:1;filter:blur(0)}}}}
@keyframes focus{p}{{from{{transform:scale(1);filter:blur(0)}}to{{transform:scale(1.03);filter:blur(0)}}}}
@keyframes dim{p}{{from{{transform:scale(1);filter:blur(0);opacity:1}}to{{transform:scale(.97);filter:blur(2px);opacity:.45}}}}
@keyframes sheen{p}{{from{{transform:translateX(-90px)}}to{{transform:translateX(110px)}}}}
@keyframes open{p}{{from{{clip-path:inset(0 0 100% 0);opacity:.6}}to{{clip-path:inset(0 0 0 0);opacity:1}}}}
.p{p}.sel .edge{{animation:edge{p} 120ms linear both}}
.p{p}.sel .led{{animation:led{p} 160ms {EASE} both}}
.p{p}.A1.sel .lift{{animation:lift{p} 260ms {EASE} both}}
.p{p}.A1.sel .floor{{animation:floor{p} 260ms {EASE} both}}
.p{p}.A2.sel .glow{{animation:glow{p} 320ms {EASE} both}}
.p{p}.A3.sel .tongue{{animation:tongue{p} 240ms {EASE} both}}
.p{p}.A3.sel .cell{{animation:cell{p} 180ms {EASE} both;animation-delay:calc(var(--i) * 30ms)}}
.p{p}.A4.sel{{animation:focus{p} 300ms {EASE} both}}
.p{p}.A4.dim{{animation:dim{p} 300ms {EASE} both}}
.p{p}.A5.sel .sheen{{animation:sheen{p} 560ms {EASE} both}}
.p{p} .open{{animation:open{p} 440ms {EASE} both}}
'''
    return css


def cells_svg():
    out = ''
    for k in range(7):
        x = 20 + k * (CELL_W + 1.2)
        out += (f'<rect class="cell" style="--i:{k}" x="{x:.2f}" y="90" width="{CELL_W:.2f}" height="12" rx="1" '
                f'fill="{{{{s.cf{k}}}}}" stroke="{{{{s.cs{k}}}}}" stroke-width=".8"/>')
    return out


def stripes_svg():
    w = 72 / 7
    return ''.join(f'<rect x="{14 + k * w:.2f}" y="21" width="{w + .3:.2f}" height="102" fill="{{{{s.st{k}}}}}"/>' for k in range(7))


def show(key):
    return f'display="{{{{s.{key}}}}}"'


CAN = f'''<button class="canbtn" type="button" aria-label="{{{{s.label}}}}" onClick="{{{{s.pick}}}}"><svg class="can {{{{s.cls}}}}" width="170" height="238" viewBox="0 0 100 140" aria-hidden="true">
<defs><clipPath id="body{{{{s.i}}}}"><rect x="14" y="21" width="72" height="102"/></clipPath></defs>
<ellipse class="floor" cx="50" cy="137" rx="38" ry="2.6" fill="#000" opacity=".5"/>
<g class="lift">
<rect x="40" y="2" width="20" height="9" rx="2" fill="{{{{s.nub}}}}"/>
<rect x="10" y="10" width="80" height="11" rx="3.5" fill="{{{{s.cap}}}}"/>
<circle class="glow" cx="78" cy="15.5" r="4" fill="#E85A47" opacity="0"/>
<circle class="led" cx="78" cy="15.5" r="2.4" fill="#E85A47"/>
<rect x="14" y="21" width="72" height="102" fill="{{{{s.body}}}}"/>
<g {show('dC4')}>{stripes_svg()}</g>
<g {show('dT1')}><text x="22" y="74" class="num" font-size="34" fill="#EDEDEB">{{{{s.n}}}}<tspan font-size="11" fill="#9C9A96">/7</tspan></text></g>
<g {show('dT2')}>''' + ''.join(
    f'<text x="27" y="{36 + k * 11}" text-anchor="middle" class="kr" font-size="10" fill="#EDEDEB">{{{{s.ch{k}}}}}</text>' for k in range(6)) + f'''<text x="80" y="84" text-anchor="end" class="num" font-size="22" fill="#EDEDEB">{{{{s.n}}}}<tspan font-size="9" fill="#9C9A96">/7</tspan></text></g>
<g {show('dT3')}><rect x="14" y="30" width="72" height="22" fill="#DCD9D2"/><text x="20" y="44.5" class="kr" font-size="9.5" fill="#131210">{{{{s.short7}}}}</text><text x="22" y="80" class="num" font-size="28" fill="#EDEDEB">{{{{s.n}}}}<tspan font-size="10" fill="#9C9A96">/7</tspan></text></g>
<g {show('dT4')}><text x="20" y="36.9" class="num sm" font-size="6.5" fill="rgba(255,255,255,.16)">{{{{s.set}}}}</text><text x="20" y="36" class="num sm" font-size="6.5" fill="{{{{s.deep}}}}">{{{{s.set}}}}</text><text x="20" y="50.9" class="kr" font-size="9.5" fill="rgba(255,255,255,.16)">{{{{s.short7}}}}</text><text x="20" y="50" class="kr" font-size="9.5" fill="{{{{s.deep}}}}">{{{{s.short7}}}}</text><text x="20" y="82.9" class="num" font-size="30" fill="rgba(255,255,255,.16)">{{{{s.n}}}}/7</text><text x="20" y="82" class="num" font-size="30" fill="{{{{s.deep}}}}">{{{{s.n}}}}/7</text></g>
{cells_svg()}
<g clip-path="url(#body{{{{s.i}}}})"><rect class="sheen" x="-10" y="21" width="26" height="102" fill="url(#sheenG)" transform="skewX(-14)"/></g>
<rect class="edge" x="14" y="21" width="72" height="102" fill="none" stroke="#E85A47" stroke-width="2"/>
<rect x="86" y="44" width="4" height="56" fill="#131210"/>
<rect class="tongue" x="90" y="52" width="7" height="20" rx="2" fill="#5E5C59"/>
<rect x="10" y="123" width="80" height="11" rx="3.5" fill="{{{{s.cap}}}}"/>
</g></svg></button>'''

MINI = '''<svg class="mini" width="30" height="42" viewBox="0 0 100 140" aria-hidden="true">
<rect x="40" y="2" width="20" height="9" rx="2" fill="{{s.nub}}"/><rect x="10" y="10" width="80" height="11" rx="3.5" fill="{{s.cap}}"/>
<rect x="14" y="21" width="72" height="102" fill="{{s.body}}"/>''' + ''.join(
    f'<rect x="{20 + k * (CELL_W + 1.2):.2f}" y="56" width="{CELL_W:.2f}" height="40" rx="2" fill="{{{{s.cf{k}}}}}" stroke="{{{{s.cs{k}}}}}" stroke-width="3"/>' for k in range(7)) + '''
<rect x="10" y="123" width="80" height="11" rx="3.5" fill="{{s.cap}}"/></svg>'''

CSS = '''
body{margin:0;background:#0E0D0C;word-break:keep-all;overflow-wrap:break-word;-webkit-font-smoothing:antialiased}
.page{max-width:1920px;margin:0 auto;padding:40px 48px 56px;box-sizing:border-box;color:#EDEDEB;font-family:-apple-system,'Noto Sans KR',sans-serif}
.top{display:flex;align-items:flex-end;justify-content:space-between;gap:24px;flex-wrap:wrap;margin-bottom:28px}
.eyebrow{font-family:'Barlow Condensed',sans-serif;font-size:13px;letter-spacing:.24em;color:#E85A47;font-weight:600}
.title{font-family:'Barlow Condensed',sans-serif;font-size:64px;line-height:1;font-weight:700;letter-spacing:-.01em;margin:6px 0 0}
.title small{font-size:.42em;color:#9C9A96;font-weight:500;letter-spacing:.02em;margin-left:14px}
.lede{max-width:560px;font-size:14px;line-height:22px;color:#9C9A96}
.lede b{color:#EDEDEB;font-weight:600}
.grid{display:grid;grid-template-columns:minmax(0,1fr) 400px;gap:28px}
.scene{position:relative;border-radius:20px;overflow:hidden;min-height:640px;background:radial-gradient(ellipse 70% 60% at 50% 38%,#26241F 0%,#171614 55%,#0E0D0C 100%);border:1px solid #2A2826}
.scene::after{content:'';position:absolute;left:6%;right:6%;top:387px;height:1px;background:linear-gradient(90deg,transparent,#3B3936 20%,#3B3936 80%,transparent)}
.shelf{position:absolute;left:0;right:0;top:150px;display:flex;justify-content:center;gap:64px}
.slot{display:flex;flex-direction:column;align-items:center;gap:84px;width:190px}
.slot .cap2{font-size:13px;color:#9C9A96;text-align:center;line-height:18px}
.slot .cap2 b{display:block;color:#EDEDEB;font-weight:600}
.canbtn{appearance:none;background:none;border:0;padding:0;margin:0;cursor:pointer;border-radius:8px;display:block}
.canbtn:focus-visible{outline:2px solid #E85A47;outline-offset:6px}
.can{display:block;overflow:visible;-webkit-box-reflect:below 6px linear-gradient(transparent 62%,rgba(255,255,255,.13));transform-box:view-box;transform-origin:50% 100%}
.can .lift,.can .floor,.can .led,.can .glow,.can .tongue,.can .cell,.can .sheen{transform-box:fill-box;transform-origin:center}
.can .edge,.can .led{opacity:0}
.can.sel .edge,.can.sel .led{opacity:1}
.can .num{font-family:'Barlow Condensed',sans-serif;font-weight:700;font-variant-numeric:tabular-nums}
.can .num.sm{font-weight:600;letter-spacing:.05em}
.can .kr{font-family:'Noto Sans KR',sans-serif;font-weight:700}
.hint{position:absolute;left:28px;bottom:22px;font-family:'Barlow Condensed',sans-serif;font-size:12px;letter-spacing:.14em;color:#6E6C68}
.rail{display:flex;flex-direction:column;gap:14px}
.plate{border:1px solid #2F2D2B;border-radius:14px;background:#1A1917;overflow:hidden}
.plate .h{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:13px;letter-spacing:.08em}
.plate .h span{font-family:-apple-system,'Noto Sans KR',sans-serif;font-weight:600;font-size:11px;letter-spacing:0;color:#5C5954}
.chips{display:grid;grid-template-columns:repeat(2,1fr);gap:6px;padding:10px}
.chips.three{grid-template-columns:repeat(3,1fr)}
.chip{appearance:none;border:1px solid #2F2D2B;background:#131210;color:#C9C7C2;border-radius:9px;height:36px;font:600 13px -apple-system,'Noto Sans KR',sans-serif;display:flex;align-items:center;gap:8px;padding:0 10px;cursor:pointer;transition:background-color 120ms,border-color 120ms,transform 120ms}
.chip i{font-style:normal;font-family:'Barlow Condensed',sans-serif;font-weight:700;color:#9C9A96}
.chip:active{transform:scale(.98)}
.chip.on{background:#B8331F;border-color:#B8331F;color:#fff}
.chip.on i{color:#FFD9D2}
.chip.rec::after{content:'권장';margin-left:auto;font-size:10px;color:#E85A47}
.chip.on.rec::after{color:#FFD9D2}
.spec{padding:12px 14px;display:grid;grid-template-columns:62px 1fr;gap:6px 10px;font-size:12.5px;line-height:19px;color:#C9C7C2}
.spec dt{color:#6E6C68;font-family:'Barlow Condensed',sans-serif;letter-spacing:.06em}
.spec dd{margin:0}
.spec .what{grid-column:1/-1;color:#EDEDEB;font-size:13.5px;line-height:21px;margin-bottom:4px}
.replay{appearance:none;border:0;height:40px;border-radius:10px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}
.replay:active{transform:scale(.98)}
.lower{display:grid;grid-template-columns:400px minmax(0,1fr);gap:28px;margin-top:28px;align-items:start}
.phone{width:400px;box-sizing:border-box;border:1px solid #2F2D2B;border-radius:34px;background:#131210;padding:18px 14px 22px;display:flex;flex-direction:column;gap:6px}
.phone .bar{display:flex;justify-content:space-between;font-weight:700;font-size:17px;padding:0 6px 8px}
.phone .bar i{font-style:normal;color:#9C9A96;font-weight:400}
.row{appearance:none;width:100%;text-align:start;color:inherit;font:inherit;display:flex;align-items:center;gap:12px;border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;padding:6px 14px;cursor:pointer;position:relative;z-index:1;transition:border-color 120ms}
.row.on{border-color:#E85A47}
.row .mid{flex:1;min-width:0;display:flex;flex-direction:column}
.row .mid b{font-size:14px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.row .mid span{font-family:'Barlow Condensed',sans-serif;font-size:11px;letter-spacing:.06em;color:#6E6C68}
.row .cnt{font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:22px;font-variant-numeric:tabular-nums}
.row .cnt small{font-size:12px;color:#9C9A96}
.open{border:1px solid #2F2D2B;border-top:0;border-radius:0 0 12px 12px;margin-top:-14px;padding-top:8px;background:#1A1917;overflow:hidden}
.sr{height:30px;display:flex;align-items:center;gap:10px;padding-right:12px;font-size:12.5px;border-top:1px solid #262523}
.sr .c{width:4px;align-self:stretch}
.sr .n{font-family:'Barlow Condensed',sans-serif;font-weight:700;color:#9C9A96;width:20px}
.sr.e{color:#5E5C59}
.notes{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}
.notes div{border:1px solid #2A2826;border-radius:14px;padding:14px 16px;font-size:13px;line-height:20px;color:#9C9A96;background:#141311}
.notes b{display:block;color:#EDEDEB;font-size:14px;margin-bottom:4px}
.notes code{font-size:12px;color:#C9C7C2}
@media (prefers-reduced-motion: reduce){
  .can,.can *,.open{animation:none!important;transition:none!important}
}
'''


def build():
    anims = [{'k': k, 't': t} for k, t, _ in ANIMS]
    data = json.dumps({'sets': DATA, 'letters': [{'k': k, 't': t} for k, t in LETTERS],
                       'colors': [{'k': k, 't': t} for k, t in COLORS], 'anims': anims, 'specs': SPECS},
                      ensure_ascii=False)
    shelf = f'''<sc-for list="{{{{sets}}}}" as="s" hint-placeholder-count="4"><div class="slot">{CAN}<div class="cap2"><b>{{{{s.name}}}}</b>{{{{s.set}}}}</div></div></sc-for>'''

    def chips(lst, cur, fn, cls='', rec=''):
        return (f'<div class="chips {cls}"><sc-for list="{{{{{lst}}}}}" as="o" hint-placeholder-count="4"><button class="chip {{{{o.cls}}}}" type="button" '
                f'onClick="{{{{o.pick}}}}"><i>{{{{o.k}}}}</i>{{{{o.t}}}}</button></sc-for></div>')

    rows = f'''<sc-for list="{{{{sets}}}}" as="s" hint-placeholder-count="4"><button type="button" class="row {{{{s.rowCls}}}}" aria-label="{{{{s.label}}}}" onClick="{{{{s.pick}}}}">{MINI}<div class="mid"><b>{{{{s.name}}}}</b><span>{{{{s.set}}}}</span></div><span class="cnt">{{{{s.n}}}}<small>/7</small></span></button>
<sc-if value="{{{{s.open}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="{{{{parity}}}}"><div class="open"><sc-for list="{{{{s.recipes}}}}" as="r" hint-placeholder-count="7"><div class="sr {{{{r.cls}}}}"><span class="c" style="background:{{{{r.c}}}}"></span><span class="n">{{{{r.n}}}}</span>{{{{r.name}}}}</div></sc-for></div></div></sc-if></sc-for>'''

    return f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>필름 통 스튜디오</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&display=swap" rel="stylesheet">
<style>{CSS}{keyframes()}</style>
</helmet>
<svg width="0" height="0" style="position:absolute"><defs><linearGradient id="sheenG" x1="0" x2="1"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".5" stop-color="#fff" stop-opacity=".28"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient></defs></svg>
<div class="page">
  <div class="top">
    <div><div class="eyebrow">FILM CANISTER · S1 · STUDIO</div><h1 class="title">필름 통 직접 눌러 보기<small>{{{{spec.title}}}} · {{{{letter}}}} · {{{{color}}}}</small></h1></div>
    <p class="lede">오른쪽에서 <b>글자 · 색 · 고를 때</b>를 바꾸고, 통이나 휴대폰 줄을 <b>누르면</b> 그 움직임이 한 번 재생된다. 같은 통을 다시 눌러도, "다시 재생"을 눌러도 처음부터 다시.</p>
  </div>
  <div class="grid">
    <div class="scene"><div class="shelf {{{{parity}}}}">{shelf}</div><div class="hint">TAP A CANISTER</div></div>
    <div class="rail">
      <div class="plate"><div class="h">LETTERING<span>글자 각인</span></div>{chips('letters', 'letter', 'setLetter', '', 'T1')}</div>
      <div class="plate"><div class="h">COLOUR<span>색</span></div>{chips('colors', 'color', 'setColor', '', 'C1')}</div>
      <div class="plate"><div class="h">ON SELECT<span>고를 때</span></div>{chips('anims', 'anim', 'setAnim', '', 'A4')}
        <dl class="spec"><dd class="what">{{{{spec.what}}}}</dd><dt>시간</dt><dd>{{{{spec.time}}}}</dd><dt>곡선</dt><dd>{{{{spec.curve}}}}</dd><dt>빈도</dt><dd>{{{{spec.freq}}}}</dd><dt>줄인 움직임</dt><dd>{{{{spec.reduce}}}}</dd></dl></div>
      <button class="replay" type="button" onClick="{{{{replay}}}}">다시 재생</button>
    </div>
  </div>
  <div class="lower">
    <div class="phone"><div class="bar">세트<i>+</i></div>{rows}</div>
    <div class="notes">
      <div><b>설치한 스킬로 정한 것 · 움직임</b><code>design-motion-principles</code>(설치 15K): 휴대폰·데스크톱 앱이라 Jakub(다듬은 미세함) 중심, Emil(절제) 보조. 튐 없는 감속 곡선, 흐림은 "초점이 옮겨감"의 신호로만, transform·opacity·filter 만 움직이고, 반복 재생 없이 누를 때 한 번. 줄인 움직임 설정이면 모두 끈다.</div>
      <div><b>· 작은 반응</b><code>microinteractions</code>(설치 7.8K): 누른 즉시(120ms) 테두리·뚜껑 점이 켜지고, 새 요소를 띄우지 않고 통 자체가 반응한다. 피드백 크기는 일의 크기에 맞춘다(고르기 = 작게, 펼치기 = 크게).</div>
      <div><b>· 글자</b><code>better-typography</code>(설치 47K): 글꼴은 Barlow Condensed·Noto Sans KR 둘만, 숫자는 고정폭, 작은 대문자는 자간 .05em, 긴 이름은 … 로 자르고 줄 안에 전체 이름.</div>
      <div><b>· 색 · 구성</b><code>color-system</code>(설치 3.1K): 레시피 색은 톤 단계로만 쓰고 칸 테두리로 부품 대비 3:1 이상. <code>design-taste-frontend</code>(설치 832K)에서는 한 화면 한 주제, 같은 좌우 여백, 조용한 누름 반응(0.98)만 가져왔다(웹사이트용 규칙은 쓰지 않음).</div>
    </div>
  </div>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":1340}}}}'>
const DATA = {data};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const sel = st.sel ?? 0, letter = st.letter || 'T1', color = st.color || 'C1', anim = st.anim || 'A4', tick = st.tick || 0;
    const go = (patch) => this.setState({{ ...patch, tick: tick + 1 }});
    const parity = 'p' + (tick % 2);
    const shown = (on) => (on ? 'inline' : 'none');
    const chips = (list, cur, key, rec) => list.map((o) => ({{
      ...o,
      cls: [o.k === cur ? 'on' : '', o.k === rec ? 'rec' : ''].join(' '),
      pick: () => go({{ [key]: o.k }}),
    }}));
    const sets = DATA.sets.map((s) => ({{
      ...s,
      body: s.body[color], cap: s.cap[color], nub: s.nub[color], deep: s.deep[color],
      dC4: shown(color === 'C4'),
      dT1: shown(letter === 'T1'), dT2: shown(letter === 'T2'), dT3: shown(letter === 'T3'), dT4: shown(letter === 'T4'),
      cls: [parity, anim, s.i === sel ? 'sel' : 'dim'].join(' '),
      rowCls: s.i === sel ? 'on' : '',
      open: s.i === sel,
      label: s.name + ', ' + s.n + '/7' + (s.i === sel ? ', 고름' : ''),
      pick: () => go({{ sel: s.i }}),
    }}));
    return {{
      sets, letter, color, anim, parity,
      spec: DATA.specs[anim],
      letters: chips(DATA.letters, letter, 'letter', 'T1'),
      colors: chips(DATA.colors, color, 'color', 'C1'),
      anims: chips(DATA.anims, anim, 'anim', 'A4'),
      replay: () => go({{}}),
    }};
  }}
}}
</script>
</body>
</html>
'''


if __name__ == '__main__':
    out = os.path.join(sys.argv[1], 'FilmStudio.dc.html')
    html = build()
    assert html.count('<svg class="can') == 1 and '{{s.cf6}}' in html
    holes = re.findall(r'\{\{([^}]*)\}\}', html.split('<script type="text/x-dc"')[0])
    bad = [h for h in holes if not re.fullmatch(r"\s*(\$?[A-Za-z_][\w$]*(\.[\w$]+)*|true|false|null|-?\d+(\.\d+)?|'[^']*')\s*", h)]
    assert not bad, bad
    with open(out, 'w') as f:
        f.write(html)
    print('ok', len(html))
