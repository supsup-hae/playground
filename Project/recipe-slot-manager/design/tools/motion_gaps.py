"""Builds the motion-gap boards (2026-11-29 survey of screens with no motion):

- MotionWait.dc.html   camera tab with no camera, C1-C7 waiting W1-W5
- MotionSignIn.dc.html sign-in popup L1-L4
- MotionRest.dc.html   the other gaps, now (A) beside a candidate (B)
- WbFit.dc.html        WHITE BALANCE plate fitted to TONE's height B0-B2
- PopupMotion.dc.html  every popup now vs. a cleaner rule (2026-12-01)

Times and curves are the app's (AppMotion): press 120, fade 200, move 300,
slide 440, stagger 40, ease cubic-bezier(.22,1,.36,1). Usage:
    python3 tools/motion_gaps.py canvas
"""
import json
import os
import re
import sys

EASE = 'cubic-bezier(.22,1,.36,1)'
ACC = '#E85A47'
DIM = '#5E5C59'
LINE = '#2F2D2B'

BASE_CSS = '''
body{margin:0;background:#0E0D0C;word-break:keep-all;overflow-wrap:break-word;-webkit-font-smoothing:antialiased}
.page{max-width:1920px;margin:0 auto;padding:40px 48px 56px;box-sizing:border-box;color:#EDEDEB;font-family:-apple-system,'Noto Sans KR',sans-serif}
.top{display:flex;align-items:flex-end;justify-content:space-between;gap:24px;flex-wrap:wrap;margin-bottom:28px}
.eyebrow{font-family:'Barlow Condensed',sans-serif;font-size:13px;letter-spacing:.24em;color:#E85A47;font-weight:600}
.title{font-family:'Barlow Condensed',sans-serif;font-size:60px;line-height:1;font-weight:700;margin:6px 0 0}
.title small{font-size:.42em;color:#9C9A96;font-weight:500;margin-left:14px}
.lede{max-width:600px;font-size:14px;line-height:22px;color:#9C9A96}
.lede b{color:#EDEDEB;font-weight:600}
.grid{display:grid;grid-template-columns:440px minmax(0,1fr);gap:40px;align-items:start}
.stagewrap{border-radius:20px;background:radial-gradient(ellipse 80% 60% at 50% 30%,#26241F,#141311 70%);border:1px solid #2A2826;padding:28px 0;display:flex;justify-content:center}
.phone{position:relative;width:390px;height:820px;border-radius:44px;border:1px solid #3B3936;background:#131210;overflow:hidden;box-shadow:0 30px 80px rgba(0,0,0,.55)}
.screen{position:absolute;inset:0;overflow:hidden}
.rail{display:flex;flex-direction:column;gap:14px}
.plate{border:1px solid #2F2D2B;border-radius:14px;background:#1A1917;overflow:hidden}
.plate .h{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:13px;letter-spacing:.08em}
.plate .h span{font-family:-apple-system,'Noto Sans KR',sans-serif;font-weight:600;font-size:11px;letter-spacing:0;color:#5C5954}
.chips{display:grid;grid-template-columns:repeat(auto-fill,minmax(200px,1fr));gap:6px;padding:10px}
.chip{appearance:none;border:1px solid #2F2D2B;background:#131210;color:#C9C7C2;border-radius:9px;min-height:40px;font:600 13px -apple-system,'Noto Sans KR',sans-serif;display:flex;align-items:center;gap:8px;padding:0 12px;cursor:pointer;transition:background-color 120ms,border-color 120ms,transform 120ms;text-align:start}
.chip i{font-style:normal;font-family:'Barlow Condensed',sans-serif;font-weight:700;color:#9C9A96}
.chip:active{transform:scale(.98)}
.chip.on{background:#B8331F;border-color:#B8331F;color:#fff}
.chip.on i{color:#FFD9D2}
.chip.rec::after{content:'권장';margin-left:auto;font-size:10px;color:#E85A47}
.chip.on.rec::after{color:#FFD9D2}
.chip:focus-visible,.replay:focus-visible,.ghost:focus-visible{outline:2px solid #E85A47;outline-offset:2px}
.spec{padding:14px 16px;display:grid;grid-template-columns:62px 1fr;gap:8px 12px;font-size:13px;line-height:20px;color:#C9C7C2;margin:0}
.spec dt{color:#6E6C68;font-family:'Barlow Condensed',sans-serif;letter-spacing:.06em}
.spec dd{margin:0}
.spec .what{grid-column:1/-1;color:#EDEDEB;font-size:15px;line-height:23px}
.acts{display:flex;gap:8px;flex-wrap:wrap}
.replay{appearance:none;border:0;min-height:44px;padding:0 18px;border-radius:10px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}
.ghost{appearance:none;min-height:44px;padding:0 16px;border-radius:10px;border:1px solid #3B3936;background:transparent;color:#C9C7C2;font:600 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}
.ghost.on{border-color:#E85A47;color:#EDEDEB}
.notes{border:1px solid #2A2826;border-radius:14px;padding:14px 16px;font-size:13px;line-height:21px;color:#9C9A96;background:#141311}
.notes b{color:#EDEDEB}
.notes code{font-size:12px;color:#C9C7C2}
.tabs{position:absolute;left:0;right:0;bottom:0;height:64px;border-top:1px solid #262523;background:#131210;display:flex;justify-content:space-around;align-items:center;font-size:11px;color:#6E6C68}
.tabs b{color:#E85A47;font-weight:600}
@media (prefers-reduced-motion: reduce){.phone *,.mini *{animation:none!important;transition:none!important}}
'''


def page(title, eyebrow, heading, lede, body, script, css, height):
    return f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&display=swap" rel="stylesheet">
<style>{BASE_CSS}{css}</style>
</helmet>
<div class="page">
  <div class="top">
    <div><div class="eyebrow">{eyebrow}</div><h1 class="title">{heading}<small>{{{{spec.title}}}}</small></h1></div>
    <p class="lede">{lede}</p>
  </div>
  {body}
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":{height}}}}}'>
{script}
</script>
</body>
</html>
'''


def chips(name='modes'):
    return (f'<div class="chips"><sc-for list="{{{{{name}}}}}" as="o" hint-placeholder-count="5">'
            '<button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>')


def spec_plate(head, sub):
    return (f'<div class="plate"><div class="h">{head}<span>{sub}</span></div>{chips()}'
            '<dl class="spec"><dd class="what">{{spec.what}}</dd><dt>시간</dt><dd>{{spec.time}}</dd>'
            '<dt>지금 앱</dt><dd>{{spec.now}}</dd><dt>느낌</dt><dd>{{spec.feel}}</dd></dl></div>')


def modes_js(modes, rec):
    return json.dumps({
        'modes': [{'k': k, 't': t} for k, t, _ in modes],
        'specs': {k: dict(v, title=f'{k} {t}') for k, t, v in modes},
        'rec': rec,
    }, ensure_ascii=False)


def pct(x):
    return f'{max(0.0, min(100.0, x * 100)):.2f}%'


# ---------------------------------------------------------------- waiting

WAIT = [
    ('W1', '지금 앱', {
        'what': '번호가 350ms 마다 하나씩 빨갛게 켜져 남고, 일곱 개가 다 켜지면 한꺼번에 꺼지고 다시 돈다. 연결되면 카드가 바로 바뀐다',
        'time': '한 바퀴 2.8초 · 바뀜 0ms', 'now': 'waiting_slots.dart 그대로', 'feel': '조용하지만 색만 딱딱 바뀌어 멈춘 듯 보임. 기준'}),
    ('W2', '훑는 빛', {
        'what': '빛 띠가 C1 에서 C7 로 카드 위를 쓸고 내려가며, 지나가는 카드의 번호와 테두리가 잠깐 켜졌다 사그라든다. 연결되면 같은 띠가 한 번 더 지나가며 그 자리에 슬롯 내용이 드러난다',
        'time': '띠 1.6초 + 쉼 0.4초 · 채움 440ms × 60ms 간격', 'now': '없음(새 부품)', 'feel': '"찾는 중"이 가장 잘 읽힘. 화면 전체가 살아 있음'}),
    ('W3', '차례로 떠오름', {
        'what': '번호가 켜질 때 그 카드가 4px 떠올랐다 내려앉고 테두리가 잠깐 빨개진다. C7 뒤 한 박자 쉬고 모두 함께 꺼진다. 연결되면 카드가 40ms 간격으로 떠오르며 채워진다(앱의 다른 목록과 같은 Reveal)',
        'time': '카드 300ms × 350ms 간격 · 채움 300ms × 40ms', 'now': '번호 색만 바뀜', 'feel': '지금 것을 살린 채 가장 역동적. 앱 말투와 같음'}),
    ('W4', '케이블 선', {
        'what': '카드 왼쪽에 빨간 선이 위에서 아래로 자라며 지나는 카드의 번호를 켠다. 끝까지 가면 선이 사라지고 다시 자란다. 연결되면 선이 꽉 찬 채 켜져 있다가 카드가 차례로 채워지고 선은 사라진다',
        'time': '선 2.1초 + 쉼 0.7초 · 채움 300ms × 40ms(120ms 뒤)', 'now': '없음(새 부품)', 'feel': 'USB 로 잇는다는 뜻이 보임. 선 하나라 차분함'}),
    ('W5', '다이얼 눈금', {
        'what': '안내 줄 끝의 작은 다이얼 바늘이 눈금 일곱 개를 딸깍딸깍 옮겨 가고, 바늘이 가리키는 카드 하나만 켜진다(따라 도는 불). 연결되면 바늘이 맨 위로 돌아가고 카드가 왼쪽에서 당겨지며 채워진다',
        'time': '눈금 400ms(옮김 160ms) · 채움 300ms × 40ms', 'now': '연결 중 다이얼(DialSpinLoader.waiting)과 같은 눈금', 'feel': '셔터 다이얼 비유와 이어짐. 켜진 것이 하나라 덜 번잡함'}),
]

SLOTS = [
    ('도쿄 밤', 'CLASSIC CHROME', 'DR400 · WB AUTO R+2 B−3'),
    ('여름 필름', 'PROVIA', 'DR200 · DAYLIGHT'),
    ('흑백 거리', 'ACROS+R', 'DR400 · 그레인 약하게'),
    ('부드러운 인물', 'ASTIA', 'DR100 · 피부 약하게'),
    ('네거티브', 'CLASSIC Neg.', 'DR400 · SHADE'),
    ('영화', 'ETERNA', 'DR400 · 5500K'),
    ('리얼라 에이스', 'REALA ACE', 'DR200 · AUTO'),
]
CARD_H = 64  # card + gap, for the scan timings
LIST_H = CARD_H * 7


def wait_css():
    css = '''
.th{padding:28px 20px 6px}.th b{display:block;font-size:24px;font-weight:700}.th span{font-size:13px;color:#9C9A96}
.note{display:flex;align-items:center;gap:8px;padding:6px 20px 0;font-size:13px;color:#9C9A96}
.note svg{flex:none}
.note .dial{margin-left:auto;display:none}
.W5 .note .dial{display:block}
.help{padding:6px 20px 10px;font-size:13px;color:#9C9A96}
.list{position:relative;margin:0 20px;padding-left:10px}
.card{position:relative;height:56px;margin-bottom:8px;border:1px solid #262523;border-radius:8px;display:flex;align-items:center;gap:12px;padding:0 12px;box-sizing:border-box;background:#131210}
.card .n{font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:22px;width:34px;color:#8A8781}
.card .body{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.card .bar{display:block;height:8px;border-radius:4px;background:#1A1917}
.card .bar.s{width:28%}
.card b{font-size:14px}
.card small{font-family:'Barlow Condensed',sans-serif;font-size:11px;letter-spacing:.04em;color:#9C9A96}
.filled .card{border-color:#2F2D2B;background:#1A1917}
.filled .card .n{color:#9C9A96}
.filled .card:first-child{border-color:#E85A47;background:#201F1D}
.filled .card:first-child .n{color:#E85A47}
.band{position:absolute;left:0;right:0;top:0;height:120px;pointer-events:none;opacity:0;z-index:2;background:linear-gradient(180deg,transparent,rgba(232,90,71,.10) 45%,rgba(237,237,235,.08) 50%,rgba(232,90,71,.10) 55%,transparent)}
.wire{position:absolute;left:0;top:0;width:2px;height:@WIRE@px;background:#E85A47;opacity:0;border-radius:1px}
.veil{position:absolute;inset:0;z-index:8;background:rgba(19,18,16,.86);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;font-weight:700}
.spin{width:96px;height:96px;border-radius:50%;border:2px solid #3B3936;position:relative}
.spin i{position:absolute;left:50%;top:50%;width:8px;height:8px;margin:-4px;border-radius:50%;background:#5E5C59}
'''.replace('@WIRE@', str(LIST_H - 8))
    for k in range(7):
        css += f'.spin i:nth-child({k + 1}){{transform:rotate({k * 360 / 7:.2f}deg) translateY(-40px)}}\n'
    for p in (0, 1):
        # W1: hard switch on at its step, all off at the loop end.
        for i in range(7):
            on = (i + 1) / 8
            css += (f'@keyframes w1_{p}_{i}{{0%,{pct(on - .001)}{{color:#8A8781}}{pct(on)},99.9%{{color:{ACC}}}100%{{color:#8A8781}}}}\n'
                    f'.p{p}.W1.wait .card:nth-child({i + 3}) .n{{animation:w1_{p}_{i} 2800ms linear infinite}}\n')
        # W2: the band sweeps 0..80% of 2000ms; each card lights as it passes.
        css += (f'@keyframes band{p}{{0%{{opacity:1;transform:translateY(-120px)}}80%{{opacity:1;transform:translateY({LIST_H}px)}}81%,100%{{opacity:0;transform:translateY({LIST_H}px)}}}}\n'
                f'.p{p}.W2.wait .band{{animation:band{p} 2000ms {EASE} infinite}}\n')
        for i in range(7):
            # Band centre y = -60 + (LIST_H + 120) * e(t); approximate the
            # ease with its inverse at the card centre.
            y = i * CARD_H + 28
            f = (y + 60) / (LIST_H + 120)
            t = .8 * (1 - (1 - f) ** .45)  # inverse of the ease-out
            css += (f'@keyframes w2_{p}_{i}{{0%,{pct(t - .03)}{{color:#8A8781;border-color:#262523}}{pct(t)}{{color:{ACC};border-color:rgba(232,90,71,.6)}}{pct(t + .18)},100%{{color:#8A8781;border-color:#262523}}}}\n'
                    f'.p{p}.W2.wait .card:nth-child({i + 3}){{animation:w2_{p}_{i} 2000ms linear infinite}}\n'
                    f'.p{p}.W2.wait .card:nth-child({i + 3}) .n{{animation:w2_{p}_{i} 2000ms linear infinite}}\n')
        # W3: lift and light in turn, all off together.
        for i in range(7):
            t = (i * 350 + 200) / 3200
            css += (f'@keyframes w3c_{p}_{i}{{0%,{pct(t - .001)}{{transform:none;border-color:#262523}}{pct(t + .03)}{{transform:translateY(-4px);border-color:{ACC}}}{pct(t + .094)},100%{{transform:none;border-color:#262523}}}}\n'
                    f'@keyframes w3n_{p}_{i}{{0%,{pct(t)}{{color:#8A8781}}{pct(t + .03)},88%{{color:{ACC}}}96%,100%{{color:#8A8781}}}}\n'
                    f'.p{p}.W3.wait .card:nth-child({i + 3}){{animation:w3c_{p}_{i} 3200ms {EASE} infinite}}\n'
                    f'.p{p}.W3.wait .card:nth-child({i + 3}) .n{{animation:w3n_{p}_{i} 3200ms linear infinite}}\n')
        # W4: the wire grows over 75% of 2800ms, then fades.
        css += (f'@keyframes wire{p}{{0%{{opacity:1;clip-path:inset(0 0 100% 0)}}75%{{opacity:1;clip-path:inset(0 0 0 0)}}82%{{opacity:1}}92%,100%{{opacity:0;clip-path:inset(0 0 0 0)}}}}\n'
                f'.p{p}.W4.wait .wire{{animation:wire{p} 2800ms linear infinite}}\n')
        for i in range(7):
            t = .75 * (i * CARD_H + 28) / (LIST_H - 8)
            css += (f'@keyframes w4_{p}_{i}{{0%,{pct(t)}{{color:#8A8781}}{pct(t + .02)},82%{{color:{ACC}}}92%,100%{{color:#8A8781}}}}\n'
                    f'.p{p}.W4.wait .card:nth-child({i + 3}) .n{{animation:w4_{p}_{i} 2800ms linear infinite}}\n')
        # W5: the needle steps through seven ticks; one card lit at a time.
        stops = []
        for k in range(7):
            a, b = k / 7, (k + .6) / 7
            stops.append(f'{pct(a)},{pct(b)}{{transform:rotate({k * 360 / 7:.2f}deg)}}')
        stops.append(f'100%{{transform:rotate(360deg)}}')
        css += (f'@keyframes needle{p}{{{"".join(stops)}}}\n'
                f'.p{p}.W5.wait .needle{{animation:needle{p} 2800ms {EASE} infinite}}\n')
        for i in range(7):
            a, b = (i + .6) / 7, (i + 1.6) / 7
            if i == 0:
                frames = f'0%{{color:{ACC};border-color:rgba(232,90,71,.6)}}{pct(.6 / 7)}{{color:{ACC};border-color:rgba(232,90,71,.6)}}{pct(.65 / 7)},{pct(6.6 / 7)}{{color:#8A8781;border-color:#262523}}{pct(6.65 / 7)},100%{{color:{ACC};border-color:rgba(232,90,71,.6)}}'
            else:
                frames = f'0%,{pct(a - 1 / 7)}{{color:#8A8781;border-color:#262523}}{pct(a - 1 / 7 + .007)},{pct(a)}{{color:{ACC};border-color:rgba(232,90,71,.6)}}{pct(a + .007)},100%{{color:#8A8781;border-color:#262523}}'
            css += (f'@keyframes w5_{p}_{i}{{{frames}}}\n'
                    f'.p{p}.W5.wait .card:nth-child({i + 3}),.p{p}.W5.wait .card:nth-child({i + 3}) .n{{animation:w5_{p}_{i} 2800ms linear infinite}}\n')
        # Connecting: the dots chase in the veil.
        for k in range(7):
            css += f'.p{p} .spin i:nth-child({k + 1}){{animation:chase{p} 1400ms linear infinite;animation-delay:{k * 200}ms}}\n'
        css += f'@keyframes chase{p}{{0%,14%{{background:{ACC}}}28%,100%{{background:#5E5C59}}}}\n'
        css += f'@keyframes veil{p}{{from{{opacity:0}}to{{opacity:1}}}}.p{p} .veil{{animation:veil{p} 200ms linear both}}\n'
        # Filled: how the slots arrive.
        css += (f'@keyframes rise{p}{{from{{opacity:0;transform:translateY(12px)}}to{{opacity:1;transform:none}}}}\n'
                f'@keyframes wipe{p}{{from{{clip-path:inset(0 0 100% 0)}}to{{clip-path:inset(0 0 0 0)}}}}\n'
                f'@keyframes pull{p}{{from{{opacity:0;transform:translateX(-16px)}}to{{opacity:1;transform:none}}}}\n'
                f'@keyframes wireon{p}{{0%,40%{{opacity:1;clip-path:inset(0 0 0 0)}}100%{{opacity:0;clip-path:inset(0 0 0 0)}}}}\n'
                f'@keyframes bandonce{p}{{from{{opacity:1;transform:translateY(-120px)}}to{{opacity:0;transform:translateY({LIST_H}px)}}}}\n'
                f'.p{p}.W2.filled .band{{animation:bandonce{p} 900ms {EASE} both}}\n'
                f'.p{p}.W2.filled .card{{animation:wipe{p} 440ms {EASE} both;animation-delay:calc(var(--i) * 60ms)}}\n'
                f'.p{p}.W3.filled .card{{animation:rise{p} 300ms {EASE} both;animation-delay:calc(var(--i) * 40ms)}}\n'
                f'.p{p}.W4.filled .wire{{animation:wireon{p} 800ms {EASE} both}}\n'
                f'.p{p}.W4.filled .card{{animation:rise{p} 300ms {EASE} both;animation-delay:calc(var(--i) * 40ms + 120ms)}}\n'
                f'.p{p}.W5.filled .card{{animation:pull{p} 300ms {EASE} both;animation-delay:calc(var(--i) * 40ms)}}\n'
                f'.p{p}.W5.filled .needle{{transform:rotate(0);transition:transform 300ms {EASE}}}\n')
    return css


PLUG = ('<svg width="16" height="16" viewBox="0 0 16 16" aria-hidden="true"><path d="M5 1v4M11 1v4M3 5h10v3a5 5 0 0 1-10 0zM8 13v2" '
        'stroke="#9C9A96" stroke-width="1.4" fill="none" stroke-linecap="round"/></svg>')
DIAL = ('<svg class="dial" width="26" height="26" viewBox="0 0 26 26" aria-hidden="true"><circle cx="13" cy="13" r="11" fill="#1A1917" stroke="#3B3936"/>'
        + ''.join(f'<circle cx="{13 + 8.5 * __import__("math").sin(k * 6.2832 / 7):.2f}" cy="{13 - 8.5 * __import__("math").cos(k * 6.2832 / 7):.2f}" r="1.1" fill="#6E6C68"/>' for k in range(7))
        + '<g class="needle" style="transform-origin:13px 13px"><path d="M13 13V4.5" stroke="#E85A47" stroke-width="2" stroke-linecap="round"/></g></svg>')


def build_wait():
    data = modes_js(WAIT, 'W3')
    slots = json.dumps([{'n': f'C{i + 1}', 'i': i, 'w': f'{w * 100:.0f}%', 'name': s[0], 'film': s[1], 'vals': s[2]}
                        for i, (s, w) in enumerate(zip(SLOTS, [.62, .48, .7, .4, .56, .52, .44]))], ensure_ascii=False)
    cards = '''<sc-for list="{{cards}}" as="c" hint-placeholder-count="7"><div class="card" style="--i:{{c.i}}"><span class="n">{{c.n}}</span><div class="body">
<sc-if value="{{c.blank}}" hint-placeholder-val="{{ true }}"><i class="bar" style="width:{{c.w}}"></i><i class="bar s"></i></sc-if>
<sc-if value="{{c.full}}" hint-placeholder-val="{{ false }}"><b>{{c.name}}</b><small>{{c.film}} · {{c.vals}}</small></sc-if></div></div></sc-for>'''
    screen = f'''<div class="screen {{{{stageCls}}}}">
<div class="th"><b>카메라</b><span>{{{{sub}}}}</span></div>
<div class="note">{PLUG}<span>{{{{noteText}}}}</span>{DIAL}</div>
<div class="help">› 연결이 안 될 때</div>
<div class="list"><div class="band"></div><div class="wire"></div>{cards}</div>
<sc-if value="{{{{veil}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="veil"><div class="spin"><i></i><i></i><i></i><i></i><i></i><i></i><i></i></div><span>카메라 연결 중</span></div></sc-if>
<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    body = f'''<div class="grid">
    <div class="stagewrap"><div class="phone">{screen}</div></div>
    <div class="rail">
      {spec_plate('WAITING C1–C7', '카메라가 없을 때 · 연결될 때')}
      <div class="acts"><button class="replay" type="button" onClick="{{{{connect}}}}">카메라 꽂아 보기</button><button class="ghost" type="button" onClick="{{{{unplug}}}}">카메라 빼기</button></div>
      <div class="notes"><b>보는 법</b> · 칩을 고르면 대기 움직임이 계속 돈다. <b>카메라 꽂아 보기</b>를 누르면 연결 중 다이얼(지금 앱, 0.9초 남김)이 뜬 뒤 C1–C7 이 채워지는 모습까지 이어진다. 실제 앱은 그 사이에 읽는 다이얼(DialSpinLoader)이 한 번 더 나오는데 여기서는 줄였다.<br><b>모두 같은 규칙</b> · transform·opacity·clip·색만 움직인다. 시간과 곡선은 앱 값(fade 200 · move 300 · slide 440 · stagger 40). 움직임 줄이기를 켜면 지금처럼 번호가 꺼진 채 멈추고 바로 채워진다. 넓은 창(왼쪽 슬롯 줄 + 오른쪽 빈 판)에도 같은 움직임을 왼쪽 줄에 쓴다.</div>
    </div>
  </div>'''
    script = f'''const DATA = {data};
const SLOTS = {slots};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'W3', tick = st.tick || 0, phase = st.phase || 'wait';
    const go = (patch) => this.setState({{ ...patch, tick: tick + 1 }});
    const full = phase === 'filled';
    return {{
      stageCls: ['p' + (tick % 2), mode, phase].join(' '),
      sub: full ? 'X-T5 · 연결됨' : '연결 안 됨',
      noteText: full ? '사용자 설정 7개를 불러왔습니다' : '카메라를 USB로 연결하면 사용자 설정을 바로 불러옵니다',
      veil: phase === 'connect',
      cards: SLOTS.map((s) => ({{ ...s, blank: !full, full }})),
      spec: DATA.specs[mode],
      modes: DATA.modes.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === DATA.rec ? 'rec' : ''].join(' '), pick: () => go({{ mode: o.k, phase: 'wait' }}) }})),
      connect: () => {{
        go({{ phase: 'connect' }});
        clearTimeout(this._t);
        this._t = setTimeout(() => this.setState({{ phase: 'filled', tick: (this.state.tick || 0) + 1 }}), 1100);
      }},
      unplug: () => {{ clearTimeout(this._t); go({{ phase: 'wait' }}); }},
    }};
  }}
}}'''
    return page('연결 대기 움직임', 'CAMERA · WAITING MOTION', '연결 대기 C1–C7',
                '카메라가 없을 때 카메라 탭의 빈 슬롯 일곱 칸. 지금은 번호 색만 차례로 바뀐다. 오른쪽에서 움직임을 고르고 <b>카메라 꽂아 보기</b>로 채워지는 순간까지 본다.',
                body, script, wait_css(), 1040)


# ---------------------------------------------------------------- sign in

SIGN = [
    ('L1', '지금 앱', {
        'what': '덮개가 90% 에서 커지며 뜬다. 로그인 중엔 칸이 쉬고 단추 글자만 "로그인 중"으로 바뀐다. 틀리면 비밀번호 칸이 흔들리고 빨개진다. 성공하면 말없이 닫힌다',
        'time': '열기 300ms · 글자 200ms · 흔들림 300ms · 닫기 300ms', 'now': 'sign_in_page.dart 그대로', 'feel': '기준. 성공했는지 닫힌 뒤에야 앎'}),
    ('L2', '차례로 + 완료 표시', {
        'what': '판이 뜬 뒤 마크·이메일·비밀번호·단추가 40ms 간격으로 떠오른다. 로그인 중엔 은색 머리 아래로 가는 빨간 줄이 흐른다(도는 것 없음). 성공하면 단추가 "로그인됨 ✓"로 굴러 바뀌고 0.5초 뒤 닫히며, 아래 동기화 표시가 한 바퀴 돈다',
        'time': '열기 300ms + 줄 300ms × 40ms(120ms 뒤) · 흐르는 줄 1초 · 완료 500ms', 'now': '열기만 있음', 'feel': '앱의 다른 판과 같은 말투. 끝이 분명함'}),
    ('L3', '휴대폰 아래 판', {
        'what': '휴대폰에서는 아래에서 판이 올라온다(자판이 올라오는 자리와 붙음). 칸은 차례로 떠오른다. 성공하면 판이 내려가고 아래 막대에 "로그인됨"이 잠깐 뜬다. 넓은 창은 L2 처럼 가운데 팝업',
        'time': '어둠 200ms · 판 440ms · 줄 300ms × 40ms(200ms 뒤) · 닫기 300ms', 'now': '휴대폰도 가운데 팝업', 'feel': '한 손으로 쓰기 편함. 설정·필터 아래 판과 같은 모양'}),
    ('L4', '마크 눈금 맞춤', {
        'what': '판이 뜰 때 마크의 빨간 점이 다이얼을 돌려 맞추듯 들어와 맨 위에서 멈춘다. 로그인 중엔 점이 눈금을 한 칸씩 딸깍 옮긴다(계속 도는 것이 아님). 성공하면 맨 위로 돌아와 테두리가 한 번 빨개지고 닫힌다',
        'time': '들어옴 440ms · 눈금 300ms · 완료 400ms', 'now': '마크는 멈춰 있음', 'feel': '시작 화면 다이얼과 이어짐. 단 "마크가 도는 것이 어색하다"는 말이 있어 단추가 아닌 머리 마크에만'}),
]


def sign_css():
    css = f'''
.bg{{position:absolute;inset:0;padding:28px 20px}}
.bg .th{{font-size:24px;font-weight:700;margin-bottom:16px}}
.bg .row{{height:56px;border:1px solid #2F2D2B;border-radius:8px;background:#1A1917;margin-bottom:8px}}
.sync{{position:absolute;left:0;right:0;bottom:64px;height:48px;border-top:1px solid #262523;display:flex;align-items:center;gap:10px;padding:0 16px;font-size:13px;color:#9C9A96;background:#131210}}
.sync .ic{{width:18px;height:18px;border-radius:50%;border:2px solid #6E6C68;border-top-color:transparent;box-sizing:border-box}}
.sync .in{{appearance:none;margin-left:auto;border:1px solid #3B3936;background:transparent;color:#EDEDEB;height:32px;padding:0 14px;border-radius:8px;font:600 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.sync .done{{margin-left:auto;color:#3FB27F;font-weight:600}}
.scrim{{position:absolute;inset:0;background:rgba(0,0,0,.5);z-index:5;border:0;padding:0;cursor:pointer}}
.dlg{{position:absolute;z-index:6;left:20px;right:20px;top:170px;border-radius:14px;border:1px solid #3B3936;background:#1A1917;overflow:hidden;box-shadow:0 24px 60px rgba(0,0,0,.5)}}
.L3 .dlg{{left:0;right:0;top:auto;bottom:0;border-radius:24px 24px 0 0;padding-bottom:18px}}
.ph{{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 6px 0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:14px;letter-spacing:.08em;position:relative}}
.L3 .ph{{border-radius:24px 24px 0 0}}
.ph .x{{appearance:none;border:0;background:transparent;width:28px;height:28px;font-size:18px;color:#5C5954;cursor:pointer}}
.flow{{position:absolute;left:0;bottom:-2px;height:2px;width:30%;background:{ACC};opacity:0}}
.db{{padding:18px 16px 16px;display:flex;flex-direction:column;gap:12px}}
.mark{{align-self:center}}
.mark .ring{{transition:stroke 200ms}}
.fld{{display:flex;flex-direction:column;gap:4px;font-size:12px;color:#9C9A96}}
.fld i{{font-style:normal;height:40px;border:1px solid #3B3936;border-radius:8px;background:#131210;display:flex;align-items:center;padding:0 12px;font-size:14px;color:#EDEDEB;transition:opacity 200ms,border-color 200ms}}
.busy .fld i{{opacity:.5}}
.fail .pw i{{border-color:{ACC}}}
.msg{{margin:0;font-size:12px;color:{ACC}}}
.btns{{display:flex;justify-content:flex-end;gap:8px}}
.ob{{height:40px;padding:0 14px;border:1px solid #3B3936;border-radius:8px;display:flex;align-items:center;font-size:13px;color:#C9C7C2}}
.fb{{appearance:none;border:0;height:40px;padding:0 16px;border-radius:8px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;overflow:hidden;position:relative}}
.fb .lb{{display:block}}
.ok.L2 .fb,.ok.L3 .fb{{background:{'#3FB27F'};color:#fff}}
'''
    for p in (0, 1):
        css += f'''
@keyframes scrim{p}{{from{{opacity:0}}to{{opacity:1}}}}
@keyframes grow{p}{{from{{opacity:0;transform:scale(.9)}}to{{opacity:1;transform:none}}}}
@keyframes shrink{p}{{from{{opacity:1;transform:none}}to{{opacity:0;transform:scale(.96)}}}}
@keyframes up{p}{{from{{transform:translateY(100%)}}to{{transform:none}}}}
@keyframes down{p}{{from{{transform:none}}to{{transform:translateY(100%)}}}}
@keyframes fadeout{p}{{from{{opacity:1}}to{{opacity:0}}}}
@keyframes rise{p}{{from{{opacity:0;transform:translateY(12px)}}to{{opacity:1;transform:none}}}}
@keyframes shake{p}{{0%,100%{{transform:none}}20%{{transform:translateX(-6px)}}40%{{transform:translateX(6px)}}60%{{transform:translateX(-4px)}}80%{{transform:translateX(3px)}}}}
@keyframes roll{p}{{from{{opacity:0;transform:translateY(100%)}}to{{opacity:1;transform:none}}}}
@keyframes flow{p}{{0%{{opacity:1;transform:translateX(-100%)}}100%{{opacity:1;transform:translateX(340%)}}}}
@keyframes turnin{p}{{from{{transform:rotate(-120deg)}}to{{transform:rotate(0)}}}}
@keyframes tick{p}{{{''.join(f"{pct(k / 7)},{pct((k + .55) / 7)}{{transform:rotate({k * 360 / 7:.2f}deg)}}" for k in range(7))}100%{{transform:rotate(360deg)}}}}
@keyframes spin1{p}{{from{{transform:rotate(0)}}to{{transform:rotate(360deg)}}}}
@keyframes flash{p}{{0%{{stroke:#3B3936}}30%{{stroke:{ACC}}}100%{{stroke:#3B3936}}}}
.p{p} .scrim{{animation:scrim{p} 200ms linear both}}
.p{p}.closing .scrim{{animation:fadeout{p} 300ms linear both}}
.p{p}.opened .dlg{{animation:grow{p} 300ms {EASE} both}}
.p{p}.closing .dlg{{animation:shrink{p} 300ms {EASE} both}}
.p{p}.L3.opened .dlg{{animation:up{p} 440ms {EASE} both}}
.p{p}.L3.closing .dlg{{animation:down{p} 300ms {EASE} both}}
.p{p}.L2.opened .it,.p{p}.L4.opened .it{{animation:rise{p} 300ms {EASE} both;animation-delay:calc(var(--i) * 40ms + 120ms)}}
.p{p}.L3.opened .it{{animation:rise{p} 300ms {EASE} both;animation-delay:calc(var(--i) * 40ms + 200ms)}}
.p{p}.fail .pw{{animation:shake{p} 300ms {EASE} both}}
.p{p}.L2 .msg,.p{p}.L3 .msg,.p{p}.L4 .msg{{animation:rise{p} 200ms {EASE} both}}
.p{p} .fb .lb{{animation:roll{p} 200ms {EASE} both}}
.p{p}.L1 .fb .lb{{animation-name:fadeout{p};animation-direction:reverse}}
.p{p}.busy.L2 .flow,.p{p}.busy.L3 .flow{{animation:flow{p} 1000ms {EASE} infinite}}
.p{p}.L4.opened .mark .dot{{animation:turnin{p} 440ms {EASE} both}}
.p{p}.L4.busy .mark .dot{{animation:tick{p} 2100ms {EASE} infinite}}
.p{p}.L4.ok .mark .ring{{animation:flash{p} 400ms linear both}}
.p{p}.synced .sync .ic{{animation:spin1{p} 440ms {EASE} 1 both}}
.p{p}.synced .sync .done{{animation:rise{p} 300ms {EASE} both}}
'''
    return css


MARK = ('<svg class="mark it" style="--i:0" width="44" height="44" viewBox="0 0 44 44" aria-hidden="true">'
        '<circle class="ring" cx="22" cy="22" r="20" fill="#131210" stroke="#3B3936" stroke-width="2"/>'
        + ''.join(f'<circle cx="{22 + 14 * __import__("math").sin(k * 6.2832 / 7):.2f}" cy="{22 - 14 * __import__("math").cos(k * 6.2832 / 7):.2f}" r="1.6" fill="#6E6C68"/>' for k in range(7))
        + '<g class="dot" style="transform-origin:22px 22px"><circle cx="22" cy="8" r="3.4" fill="#E85A47"/></g></svg>')


def build_sign():
    data = modes_js(SIGN, 'L2')
    dlg = f'''<sc-if value="{{{{open}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="scrim" aria-label="닫기" onClick="{{{{close}}}}"></button>
<div class="dlg" role="dialog" aria-label="로그인"><div class="ph">SIGN IN<button type="button" class="x" aria-label="닫기" onClick="{{{{close}}}}">×</button><span class="flow"></span></div>
<div class="db">{MARK}
<div class="fld it" style="--i:1"><span>이메일</span><i>photo@example.com</i></div>
<div class="fld pw it" style="--i:2"><span>비밀번호</span><i>••••••••</i></div>
<sc-if value="{{{{failed}}}}" hint-placeholder-val="{{{{ false }}}}"><p class="msg">이메일이나 비밀번호가 맞지 않습니다</p></sc-if>
<div class="btns it" style="--i:3"><span class="ob">계정 만들기</span><button type="button" class="fb" onClick="{{{{submit}}}}"><sc-for list="{{{{labels}}}}" as="l" hint-placeholder-count="1"><span class="lb">{{{{l.t}}}}</span></sc-for></button></div>
</div></div></sc-if>'''
    screen = f'''<div class="screen {{{{stageCls}}}}"><div class="bg"><div class="th">카메라</div><div class="row"></div><div class="row"></div><div class="row"></div><div class="row"></div></div>
<div class="sync"><span class="ic"></span><span>{{{{syncText}}}}</span>
<sc-if value="{{{{signedOut}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="in" onClick="{{{{show}}}}">로그인</button></sc-if>
<sc-if value="{{{{signedIn}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="done">로그인됨</span></sc-if></div>
{dlg}<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    body = f'''<div class="grid">
    <div class="stagewrap"><div class="phone">{screen}</div></div>
    <div class="rail">
      {spec_plate('SIGN IN MOTION', '로그인 팝업')}
      <div class="acts"><button class="replay" type="button" onClick="{{{{reopen}}}}">팝업 다시 열기</button>
      <sc-for list="{{{{results}}}}" as="r" hint-placeholder-count="2"><button type="button" class="ghost {{{{r.cls}}}}" onClick="{{{{r.pick}}}}">{{{{r.t}}}}</button></sc-for></div>
      <div class="notes"><b>보는 법</b> · 휴대폰 아래 막대의 <b>로그인</b> 또는 다시 열기로 팝업을 띄우고, 팝업의 <b>로그인</b>을 누른다. 1.2초 뒤 고른 결과(성공·틀린 비밀번호)로 끝난다. 이메일은 예시 글자다.<br><b>지킨 것</b> · 단추 안에서 도는 것 없음. 단추는 글자 폭, 오른쪽 끝에 [계정 만들기] [로그인]. 실패는 지금처럼 흔들림 + 빨간 테두리. 움직임 줄이기면 모두 바로 바뀌고 흔들림도 없음.</div>
    </div>
  </div>'''
    script = f'''const DATA = {data};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'L2', tick = st.tick || 0;
    const open = st.open ?? true, phase = st.phase || 'idle', wrong = !!st.wrong;
    const go = (patch) => this.setState({{ ...patch, tick: tick + 1 }});
    const later = (ms, fn) => {{ clearTimeout(this._t); this._t = setTimeout(fn, ms); }};
    const closeNow = (patch) => {{
      this.setState({{ closing: true }});
      later(300, () => this.setState({{ open: false, closing: false, phase: 'idle', ...patch }}));
    }};
    const label = phase === 'busy' ? '로그인 중' : phase === 'ok' && mode !== 'L1' && mode !== 'L4' ? '로그인됨 ✓' : '로그인';
    return {{
      stageCls: ['p' + (tick % 2), mode, phase, open ? 'opened' : '', st.closing ? 'closing' : '', st.synced ? 'synced' : ''].join(' '),
      open,
      failed: phase === 'fail',
      labels: [{{ t: label }}],
      signedOut: !st.synced,
      signedIn: !!st.synced,
      syncText: st.synced ? '방금 동기화' : '동기화 안 함',
      spec: DATA.specs[mode],
      modes: DATA.modes.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === DATA.rec ? 'rec' : ''].join(' '), pick: () => {{ clearTimeout(this._t); go({{ mode: o.k, open: true, phase: 'idle', closing: false, synced: false }}); }} }})),
      results: [
        {{ t: '결과: 성공', cls: wrong ? '' : 'on', pick: () => this.setState({{ wrong: false }}) }},
        {{ t: '결과: 틀린 비밀번호', cls: wrong ? 'on' : '', pick: () => this.setState({{ wrong: true }}) }},
      ],
      show: () => {{ clearTimeout(this._t); go({{ open: true, phase: 'idle', closing: false }}); }},
      reopen: () => {{ clearTimeout(this._t); go({{ open: true, phase: 'idle', closing: false, synced: false }}); }},
      close: () => closeNow({{}}),
      submit: () => {{
        if (phase === 'busy') return;
        go({{ phase: 'busy' }});
        later(1200, () => {{
          if (this.state.wrong) return this.setState({{ phase: 'fail', tick: (this.state.tick || 0) + 1 }});
          this.setState({{ phase: 'ok', tick: (this.state.tick || 0) + 1 }});
          const hold = this.state.mode === 'L1' ? 0 : this.state.mode === 'L4' ? 400 : 500;
          later(hold, () => closeNow({{ synced: true }}));
        }});
      }},
    }};
  }}
}}'''
    return page('로그인 팝업 움직임', 'SIGN IN · MOTION', '로그인 팝업',
                '지금 앱은 팝업이 커지며 뜨는 것까지만 움직인다. 칸이 나타나는 순서, 로그인 중 표시, <b>성공했다는 표시</b>가 없다. 휴대폰 안에서 눌러 본다.',
                body, script, sign_css(), 1040)


# ---------------------------------------------------------------- the rest

REST = [
    ('boot', '앱 시작 → 첫 화면', 'boot_screen.dart · main.dart',
     '다이얼이 다 돌면 runApp 이 화면을 통째로 바꾼다(끊김)',
     '다이얼이 80% 로 작아지며 200ms 에 사라지고, 첫 탭 화면이 300ms 에 나타나며 목록이 40ms 간격으로 떠오른다'),
    ('slots', '읽기 끝 → 슬롯 카드', 'slots_page.dart',
     '읽는 다이얼이 사라지면 C1–C7 카드가 한 번에 나타난다',
     '레시피·세트 목록처럼 카드가 40ms 간격으로 12px 떠오른다(Reveal). 대기 화면 W3 와 이어짐'),
    ('thumb', '사진 칸 불러오기', 'photo_thumbnail.dart',
     '빈 칸이었다가 썸네일이 툭 나타난다',
     '빈 칸 위로 사진이 200ms 에 서서히 나타난다(이미 불러온 것은 바로)'),
    ('empty', '빈 상태', 'slot_dots.dart EmptyState(5곳)',
     '아이콘·글·단추가 멈춘 채 바로 보인다',
     '처음 보일 때 한 번만 아이콘·글·단추가 40ms 간격으로 떠오른다'),
    ('fail', '연결 실패 카드', 'app_shell.dart ConnectingVeil',
     '다이얼이 200ms 에 사라지고 같은 시간에 실패 카드가 나타난다',
     '카드가 96% 에서 커지며 뜨고 한 번 흔들린다(로그인 실패와 같은 말). 진동은 Android 만'),
    ('strip', '레시피 사진 띠', 'recipe_photo_strip.dart · recipe_photos_plate.dart',
     '사진들이 한 번에 나타난다',
     '사진이 왼쪽에서 30ms 간격으로 감겨 들어온다(필름 띠)'),
]


def rest_css():
    css = '''
.tiles{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:20px}
.tile{border:1px solid #2F2D2B;border-radius:14px;background:#141311;overflow:hidden}
.tile .h{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-weight:700;font-size:13px}
.tile .h span{font-family:'Barlow Condensed',sans-serif;font-size:11px;color:#5C5954;letter-spacing:.04em}
.pair{display:grid;grid-template-columns:1fr 1fr;gap:10px;padding:12px}
.side{display:flex;flex-direction:column;gap:6px}
.side em{font-style:normal;font-family:'Barlow Condensed',sans-serif;font-size:12px;letter-spacing:.1em;color:#9C9A96}
.side.b em{color:#E85A47}
.mini{position:relative;height:210px;border:1px solid #2A2826;border-radius:12px;background:#131210;overflow:hidden}
.desc{padding:0 14px 14px;display:grid;grid-template-columns:20px 1fr;gap:4px 8px;font-size:12.5px;line-height:19px;color:#C9C7C2}
.desc b{font-family:'Barlow Condensed',sans-serif;color:#9C9A96}
.desc b.b{color:#E85A47}
.m-row{height:26px;margin:8px 10px 0;border:1px solid #2F2D2B;border-radius:6px;background:#1A1917}
.m-head{height:14px;width:50%;margin:14px 10px 4px;border-radius:3px;background:#2F2D2B}
.m-dial{position:absolute;left:50%;top:50%;width:64px;height:64px;margin:-32px;border-radius:50%;border:2px solid #3B3936;box-sizing:border-box}
.m-dial::after{content:'';position:absolute;left:50%;top:6px;width:7px;height:7px;margin-left:-3.5px;border-radius:50%;background:#E85A47}
.m-card{height:24px;margin:8px 10px 0;border:1px solid #2F2D2B;border-radius:6px;background:#1A1917;display:flex;align-items:center;padding-left:6px;font:700 13px 'Barlow Condensed',sans-serif;color:#9C9A96}
.m-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:4px;padding:10px}
.m-ph{aspect-ratio:1;border-radius:4px;background:#1A1917;position:relative;overflow:hidden}
.m-ph i{position:absolute;inset:0}
.m-empty{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px}
.m-ic{width:30px;height:30px;border-radius:8px;border:2px solid #6E6C68}
.m-tx{width:110px;height:9px;border-radius:4px;background:#3B3936}
.m-bt{width:90px;height:26px;border-radius:7px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2)}
.m-fail{position:absolute;left:12px;right:12px;top:58px;border:1px solid #3B3936;border-radius:10px;background:#1A1917;padding:12px;display:flex;flex-direction:column;gap:8px}
.m-fail b{font-size:12px;color:#EDEDEB}.m-fail span{height:7px;border-radius:3px;background:#3B3936;width:80%}
.m-fail .bt{align-self:flex-end;width:70px;height:22px;border-radius:6px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2)}
.m-strip{display:flex;gap:4px;padding:70px 10px 0;overflow:hidden}
.m-strip i{flex:none;width:46px;height:62px;border-radius:4px}
.survey{margin-top:28px;border:1px solid #2F2D2B;border-radius:14px;overflow:hidden}
.survey table{width:100%;border-collapse:collapse;font-size:13px;line-height:20px}
.survey th{text-align:left;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;padding:8px 12px;font-weight:700}
.survey td{border-top:1px solid #262523;padding:8px 12px;color:#C9C7C2;vertical-align:top}
.survey td:first-child{color:#EDEDEB;font-weight:600;white-space:nowrap}
.survey td code{font-size:12px;color:#9C9A96}
.tag{display:inline-block;padding:0 8px;border-radius:999px;font-size:11px;font-weight:700}
.tag.no{background:#3B1E1A;color:#E85A47}.tag.weak{background:#2F2A1E;color:#F2A93B}.tag.ok{background:#1B2B23;color:#3FB27F}
'''
    photos = ['#6B7F8E', '#A88A5E', '#4E6B57', '#8E5E56', '#C9B48A', '#58627A', '#7A8B6C', '#9E7468', '#5D5A55']
    for p in (0, 1):
        css += f'''
@keyframes rise{p}{{from{{opacity:0;transform:translateY(12px)}}to{{opacity:1;transform:none}}}}
@keyframes fade{p}{{from{{opacity:0}}to{{opacity:1}}}}
@keyframes dialout{p}{{0%,55%{{opacity:1;transform:scale(1)}}70%,100%{{opacity:0;transform:scale(.8)}}}}
@keyframes dialcut{p}{{0%,69%{{opacity:1}}70%,100%{{opacity:0}}}}
@keyframes cutin{p}{{0%,69%{{opacity:0}}70%,100%{{opacity:1}}}}
@keyframes grow{p}{{from{{opacity:0;transform:scale(.96)}}to{{opacity:1;transform:none}}}}
@keyframes shake{p}{{0%,100%{{transform:none}}20%{{transform:translateX(-6px)}}40%{{transform:translateX(6px)}}60%{{transform:translateX(-4px)}}80%{{transform:translateX(3px)}}}}
@keyframes wind{p}{{from{{opacity:0;transform:translateX(-60px)}}to{{opacity:1;transform:none}}}}
@keyframes hide{p}{{0%,99%{{opacity:0}}100%{{opacity:1}}}}
.p{p} .a .boot .m-dial{{animation:dialcut{p} 1400ms linear both}}
.p{p} .a .boot .scr{{animation:cutin{p} 1400ms linear both}}
.p{p} .b .boot .m-dial{{animation:dialout{p} 1400ms {EASE} both}}
.p{p} .b .boot .scr{{animation:fade{p} 300ms {EASE} both;animation-delay:900ms}}
.p{p} .b .boot .scr .m-row{{animation:rise{p} 300ms {EASE} both;animation-delay:calc(var(--i) * 40ms + 960ms)}}
.p{p} .a .slots .m-card{{animation:hide{p} 600ms linear both}}
.p{p} .b .slots .m-card{{animation:rise{p} 300ms {EASE} both;animation-delay:calc(var(--i) * 40ms + 600ms)}}
.p{p} .a .thumb .m-ph i{{animation:hide{p} calc(var(--i) * 90ms + 300ms) linear both}}
.p{p} .b .thumb .m-ph i{{animation:fade{p} 200ms {EASE} both;animation-delay:calc(var(--i) * 90ms + 300ms)}}
.p{p} .b .empty .m-empty > *{{animation:rise{p} 300ms {EASE} both;animation-delay:calc(var(--i) * 40ms + 200ms)}}
.p{p} .a .fail .m-dial{{animation:dialcut{p} 1000ms linear both}}
.p{p} .a .fail .m-fail{{animation:cutin{p} 1000ms linear both}}
.p{p} .b .fail .m-dial{{animation:dialcut{p} 1000ms linear both}}
.p{p} .b .fail .m-fail{{animation:grow{p} 300ms {EASE} both 700ms,shake{p} 300ms {EASE} 1000ms both}}
.p{p} .a .strip .m-strip i{{animation:hide{p} 500ms linear both}}
.p{p} .b .strip .m-strip i{{animation:wind{p} 300ms {EASE} both;animation-delay:calc(var(--i) * 30ms + 500ms)}}
'''
    for k, c in enumerate(photos):
        css += f'.m-ph:nth-child({k + 1}) i,.m-strip i:nth-child({k + 1}){{background:{c}}}\n'
    return css


def mini(kind):
    if kind == 'boot':
        rows = ''.join(f'<div class="m-row" style="--i:{i}"></div>' for i in range(5))
        return f'<div class="m-dial"></div><div class="scr"><div class="m-head"></div>{rows}</div>'
    if kind == 'slots':
        return ''.join(f'<div class="m-card" style="--i:{i}">C{i + 1}</div>' for i in range(7))
    if kind == 'thumb':
        return '<div class="m-grid">' + ''.join(f'<div class="m-ph"><i style="--i:{i}"></i></div>' for i in range(9)) + '</div>'
    if kind == 'empty':
        return '<div class="m-empty"><i class="m-ic" style="--i:0"></i><i class="m-tx" style="--i:1"></i><i class="m-bt" style="--i:2"></i></div>'
    if kind == 'fail':
        return '<div class="m-dial"></div><div class="m-fail"><b>연결 실패</b><span></span><span style="width:55%"></span><i class="bt"></i></div>'
    return '<div class="m-strip">' + ''.join(f'<i style="--i:{i}"></i>' for i in range(7)) + '</div>'


SURVEY = [
    # (area, file, status, now)
    ('탭 바꾸기', 'app_shell · motion/', 'ok', '다이얼 돌림(dialTurn), 머리는 멈춤'),
    ('화면 열기·닫기', 'AppPageRoute', 'ok', '열기 440 · 닫기 300, 누른 곳에서 열림'),
    ('팝업·아래 판', 'showAppDialog · showAppSheet', 'ok', '90% 에서 커짐 / 아래에서 올라옴'),
    ('레시피·세트 목록', 'recipe_list_page · loadout_list_page', 'ok', 'Reveal 40ms, PressScale 98%, 필름 통'),
    ('값 판·값 글자', 'settings_plates · plate_card', 'ok', '판 Reveal, 값 RollSwitcher, WB 점 미끄러짐'),
    ('셔터·저장 팝업·동기화 표시', 'shutter · save_popup · state_icon', 'ok', '채움·남김·한 바퀴'),
    ('연결 중', 'ConnectingVeil', 'ok', '다이얼 대기 + 0.9초 남김'),
    ('연결 대기 C1–C7', 'waiting_slots.dart', 'weak', '번호 색만 딱딱 바뀜 → 위 첫 보드 W1–W5'),
    ('로그인 팝업 안', 'sign_in_page.dart', 'weak', '열기·글자 바뀜·흔들림만, 성공 표시 없음 → 둘째 보드 L1–L4'),
    ('앱 시작 → 첫 화면', 'boot_screen · main', 'no', '화면 통째로 바뀜'),
    ('읽기 끝 → 슬롯 카드', 'slots_page.dart', 'no', '카드가 한 번에 나타남(움직임 부품 없음, 고른 테두리만 200ms)'),
    ('사진 칸', 'photo_thumbnail.dart', 'no', '움직임 부품 0'),
    ('사진 목록·지도·장소 기록', 'photo_list_view · photo_map_view · place_log_list_view', 'weak', '목록은 0, 지도·장소는 1곳씩. 차례로 나타남 없음'),
    ('빈 상태', 'EmptyState', 'no', '움직임 부품 0'),
    ('연결 실패 카드', 'ConnectingVeil', 'weak', '200ms 서로 바뀜만'),
    ('레시피 사진 판·띠', 'recipe_photos_plate · recipe_photo_strip', 'no', '움직임 부품 0'),
    ('대표 색 고르기·세트 저장 창', 'recipe_color_picker · save_loadout', 'no', '팝업 열기만(안은 0). 작아서 이번 후보에서 뺌'),
    ('복원·가져오기 단계', 'restore_dialog · import_page', 'weak', '1–2곳. 단계 바뀜은 서로 바뀜만'),
]


def build_rest():
    tiles = ''
    for kind, title, files, a, b in REST:
        tiles += f'''<div class="tile"><div class="h">{title}<span>{files}</span></div>
<div class="pair"><div class="side a"><em>A 지금</em><div class="mini"><div class="{kind}" style="position:absolute;inset:0">{mini(kind)}</div></div></div>
<div class="side b"><em>B 후보</em><div class="mini"><div class="{kind}" style="position:absolute;inset:0">{mini(kind)}</div></div></div></div>
<div class="desc"><b>A</b><span>{a}</span><b class="b">B</b><span>{b}</span></div></div>'''
    rows = ''.join(f'<tr><td>{a}</td><td><code>{f}</code></td><td><span class="tag {s}">{ {"ok": "있음", "weak": "약함", "no": "없음"}[s] }</span></td><td>{n}</td></tr>'
                   for a, f, s, n in SURVEY)
    body = f'''<div class="acts" style="margin-bottom:18px"><button class="replay" type="button" onClick="{{{{replay}}}}">모두 다시 재생</button></div>
<div class="tiles {{{{stageCls}}}}">{tiles}</div>
<div class="survey"><table><thead><tr><th>화면·상태</th><th>코드</th><th>움직임</th><th>지금</th></tr></thead><tbody>{rows}</tbody></table></div>
<div class="notes" style="margin-top:16px"><b>조사 방법</b> · <code>lib/ui</code>·<code>lib/design</code> 각 파일에서 움직임 부품(Reveal·PressScale·RollSwitcher·AnimatedSwitcher·AnimatedSize·AnimatedOpacity·AnimatedContainer·AnimationController·showAppDialog·showAppSheet) 수를 세고, 0–3곳인 화면은 코드를 읽어 확인했다(2026-11-29). 실기기 화면 녹화로 본 것은 아니다. B 는 모두 새 부품 없이 지금 있는 움직임(Reveal·덮개·흔들림·필름 띠)을 다른 곳에 쓰는 안이다.</div>'''
    script = '''class Component extends DCLogic {
  renderVals() {
    const tick = (this.state || {}).tick || 0;
    return {
      stageCls: 'p' + (tick % 2),
      spec: { title: 'A 지금 · B 후보' },
      replay: () => this.setState({ tick: tick + 1 }),
    };
  }
}'''
    return page('나머지 움직임 빈 곳', 'MOTION GAPS · SURVEY', '나머지 빈 곳',
                '움직임이 없거나 약한 화면을 모두 찾아, 지금(A)과 후보(B)를 나란히 둔다. 각 칸은 한 번 재생된다. 위 버튼으로 다시 본다. 칸마다 A 또는 B 로 답하면 된다.',
                body, script, rest_css(), 1860)


# ---------------------------------------------------------------- WB fit

TONE_ROWS = [('HIGHLIGHT', '−1'), ('SHADOW', '0'), ('COLOR', '0'), ('SHARPNESS', '0'), ('NOISE REDUCTION', '0'), ('CLARITY', '0')]
MODES_WB = ['AUTO', 'AMBIENCE PRIORITY', 'CUSTOM 1', 'CUSTOM 2', 'CUSTOM 3', 'COLOR TEMPERATURE',
            'DAYLIGHT', 'SHADE', 'FLUORESCENT LIGHT', 'INCANDESCENT', 'UNDERWATER']
TONE_H = 274  # measured: SettingsPlates at 1000-1600 wide (flutter test, 2026-11-29)
HEAD = 32
BODY = TONE_H - HEAD  # 242

WB = [
    ('B0', '지금 앱', {
        'what': 'WB 판이 TONE 보다 220px 길다(494 대 274, 색온도면 586). 목록 11줄이 다 보이고, 격자는 192px 그대로라 판 안 오른쪽이 빈다',
        'time': '— (배치)', 'now': 'settings_plates.dart', 'feel': '두 판 아래 끝이 어긋남'}),
    ('B1', '높이 맞춤 + 십자 단추', {
        'what': 'WB 판 높이 = TONE 높이. 목록은 그 안에서 스크롤(아래 끝 흐림으로 더 있음을 알림), FL 1–3 은 목록 아래 고정. 시프트는 [값 + 십자 단추] 칸 옆에 격자가 남은 높이를 다 쓴다: 칸 11px, 격자 211px(지금 192)',
        'time': '격자 칸 = (판 높이 − 32 − 24 − 2) ÷ 19, 10–14px', 'now': '—', 'feel': '두 판이 한 덩어리. 격자가 오히려 커짐'}),
    ('B2', '높이 맞춤 + 격자 줄임', {
        'what': 'WB 판 높이 = TONE 높이, 목록 스크롤은 B1 과 같다. 시프트 칸 모양(위 값 줄, 왼쪽 B 단추, 아래 R 단추)은 그대로 두고 격자만 줄인다: 칸 7px, 격자 135px',
        'time': '격자 칸 = (242 − 98 − 2) ÷ 19 ≈ 7px', 'now': '—', 'feel': '모양은 익숙하나 격자가 작아 한 칸 누르기 어려움'}),
]


def wb_css():
    return f'''
.edit{{border:1px solid #2A2826;border-radius:20px;background:#141311;padding:24px;display:flex;flex-direction:column;gap:12px}}
.cap{{font-size:12px;color:#6E6C68}}
.row2{{display:flex;gap:8px;align-items:flex-start}}
.pl{{border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;overflow:hidden;box-sizing:border-box}}
.pl > .h{{height:{HEAD}px;display:flex;align-items:center;padding:0 12px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 14px 'Barlow Condensed',sans-serif;letter-spacing:.12em}}
.tone{{width:442px;height:{TONE_H}px;flex:none}}
.tone .b{{display:flex;height:{BODY}px}}
.tone .rows{{width:260px;padding:12px;box-sizing:border-box;display:flex;flex-direction:column}}
.tone .rows div{{height:36px;display:flex;justify-content:space-between;align-items:center;padding:0 10px;border-radius:6px;font:600 13px 'Barlow Condensed',sans-serif;letter-spacing:.04em;color:#9C9A96}}
.tone .rows div:first-child{{background:#3B1E1A;color:#EDEDEB;box-shadow:inset 3px 0 #E85A47}}
.tone .rows b{{color:#EDEDEB}}
.tone .knob{{flex:1;border-left:1px solid #262523;display:flex;align-items:center;justify-content:center}}
.tone .knob i{{width:110px;height:110px;border-radius:50%;background:radial-gradient(circle at 40% 35%,#F1EFEA,#9C9A96);box-shadow:0 6px 18px rgba(0,0,0,.5)}}
.wb{{flex:1;min-width:0;display:flex;flex-direction:column}}
.wb .b{{display:flex;flex:1;min-height:0}}
.B0 .wb .b{{height:{494 - HEAD}px;flex:none}}
.B1 .wb,.B2 .wb{{height:{TONE_H}px}}
.ct.B1 .wb,.ct.B2 .wb{{height:{TONE_H + 92}px}}
.B1.ctin .wb{{height:{TONE_H}px}}
.ct.B0 .wb .b{{height:{494 - HEAD}px}}
.modes{{width:184px;flex:none;padding:8px 12px 12px;box-sizing:border-box;display:flex;flex-direction:column;gap:8px;min-height:0}}
.scroll{{flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:2px;scrollbar-width:thin;scrollbar-color:#3B3936 transparent}}
.B1 .scroll,.B2 .scroll{{-webkit-mask-image:linear-gradient(180deg,#000 calc(100% - 24px),transparent);mask-image:linear-gradient(180deg,#000 calc(100% - 24px),transparent)}}
.B0 .scroll{{overflow:visible;flex:none}}
.md{{appearance:none;border:0;flex:none;height:30px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;border-radius:6px;background:transparent;color:#9C9A96;text-align:left;padding:0 10px;font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.04em;cursor:pointer;transition:background-color 200ms,color 200ms}}
.md.on{{background:#B8331F;color:#fff}}
.fl{{display:flex;gap:4px;flex:none}}
.fl span{{flex:1;height:30px;border:1px solid #2F2D2B;border-radius:6px;display:flex;align-items:center;justify-content:center;font:600 12px 'Barlow Condensed',sans-serif;color:#5E5C59}}
.ctbox{{display:none;height:80px;margin:0 12px 12px;border:1px solid #2F2D2B;border-radius:8px;align-items:center;justify-content:space-between;padding:0 14px;font:700 22px 'Barlow Condensed',sans-serif}}
.ctbox span{{font:600 12px -apple-system,'Noto Sans KR',sans-serif;color:#9C9A96}}
.ct .ctbox{{display:flex}}
.ct.B1.ctin .ctbox.out{{display:none}}
.ctbox.in{{display:none!important}}
.ct.B1.ctin .ctbox.in{{display:flex!important;margin:0;height:56px;font-size:18px;flex:none}}
.shift{{flex:1;border-left:1px solid #2F2D2B;display:flex;justify-content:center;gap:8px;padding:8px 12px 16px;box-sizing:border-box}}
.ctl{{display:none;flex-direction:column;gap:8px;width:124px}}
.ctl small{{font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.04em;color:#9C9A96}}
.ctl b{{font:700 18px 'Barlow Condensed',sans-serif}}
.pad{{display:grid;grid-template-columns:repeat(3,36px);grid-template-rows:repeat(3,36px);gap:8px;margin-top:auto}}
.pad i{{border:1px solid #3B3936;border-radius:8px;display:flex;align-items:center;justify-content:center;font-style:normal;color:#C9C7C2;font-size:12px}}
.pad .c{{border:0;color:#6E6C68;font:700 13px 'Barlow Condensed',sans-serif}}
.pad .e{{border:0}}
.B1 .ctl{{display:flex}}
.old{{display:flex;flex-direction:column;gap:8px}}
.B1 .old .top,.B1 .old .rarrows,.B1 .old .barrows{{display:none}}
.old .top{{display:flex;justify-content:space-between;font:600 12px 'Barlow Condensed',sans-serif;color:#9C9A96}}
.old .top b{{font-size:18px;color:#EDEDEB}}
.old .mid{{display:flex;gap:8px}}
.barrows,.rarrows{{display:flex;gap:8px;align-items:center;font:700 16px 'Barlow Condensed',sans-serif;color:#9C9A96}}
.barrows{{flex-direction:column;width:36px}}
.rarrows{{padding-left:44px}}
.barrows i,.rarrows i{{width:36px;height:36px;border:1px solid #3B3936;border-radius:8px;display:flex;align-items:center;justify-content:center;font-style:normal;font-size:12px;color:#C9C7C2}}
.gridbox{{position:relative;border:1px solid #3B3936;background:#131210;cursor:crosshair;box-sizing:border-box;
  background-image:radial-gradient(circle,#3B3936 1px,transparent 1.2px);background-size:var(--c) var(--c);background-position:calc(var(--c) / -2 + 1px) calc(var(--c) / -2 + 1px)}}
.gridbox::before,.gridbox::after{{content:'';position:absolute;background:#2F2D2B}}
.gridbox::before{{left:50%;top:0;bottom:0;width:1px}}
.gridbox::after{{top:50%;left:0;right:0;height:1px}}
.mk{{position:absolute;width:var(--c);height:var(--c);margin:calc(var(--c) / -2);border-radius:50%;background:#E85A47;box-shadow:0 0 0 2px #131210;transition:left 300ms {EASE},top 300ms {EASE}}}
.size{{font-size:12px;color:#6E6C68;font-family:'Barlow Condensed',sans-serif;letter-spacing:.04em}}
.gap{{height:0;border-top:1px dashed #E85A47;opacity:0;position:relative}}
.B0 .gap{{opacity:1}}
@media (max-width:1700px){{.wbgrid{{grid-template-columns:minmax(0,1fr)!important}}}}
.gap span{{position:absolute;left:452px;top:-10px;font-size:11px;color:#E85A47;background:#141311;padding:0 6px}}
'''


def build_wb():
    data = modes_js(WB, 'B1')
    modes = json.dumps(MODES_WB)
    tone_rows = ''.join(f'<div>{n}<b>{v}</b></div>' for n, v in TONE_ROWS)
    edit = f'''<div class="edit {{{{stageCls}}}}"><div class="cap">레시피 편집 · 넓은 창 (FILM 판은 위에 있음) · {{{{capText}}}}</div>
<div class="row2">
 <div class="pl tone"><div class="h">TONE</div><div class="b"><div class="rows">{tone_rows}</div><div class="knob"><i></i></div></div></div>
 <div class="pl wb"><div class="h">WHITE BALANCE</div><div class="b">
  <div class="modes"><div class="scroll"><sc-for list="{{{{wbModes}}}}" as="m" hint-placeholder-count="11"><button type="button" class="md {{{{m.cls}}}}" onClick="{{{{m.pick}}}}">{{{{m.t}}}}</button></sc-for></div>
   <div class="ctbox in">5500K<span>색온도</span></div>
   <div class="fl"><span>FL 1</span><span>FL 2</span><span>FL 3</span></div></div>
  <div class="shift">
   <div class="ctl"><small>WB SHIFT</small><b>{{{{shown}}}}</b><span class="size">{{{{sizeText}}}}</span>
    <div class="pad"><i class="e"></i><i>▲</i><i class="e"></i><i>◀</i><i class="c">B/R</i><i>▶</i><i class="e"></i><i>▼</i><i class="e"></i></div></div>
   <div class="old"><div class="top">WB SHIFT<b>{{{{shown}}}}</b></div>
    <div class="mid"><div class="barrows"><i>▲</i>B<i>▼</i></div>
     <div class="gridbox" style="width:{{{{gridPx}}}};height:{{{{gridPx}}}};--c:{{{{cellPx}}}}" onClick="{{{{point}}}}"><span class="mk" style="left:{{{{mx}}}};top:{{{{my}}}}"></span></div></div>
    <div class="rarrows"><i>◀</i>R<i>▶</i></div>
    <span class="size">{{{{sizeOld}}}}</span></div>
  </div></div>
  <div class="ctbox out">5500K<span>색온도</span></div>
 </div>
</div>
<div class="gap"><span>TONE 아래 끝</span></div></div>'''
    body = f'''<div class="grid wbgrid" style="grid-template-columns:minmax(0,1fr) 480px">
    <div>{edit}</div>
    <div class="rail">
      {spec_plate('WB FIT', 'TONE 높이에 맞춤')}
      <div class="acts"><sc-for list="{{{{ctOpts}}}}" as="o" hint-placeholder-count="3"><button type="button" class="ghost {{{{o.cls}}}}" onClick="{{{{o.pick}}}}">{{{{o.t}}}}</button></sc-for></div>
      <div class="notes"><b>잰 값</b>(flutter test, 창 1000·1280·1600 폭, 2026-11-29) · TONE 442×274, WB 494 높이(색온도 586), 격자 192. TONE 은 흑백 필름이면 COLOR 줄이 빠져 더 낮아진다(재지 않음) → 그때도 격자 칸은 10px 밑으로 줄이지 않고, 모자라면 WB 판이 그만큼 길어진다.<br><b>목록</b> · 줄을 눌러 고를 수 있고, B1·B2 는 목록 칸 안에서 굴러간다. 처음 열 때 고른 줄이 보이게 굴려 둔다. 격자를 누르면 점이 옮겨 간다.<br><b>색온도</b> · 오른쪽 단추로 색온도를 고른 모습을 본다. "판 아래"는 지금처럼 판이 92px 길어지고, "목록 안"(B1 만)은 목록 칸 아래에 붙어 높이를 지킨다.</div>
    </div>
  </div>'''
    script = f'''const DATA = {data};
const MODES = {modes};
const BODY = {BODY};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'B1', sel = st.sel ?? 0, ct = st.ct || 'none';
    const r = st.r ?? 2, b = st.b ?? -3;
    const cell = mode === 'B0' ? 10 : mode === 'B1' ? Math.max(10, Math.min(14, Math.floor((BODY - 24 - 2) / 19))) : Math.floor((BODY - 98 - 2) / 19);
    const grid = cell * 19 + 2;
    const fmt = (v) => (v > 0 ? '+' : v < 0 ? '−' : '') + Math.abs(v);
    const ctOn = ct !== 'none' || sel === 5;
    return {{
      stageCls: [mode, ctOn ? 'ct' : '', ct === 'in' ? 'ctin' : ''].join(' '),
      capText: mode === 'B0' ? '지금: 두 판 높이가 다름' : 'WB 판 높이 = TONE 판 높이(274)',
      wbModes: MODES.map((t, i) => ({{ t, cls: i === sel ? 'on' : '', pick: () => this.setState({{ sel: i }}) }})),
      shown: 'R ' + fmt(r) + '  B ' + fmt(b),
      gridPx: grid + 'px', cellPx: cell + 'px',
      mx: (1 + (r + 9) * cell + cell / 2) + 'px', my: (1 + (9 - b) * cell + cell / 2) + 'px',
      sizeText: '칸 ' + cell + 'px · 격자 ' + grid + 'px',
      sizeOld: mode === 'B1' ? '' : '칸 ' + cell + 'px · 격자 ' + grid + 'px',
      point: (e) => {{
        const box = e.currentTarget.getBoundingClientRect();
        const c = (d) => Math.max(-9, Math.min(9, Math.round((d - box.width / 2) / cell)));
        this.setState({{ r: c(e.clientX - box.left), b: -c(e.clientY - box.top) }});
      }},
      spec: DATA.specs[mode],
      modes: DATA.modes.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === DATA.rec ? 'rec' : ''].join(' '), pick: () => this.setState({{ mode: o.k }}) }})),
      ctOpts: [
        {{ t: '색온도 안 고름', cls: ct === 'none' ? 'on' : '', pick: () => this.setState({{ ct: 'none', sel: sel === 5 ? 0 : sel }}) }},
        {{ t: '색온도: 판 아래', cls: ct === 'out' ? 'on' : '', pick: () => this.setState({{ ct: 'out', sel: 5 }}) }},
        {{ t: '색온도: 목록 안(B1)', cls: ct === 'in' ? 'on' : '', pick: () => this.setState({{ ct: 'in', sel: 5, mode: 'B1' }}) }},
      ],
    }};
  }}
}}'''
    return page('WB 판 높이 맞춤', 'RECIPE EDIT · WHITE BALANCE', 'WB 판 높이 맞춤',
                '레시피 편집 넓은 창에서 WHITE BALANCE 판을 왼쪽 TONE 판 높이에 맞춘다. 모드 목록은 그 안에서 굴러가고, WB 시프트 격자는 남은 높이에 맞춰 크기를 정한다.',
                body, script, wb_css(), 1000)


# ---------------------------------------------------------------- popups

POP_KINDS = [
    ('dialog', '확인 창', '7곳 · showAppDialog',
     '90% 에서 되튀는 곡선(spring)으로 커짐 300ms, 닫을 때는 흐려지기만 200ms',
     '96% 에서 커지며 흐려짐 300ms(ease), 닫을 때는 같은 길을 거꾸로 200ms. 뒤 어둠도 같은 곡선·같은 시간',
     '되튐 없음 · 0.9 보다 0.96 · 닫힘은 열림을 거꾸로, 더 빠르게'),
    ('menu', '메뉴', '5곳 · PopupMenuButton·showMenu',
     'Material 메뉴: 판이 위에서 아래로 펼쳐지며 줄이 하나씩 차례로 흐려져 나타남 300ms',
     '눌린 단추의 모서리에서 96% 로 커지며 흐려짐 200ms, 줄은 처음부터 다 있음. 닫힘 120ms',
     '자주 여는 메뉴는 줄을 차례로 띄우지 않음 · 팝오버는 누른 곳에서 커짐'),
    ('sheet', '아래 판', '5곳 · showAppSheet·대표 색',
     '아래에서 300ms 에 올라오고 200ms 에 내려감',
     '아래에서 440ms 에 올라오고(화면 열기와 같은 길이) 300ms 에 내려감',
     '서랍·판은 200–500ms · 들어온 쪽으로 나감'),
    ('save', '저장 팝업', '9곳 · showSavePopup',
     '배경 흐림 200 + 카드 90% 되튐 460 + 위 판·아래 몸 18px 벌어짐 420. 세 겹이 서로 다른 곡선',
     '카드 96% 와 판·몸 벌어짐을 한 곡선 300ms 로 함께. 점이 켜지는 것은 그대로(결과를 알리는 내용)',
     '한 물체의 움직임은 한 곡선·한 길이 · 축하는 드물 때만'),
    ('picker', '슬롯 고르기', '1곳 · SAVE TO',
     '창이 되튀며 커지는 동안 C1–C7 번호가 60ms 간격으로 하나씩 튀어나옴',
     '창만 커지고 번호 줄은 처음부터 있음',
     '덮개 하나에 등장 하나: 판이 움직이면 안의 것은 이미 있음'),
    ('signin', '로그인', '1곳 · L2 고친 안',
     '(먼저 올린 L2) 창이 커진 뒤 마크·칸·단추가 40ms 간격으로 떠오름',
     '창만 96% 에서 커짐. 로그인 중엔 머리 아래 빨간 줄이 흐름, 되면 "로그인됨 ✓" 440ms 뒤 거꾸로 닫힘',
     '덮개 하나에 등장 하나 · 결과는 분명하게'),
]

POP_EASE_OUT = EASE
POP_SPRING = 'cubic-bezier(.34,1.56,.64,1)'


def popup_css():
    k = 'var(--k)'
    css = f'''
.app{{position:absolute;inset:0;padding:26px 16px 0}}
.app .hd{{display:flex;align-items:center;justify-content:space-between;padding:0 4px 12px}}
.app .hd b{{font-size:24px}}
.app .more{{appearance:none;border:0;background:transparent;color:#EDEDEB;width:40px;height:40px;border-radius:8px;font-size:20px;cursor:pointer}}
.app .row{{height:56px;border:1px solid #2F2D2B;border-radius:8px;background:#1A1917;margin-bottom:8px;display:flex;align-items:center;gap:12px;padding:0 12px}}
.app .row i{{font-style:normal;font:700 22px 'Barlow Condensed',sans-serif;color:#9C9A96;width:30px}}
.app .row span{{font-size:14px;font-weight:600}}
.app .filter{{position:absolute;left:16px;bottom:78px;appearance:none;border:1px solid #3B3936;background:#131210;color:#EDEDEB;height:36px;padding:0 14px;border-radius:8px;font:600 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.pscrim{{position:absolute;inset:0;z-index:5;background:rgba(0,0,0,.5);border:0;padding:0;cursor:pointer}}
.pscrim.clear{{background:transparent}}
.card{{position:absolute;z-index:6;left:24px;right:24px;top:50%;translate:0 -50%;border-radius:16px;border:1px solid #2F2D2B;background:#201F1D;box-shadow:0 24px 60px rgba(0,0,0,.6);overflow:hidden}}
.card .ph{{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 6px 0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 14px 'Barlow Condensed',sans-serif;letter-spacing:.08em;position:relative}}
.card .ph button{{appearance:none;border:0;background:transparent;width:28px;height:28px;font-size:18px;color:#5C5954;cursor:pointer}}
.card .bd{{padding:18px 16px 16px;display:flex;flex-direction:column;gap:12px;font-size:14px;line-height:21px}}
.btns{{display:flex;justify-content:flex-end;gap:8px}}
.ob,.fb{{appearance:none;height:40px;padding:0 14px;border-radius:8px;font:700 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;display:flex;align-items:center;gap:6px}}
.ob{{border:1px solid #3B3936;background:transparent;color:#C9C7C2}}
.fb{{border:0;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210}}
.fb.done{{background:#3FB27F;color:#fff}}
.fld{{display:flex;flex-direction:column;gap:4px;font-size:12px;color:#9C9A96}}
.fld i{{font-style:normal;height:40px;border:1px solid #3B3936;border-radius:8px;background:#131210;display:flex;align-items:center;padding:0 12px;font-size:14px;color:#EDEDEB}}
.busy .fld i{{opacity:.5}}
.mark{{align-self:center;width:44px;height:44px;border-radius:50%;border:2px solid #3B3936;position:relative;box-sizing:border-box}}
.mark::after{{content:'';position:absolute;left:50%;top:4px;width:7px;height:7px;margin-left:-3.5px;border-radius:50%;background:#E85A47}}
.flow{{position:absolute;left:0;bottom:-2px;height:2px;width:30%;background:#E85A47;opacity:0}}
.menu{{position:absolute;z-index:6;right:16px;top:70px;width:220px;border-radius:8px;border:1px solid #2F2D2B;background:#201F1D;padding:8px 0;box-shadow:0 18px 40px rgba(0,0,0,.5)}}
.menu .mi{{height:44px;display:flex;align-items:center;padding:0 16px;font-size:14px}}
.menu .mi.dim{{color:#6E6C68;font-size:12px;height:32px}}
.menu hr{{border:0;border-top:1px solid #2F2D2B;margin:6px 0}}
.sheet{{position:absolute;z-index:6;left:0;right:0;bottom:0;border-radius:16px 16px 0 0;background:#1A1917;border-top:1px solid #3B3936;padding:10px 16px 28px}}
.sheet .grab{{width:40px;height:4px;border-radius:2px;background:#3B3936;margin:0 auto 14px}}
.sheet b{{display:block;font-size:16px;margin-bottom:12px}}
.sheet .chips2{{display:flex;flex-wrap:wrap;gap:8px;margin-bottom:12px}}
.sheet .chips2 span{{height:32px;padding:0 12px;border:1px solid #3B3936;border-radius:999px;display:flex;align-items:center;font-size:13px;color:#C9C7C2}}
.sheet .chips2 span.on{{background:#B8331F;border-color:#B8331F;color:#fff}}
.save{{position:absolute;z-index:6;left:45px;right:45px;top:50%;translate:0 -50%;border-radius:16px;border:1px solid #2F2D2B;background:#201F1D;box-shadow:0 24px 64px rgba(0,0,0,.65);overflow:hidden}}
.save .pl{{height:96px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;display:flex;align-items:center;justify-content:center;font:700 44px 'Barlow Condensed',sans-serif}}
.save .gr{{height:18px;margin:-9px 16px 0;position:relative;border-radius:9px;background:#131210;display:flex;justify-content:space-around;align-items:center;padding:0 10px}}
.save .gr i{{width:7px;height:7px;border-radius:50%;background:#3B3936}}
.save .sb{{padding:18px 16px 20px;text-align:center;font-size:14px;line-height:22px}}
.save .sb small{{display:block;color:#3FB27F;font-weight:700}}
.pick .rw{{height:44px;display:flex;align-items:center;gap:12px;padding:0 16px;font-size:14px}}
.badge{{width:30px;height:24px;border-radius:6px;background:#131210;border:1px solid #3B3936;display:flex;align-items:center;justify-content:center;font:700 13px 'Barlow Condensed',sans-serif;color:#C9C7C2}}
.slowbar{{display:flex;gap:8px;align-items:center}}
.cmp{{font-size:13px;line-height:20px}}
.cr{{display:grid;grid-template-columns:120px 1fr 1fr;gap:12px;padding:8px 12px;border-bottom:1px solid #262523;color:#C9C7C2}}
.cr.ch{{color:#6E6C68;font-size:12px;font-weight:600;border-bottom-color:#2F2D2B}}
.cr span:first-child{{color:#EDEDEB;font-weight:600}}
.cr.ch span:first-child{{color:#6E6C68}}
.cr small{{display:block;color:#6E6C68;font-size:11px;font-weight:400}}
.cr.on{{background:#1E1C1A}}
.rules{{margin:0;padding:12px 16px 14px 32px;font-size:13px;line-height:21px;color:#C9C7C2}}
.rules b{{color:#EDEDEB}}
'''
    for p in (0, 1):
        css += f'''
@keyframes fadein{p}{{from{{opacity:0}}to{{opacity:1}}}}
@keyframes fadeout{p}{{from{{opacity:1}}to{{opacity:0}}}}
@keyframes grow9{p}{{from{{opacity:0;transform:scale(.9)}}to{{opacity:1;transform:none}}}}
@keyframes grow96{p}{{from{{opacity:0;transform:scale(.96)}}to{{opacity:1;transform:none}}}}
@keyframes shrink96{p}{{from{{opacity:1;transform:none}}to{{opacity:0;transform:scale(.96)}}}}
@keyframes unfold{p}{{from{{clip-path:inset(0 0 100% 0)}}to{{clip-path:inset(0 0 0 0)}}}}
@keyframes up{p}{{from{{transform:translateY(100%)}}to{{transform:none}}}}
@keyframes down{p}{{from{{transform:none}}to{{transform:translateY(100%)}}}}
@keyframes rise{p}{{from{{opacity:0;transform:translateY(12px)}}to{{opacity:1;transform:none}}}}
@keyframes pop{p}{{from{{transform:scale(0)}}to{{transform:none}}}}
@keyframes partup{p}{{from{{transform:translateY(-18px)}}to{{transform:none}}}}
@keyframes partdown{p}{{from{{transform:translateY(18px)}}to{{transform:none}}}}
@keyframes dot{p}{{from{{background:#3B3936;transform:scale(.6)}}to{{background:#E85A47;transform:none}}}}
@keyframes flow{p}{{0%{{opacity:1;transform:translateX(-100%)}}100%{{opacity:1;transform:translateX(340%)}}}}
/* scrim */
.p{p}.in .pscrim{{animation:fadein{p} calc(300ms * {k}) linear both}}
.p{p}.B.in .pscrim{{animation-timing-function:{POP_EASE_OUT}}}
.p{p}.out .pscrim{{animation:fadeout{p} calc(200ms * {k}) linear both}}
.p{p}.B.out .pscrim{{animation-timing-function:{POP_EASE_OUT}}}
.p{p}.menuk.in .pscrim{{animation:none}}
/* dialog-like cards */
.p{p}.A.in .card{{animation:grow9{p} calc(300ms * {k}) {POP_SPRING} both}}
.p{p}.A.out .card,.p{p}.A.out .save{{animation:fadeout{p} calc(200ms * {k}) linear both}}
.p{p}.B.in .card{{animation:grow96{p} calc(300ms * {k}) {POP_EASE_OUT} both}}
.p{p}.B.out .card,.p{p}.B.out .save{{animation:shrink96{p} calc(200ms * {k}) {POP_EASE_OUT} both}}
/* sign in, now: items rise after the card */
.p{p}.A.in .it{{animation:rise{p} calc(300ms * {k}) {POP_EASE_OUT} both;animation-delay:calc((var(--i) * 40ms + 120ms) * {k})}}
.p{p}.B.busy .flow{{animation:flow{p} calc(1000ms * {k}) linear infinite}}
/* picker, now: badges pop in turn */
.p{p}.A.in .pick .badge{{animation:pop{p} calc(300ms * {k}) {POP_SPRING} both;animation-delay:calc(var(--i) * 60ms * {k})}}
/* menu */
.p{p}.A.in .menu{{transform-origin:top right;animation:fadein{p} calc(100ms * {k}) linear both,unfold{p} calc(250ms * {k}) {POP_EASE_OUT} both}}
.p{p}.A.in .menu .mi,.p{p}.A.in .menu hr{{animation:fadein{p} calc(90ms * {k}) linear both;animation-delay:calc((var(--i) * 40ms + 40ms) * {k})}}
.p{p}.A.out .menu{{animation:fadeout{p} calc(200ms * {k}) linear both}}
.p{p}.B.in .menu{{transform-origin:top right;animation:grow96{p} calc(200ms * {k}) {POP_EASE_OUT} both}}
.p{p}.B.out .menu{{transform-origin:top right;animation:shrink96{p} calc(120ms * {k}) {POP_EASE_OUT} both}}
/* sheet */
.p{p}.A.in .sheet{{animation:up{p} calc(300ms * {k}) {POP_EASE_OUT} both}}
.p{p}.A.out .sheet{{animation:down{p} calc(200ms * {k}) {POP_EASE_OUT} both}}
.p{p}.B.in .sheet{{animation:up{p} calc(440ms * {k}) {POP_EASE_OUT} both}}
.p{p}.B.out .sheet{{animation:down{p} calc(300ms * {k}) {POP_EASE_OUT} both}}
/* save popup */
.p{p}.A.in .save{{animation:grow9{p} calc(460ms * {k}) {POP_SPRING} both}}
.p{p}.A.in .save .pl{{animation:partup{p} calc(420ms * {k}) {POP_EASE_OUT} both}}
.p{p}.A.in .save .sb{{animation:partdown{p} calc(420ms * {k}) {POP_EASE_OUT} both}}
.p{p}.B.in .save{{animation:grow96{p} calc(300ms * {k}) {POP_EASE_OUT} both}}
.p{p}.B.in .save .pl{{animation:partup{p} calc(300ms * {k}) {POP_EASE_OUT} both}}
.p{p}.B.in .save .sb{{animation:partdown{p} calc(300ms * {k}) {POP_EASE_OUT} both}}
.p{p}.in .save .gr i.lit{{animation:dot{p} calc(200ms * {k}) {POP_EASE_OUT} both;animation-delay:calc(520ms * {k})}}
.p{p}.in .save .sb small{{animation:fadein{p} calc(200ms * {k}) linear both;animation-delay:calc(700ms * {k})}}
'''
    return css


def build_popup():
    data = json.dumps({
        'kinds': [{'k': k, 't': t, 'where': w, 'now': a, 'new': b, 'rule': r} for k, t, w, a, b, r in POP_KINDS],
    }, ensure_ascii=False)
    rows = ''.join(f'<div class="row"><i>C{i + 1}</i><span>{n}</span></div>' for i, (n, _, _) in enumerate(SLOTS[:5]))
    menu_items = [('세트 적용', True), ('도쿄 여름', False), ('흑백 산책', False), (None, None),
                  ('레시피로 모두 저장', False), ('세트로 저장', False), (None, None), ('백업에서 복원', False)]
    menu = ''.join('<hr style="--i:%d">' % i if t is None else f'<div class="mi{" dim" if d else ""}" style="--i:{i}">{t}</div>'
                   for i, (t, d) in enumerate(menu_items))
    dots = ''.join(f'<i class="{"lit" if k == 2 else ""}"></i>' for k in range(7))
    picks = ''.join(f'<div class="rw"><span class="badge" style="--i:{i}">C{i + 1}</span>{n}</div>' for i, (n, _, _) in enumerate(SLOTS))
    screen = f'''<div class="screen {{{{stageCls}}}}" style="--k:{{{{k}}}}"><div class="app">
<div class="hd"><b>카메라</b><button type="button" class="more" aria-label="더 보기" onClick="{{{{openMenu}}}}">⋯</button></div>{rows}
<button type="button" class="filter" onClick="{{{{openSheet}}}}">필터</button></div>
<sc-if value="{{{{showScrim}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="pscrim {{{{scrimCls}}}}" aria-label="닫기" onClick="{{{{close}}}}"></button></sc-if>
<sc-if value="{{{{isDialog}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="card" role="dialog" aria-label="확인"><div class="bd">C3 에서 바꾼 값을 버릴까요?<div class="btns"><button type="button" class="ob" onClick="{{{{close}}}}">취소</button><button type="button" class="fb" onClick="{{{{close}}}}">버리기</button></div></div></div></sc-if>
<sc-if value="{{{{isMenu}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="menu" role="menu">{menu}</div></sc-if>
<sc-if value="{{{{isSheet}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="sheet" role="dialog" aria-label="필터"><div class="grab"></div><b>필터</b><div class="chips2"><span class="on">모든 레시피</span><span>도쿄 밤</span><span>여름 필름</span><span>흑백 거리</span></div><div class="chips2"><span class="on">이번 달</span><span>지난달</span><span>올해</span></div></div></sc-if>
<sc-if value="{{{{isSave}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="save" role="status" onClick="{{{{close}}}}"><div class="pl">C3</div><div class="gr">{dots}</div><div class="sb">도쿄 밤<small>저장 완료</small></div></div></sc-if>
<sc-if value="{{{{isPicker}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="card pick" role="dialog" aria-label="저장할 곳"><div class="ph">SAVE TO<button type="button" aria-label="닫기" onClick="{{{{close}}}}">×</button></div>{picks}</div></sc-if>
<sc-if value="{{{{isSignin}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="card" role="dialog" aria-label="로그인"><div class="ph">SIGN IN<button type="button" aria-label="닫기" onClick="{{{{close}}}}">×</button><span class="flow"></span></div>
<div class="bd"><span class="mark it" style="--i:0"></span><div class="fld it" style="--i:1"><span>이메일</span><i>photo@example.com</i></div><div class="fld it" style="--i:2"><span>비밀번호</span><i>••••••••</i></div>
<div class="btns it" style="--i:3"><span class="ob">계정 만들기</span><button type="button" class="fb {{{{fbCls}}}}" onClick="{{{{submit}}}}">{{{{fbText}}}}</button></div></div></div></sc-if>
<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    table = '''<div class="cmp"><div class="cr ch"><span>팝업</span><span>지금 앱</span><span>새 안</span></div>
<sc-for list="{{kinds}}" as="r" hint-placeholder-count="6"><div class="cr {{r.cls}}"><span>{{r.t}}<small>{{r.where}}</small></span><span>{{r.now}}</span><span>{{r.new}}<small>{{r.rule}}</small></span></div></sc-for></div>'''
    body = f'''<div class="grid">
    <div class="stagewrap"><div class="phone">{screen}</div></div>
    <div class="rail">
      <div class="plate"><div class="h">POPUP MOTION<span>지금 앱 / 새 안</span></div>{chips()}
        <div class="chips" style="padding-top:0"><sc-for list="{{{{kindChips}}}}" as="o" hint-placeholder-count="6"><button type="button" class="chip {{{{o.cls}}}}" onClick="{{{{o.pick}}}}">{{{{o.t}}}}</button></sc-for></div>
        <div class="acts" style="padding:0 10px 12px"><button class="replay" type="button" onClick="{{{{replay}}}}">다시 열기</button><sc-for list="{{{{speeds}}}}" as="s" hint-placeholder-count="2"><button type="button" class="ghost {{{{s.cls}}}}" onClick="{{{{s.pick}}}}">{{{{s.t}}}}</button></sc-for></div></div>
      <div class="plate"><div class="h">NOW · NEW<span>팝업마다</span></div>{table}</div>
      <div class="plate"><div class="h">RULES<span>emilkowalski/skills 의 review-animations · choreograph · animate</span></div>
        <ol class="rules"><li><b>덮개 하나에 등장 하나</b>: 판이 움직이면 안의 줄·칸·번호는 이미 있다(판이 커진 뒤 안을 또 차례로 띄우지 않음)</li>
        <li><b>되튐 없음</b>: 팝업은 감속 곡선 하나(앱 ease = 0.22, 1, 0.36, 1). 되튀는 곡선은 작은 점에만</li>
        <li><b>96% 에서</b>: 90% 는 툭 튀어 보인다. 메뉴는 누른 단추 쪽 모서리에서 커진다(가운데 창은 가운데에서)</li>
        <li><b>닫힘은 열림을 거꾸로, 더 빠르게</b>: 흐려지기만 하지 않는다. 뒤 어둠은 카드와 같은 곡선·같은 시간</li>
        <li><b>자주 여는 것일수록 짧게</b>: 메뉴 200/120, 확인 창 300/200, 아래 판 440/300(서랍은 200–500)</li></ol></div>
    </div>
  </div>'''
    script = f'''const DATA = {data};
const MODES = [{{ k: 'A', t: '지금 앱' }}, {{ k: 'B', t: '새 안 (Emil 기준)' }}];
const OUT = {{ A: {{ dialog: 200, menu: 200, sheet: 200, save: 200, picker: 200, signin: 200 }}, B: {{ dialog: 200, menu: 120, sheet: 300, save: 200, picker: 200, signin: 200 }} }};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'B', tick = st.tick || 0, k = st.k || 1;
    const kind = st.kind === undefined ? 'dialog' : st.kind, phase = st.phase || 'in', sign = st.sign || 'idle';
    const go = (patch) => {{ clearTimeout(this._t); this.setState({{ phase: 'in', sign: 'idle', ...patch, tick: (this.state && this.state.tick || 0) + 1 }}); }};
    const close = () => {{
      if (!this.state || !this.state.kind || this.state.phase === 'out') return;
      const m = this.state.mode || 'B', kk = this.state.k || 1;
      clearTimeout(this._t);
      this.setState({{ phase: 'out', tick: (this.state.tick || 0) + 1 }});
      this._t = setTimeout(() => this.setState({{ kind: null, phase: 'in' }}), OUT[m][this.state.kind] * kk + 30);
    }};
    const open = (kd) => () => go({{ kind: kd }});
    const cur = DATA.kinds.find((x) => x.k === kind) || DATA.kinds[0];
    return {{
      k, stageCls: ['p' + (tick % 2), mode, kind ? phase : '', kind === 'menu' ? 'menuk' : '', kind === 'signin' && sign === 'busy' ? 'busy' : ''].join(' '),
      showScrim: !!kind, scrimCls: kind === 'menu' ? 'clear' : '',
      isDialog: kind === 'dialog', isMenu: kind === 'menu', isSheet: kind === 'sheet', isSave: kind === 'save', isPicker: kind === 'picker', isSignin: kind === 'signin',
      fbText: sign === 'busy' ? '로그인 중' : sign === 'done' ? '로그인됨 ✓' : '로그인',
      fbCls: sign === 'done' ? 'done' : '',
      submit: () => {{
        if (sign !== 'idle') return;
        this.setState({{ sign: 'busy' }});
        clearTimeout(this._t);
        this._t = setTimeout(() => {{
          this.setState({{ sign: 'done' }});
          this._t = setTimeout(close, (mode === 'B' ? 440 : 0) * k);
        }}, 1200 * k);
      }},
      close, openMenu: open('menu'), openSheet: open('sheet'),
      spec: {{ title: (mode === 'A' ? '지금 앱 · ' : '새 안 · ') + cur.t }},
      modes: MODES.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === 'B' ? 'rec' : ''].join(' '), pick: () => go({{ mode: o.k, kind: kind || 'dialog' }}) }})),
      kindChips: DATA.kinds.map((x) => ({{ t: x.t, cls: x.k === kind ? 'on' : '', pick: open(x.k) }})),
      kinds: DATA.kinds.map((x) => ({{ ...x, cls: x.k === kind ? 'on' : '' }})),
      speeds: [1, 4].map((v) => ({{ t: v === 1 ? '보통 속도' : '4배 느리게', cls: v === k ? 'on' : '', pick: () => go({{ k: v, kind: kind || 'dialog' }}) }})),
      replay: () => go({{ kind: kind || 'dialog' }}),
    }};
  }}
}}'''
    return page('팝업 움직임', 'POPUP MOTION · EMIL KOWALSKI', '팝업 움직임',
                '확인 창·메뉴·아래 판·저장 팝업·슬롯 고르기·로그인을 <b>지금 앱</b>과 <b>새 안</b>으로 번갈아 연다. 4배 느리게로 겹침과 되튐을 본다. 앱에는 아직 넣지 않았다.',
                body, script, css_join(), 1180)


def css_join():
    return popup_css()


BOARDS = {
    'MotionWait.dc.html': build_wait,
    'MotionSignIn.dc.html': build_sign,
    'MotionRest.dc.html': build_rest,
    'WbFit.dc.html': build_wb,
    'PopupMotion.dc.html': build_popup,
}

if __name__ == '__main__':
    for name, build in BOARDS.items():
        html = build()
        holes = re.findall(r'\{\{([^}]*)\}\}', html.split('<script type="text/x-dc"')[0])
        bad = [h for h in holes if not re.fullmatch(r"\s*(\$?[A-Za-z_][\w$]*(\.[\w$]+)*|true|false|null|-?\d+(\.\d+)?|'[^']*')\s*", h)]
        assert not bad, (name, bad)
        with open(os.path.join(sys.argv[1], name), 'w') as f:
            f.write(html)
        print('ok', name, len(html))
