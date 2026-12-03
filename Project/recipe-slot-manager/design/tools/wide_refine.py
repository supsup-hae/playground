"""Builds WideRefine.dc.html: the A choices after the first answers
(2026-12-03), for the parts still asked about.

  camera   one header row (A1-1) + slot cards (A3) that keep the dot track,
           and what goes in the space left under C7
  dots     how the dot track moves: pick, waiting to save, writing, done
  sets     the shelf stays; a picked can opens the richer view below it
Shares the drawing helpers of wide_choices.py.
Usage:
    python3 tools/wide_refine.py <canvas dir>
"""
import os
import sys

from wide_choices import (C, CSS, SET_SLOTS, SLOTS, bottom, icon, photo_tiles, side_panel,
                          small_can, value_plates)

EASE = 'cubic-bezier(.22,1,.36,1)'
SPRING = 'cubic-bezier(.34,1.56,.64,1)'

MORE_CSS = f"""
.track{{width:26px;flex:none;border:1px solid {C['line']};border-top:0;border-radius:0 0 13px 13px;background:{C['bg']};
  display:flex;flex-direction:column;gap:8px;padding-bottom:8px}}
.track .d{{position:relative;display:grid;place-items:center;flex:none}}
.track .d::before{{content:'';width:10px;height:10px;border-radius:50%;background:{C['text']}}}
.track .d.empty::before{{background:none;border:1.5px solid {C['faint']};width:9px;height:9px}}
.track .d .sel{{position:absolute;width:14px;height:14px;border-radius:50%;background:{C['accent']};box-shadow:0 0 0 3px {C['bg']};transform:scale(0)}}
.track .d.on .sel{{transform:scale(1)}}
.track .d .rip{{position:absolute;width:14px;height:14px;border-radius:50%;border:2px solid {C['accent']};opacity:0}}
.track .d.pend::after{{content:'';position:absolute;width:18px;height:18px;border-radius:50%;border:1.5px solid {C['accent']}}}
.cards{{flex:1;display:flex;flex-direction:column;gap:8px}}
.whole{{margin-top:auto;border-top:1px solid {C['divider']};padding:10px 0 0 38px;display:flex;flex-direction:column;gap:8px}}
.whole .ln{{display:flex;align-items:baseline;gap:10px;font-size:13px;color:{C['muted']}}}
.whole h5{{margin:0;font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.16em;color:{C['dim']}}}
.whole .ln b{{margin-left:auto;font-weight:600;color:{C['text']}}}
.whole .bt{{display:flex;gap:8px}}
.whole .bt .btn{{height:32px;font-size:13px;padding:0 12px}}
.demo{{display:flex;gap:12px;padding:16px;border:1px solid {C['line']};border-radius:8px;background:{C['bg']};width:300px}}
.mini{{height:40px;border:1px solid {C['line']};border-radius:6px;background:{C['surface']};display:flex;align-items:center;gap:10px;padding:0 10px;font-size:13px}}
.mini b{{font:700 15px 'Barlow Condensed',sans-serif;color:{C['dim']};width:22px}}
.mini small{{margin-left:auto;font-size:11px;color:{C['muted']}}}
.demo .track .d{{height:40px}}
.demo .track{{gap:6px}}
.demo .cards{{gap:6px}}
.state{{font-size:13px;color:{C['muted']};line-height:20px;max-width:300px}}
.state b{{color:{C['text']}}}
/* pick: C1 -> C3 -> C5, 4.8s */
@keyframes selA{{0%,30%{{transform:scale(1)}}33%,97%{{transform:scale(0)}}100%{{transform:scale(1)}}}}
@keyframes selB{{0%,33%{{transform:scale(0)}}40%,63%{{transform:scale(1)}}66%,100%{{transform:scale(0)}}}}
@keyframes selC{{0%,66%{{transform:scale(0)}}73%,97%{{transform:scale(1)}}100%{{transform:scale(0)}}}}
@keyframes ripB{{0%,33%{{opacity:0;transform:scale(.6)}}34%{{opacity:.75;transform:scale(.6)}}40%,100%{{opacity:0;transform:scale(2.8)}}}}
@keyframes ripC{{0%,66%{{opacity:0;transform:scale(.6)}}67%{{opacity:.75;transform:scale(.6)}}73%,100%{{opacity:0;transform:scale(2.8)}}}}
@keyframes ripA{{0%{{opacity:.75;transform:scale(.6)}}6%,100%{{opacity:0;transform:scale(2.8)}}}}
@keyframes cardA{{0%,32%{{border-color:{C['accent']}}}33%,99%{{border-color:{C['line']}}}100%{{border-color:{C['accent']}}}}}
@keyframes cardB{{0%,32%{{border-color:{C['line']}}}33%,65%{{border-color:{C['accent']}}}66%,100%{{border-color:{C['line']}}}}}
@keyframes cardC{{0%,65%{{border-color:{C['line']}}}66%,99%{{border-color:{C['accent']}}}100%{{border-color:{C['line']}}}}}
.pick .d1 .sel{{animation:selA 4.8s {SPRING} infinite}}.pick .d1 .rip{{animation:ripA 4.8s {EASE} infinite}}
.pick .d3 .sel{{animation:selB 4.8s {SPRING} infinite}}.pick .d3 .rip{{animation:ripB 4.8s {EASE} infinite}}
.pick .d5 .sel{{animation:selC 4.8s {SPRING} infinite}}.pick .d5 .rip{{animation:ripC 4.8s {EASE} infinite}}
.pick .m1{{animation:cardA 4.8s steps(1) infinite}}.pick .m3{{animation:cardB 4.8s steps(1) infinite}}.pick .m5{{animation:cardC 4.8s steps(1) infinite}}
/* writing: the record lamp, slow and never fully off */
@keyframes lamp{{0%,100%{{opacity:1}}50%{{opacity:.35}}}}
.write .d3 .sel{{transform:scale(1);animation:lamp .9s ease-in-out infinite}}
/* done: one ripple, then still */
@keyframes doneRip{{0%,20%{{opacity:0;transform:scale(.6)}}21%{{opacity:.75;transform:scale(.6)}}35%,100%{{opacity:0;transform:scale(2.8)}}}}
@keyframes doneLamp{{0%,20%{{opacity:1}}5%,15%{{opacity:.35}}21%,100%{{opacity:1}}}}
.done .d3 .sel{{transform:scale(1);animation:doneLamp 3s ease-in-out infinite}}.done .d3 .rip{{animation:doneRip 3s {EASE} infinite}}
@media (prefers-reduced-motion:reduce){{.demo *{{animation:none!important}}}}
"""


def track(states, row_h, gap, top=0):
    out = f'<div class="track" style="gap:{gap}px;padding-top:{top}px">'
    for i, st in enumerate(states):
        out += f'<span class="d d{i + 1} {st}" style="height:{row_h}px"><i class="sel"></i><i class="rip"></i></span>'
    return out + '</div>'


def camera_cards(row_h=82, gap=8, whole=True):
    states = ['on'] + [''] * 4 + ['pend', '']
    cards = ''
    for i, (n, nm, f, ch) in enumerate(SLOTS):
        chips = ''.join(f'<span class="vchip"><i>{k}</i>{v}</span>' for k, v in ch)
        cards += (f'<div class="card{" on" if i == 0 else ""}" style="height:{row_h}px"><span class="no">{n}</span>'
                  f'<span class="bd"><b>{nm}</b><small>{f}</small><span class="chips" style="margin-top:4px">{chips}</span></span></div>')
    block = ''
    if whole:
        block = (f'<div class="whole"><div class="ln"><h5>C1–C7 전체</h5>같은 세트<b>도쿄 밤 산책</b></div>'
                 f'<div class="bt"><span class="btn o">세트로 저장</span><span class="btn o">레시피로 모두 저장</span></div></div>')
    return (f'<div style="width:380px;padding:0 12px 12px;display:flex;flex-direction:column;border-right:1px solid {C["divider"]}">'
            f'<div style="display:flex;gap:12px">{track(states, row_h, gap, 12)}<div class="cards" style="gap:{gap}px;padding-top:12px">{cards}</div></div>'
            f'{block}</div>')


def one_head(title, sub, buttons):
    return (f'<div class="one"><span class="mark"></span><span class="dot"></span><span class="model">X-T5</span>'
            f'<span class="sep"></span><span class="ttl">{title}</span><span class="sub">{sub}</span>'
            f'<span class="sp"></span>{"".join(f"<span class=ibtn>{icon(b)}</span>" for b in buttons)}'
            f'<span class="sep"></span><span class="ibtn">{icon("cloud")}</span><span class="ibtn">{icon("user")}</span></div>')


def camera_screen(w, h):
    head = one_head('카메라', 'X-T5 · 사용자 설정 C1–C7', ['sync', 'more'])
    editor = (f'<div style="flex:1;padding:12px 14px;display:flex;flex-direction:column;gap:14px">'
              f'<div class="ed-head"><span class="cn">C1</span><span class="sel">Recipe 1<small>PROVIA/STANDARD</small>'
              f'{icon("down", 16)}</span><span class="ibtn">{icon("bookmark")}</span></div>{value_plates(w - 470)}</div>')
    body = f'<div class="frame" style="left:16px;right:16px;top:72px;bottom:112px;display:flex">{camera_cards()}{editor}</div>'
    scale = 720 / w
    return (f'<div class="shot" style="height:{int(h * scale)}px"><div class="scr" style="width:{w}px;height:{h}px;transform:scale({scale})">'
            f'{head}{body}{bottom(2)}</div></div>')


def dot_demo(cls, rows, title, text):
    names = ['Recipe 1', 'Recipe 2', 'Recipe 3', 'Recipe 4', 'Recipe 5', 'Recipe 6', 'Recipe 7']
    side = {'write': {2: '쓰는 중'}, 'done': {2: '저장함'}}.get(cls, {})
    minis = ''.join(f'<div class="mini m{i + 1}"><b>C{i + 1}</b>{names[i]}<small>{side.get(i, "")}</small></div>'
                    for i in range(rows))
    states = {'pick': [''] * rows, 'write': [''] * rows, 'done': [''] * rows,
              'pend': ['on', '', 'pend', '', '', ''][:rows]}[cls]
    return (f'<div class="fig"><div class="tag"><i class="new">{title}</i></div>'
            f'<div class="demo {cls}">{track(states, 40, 6)}<div class="cards">{minis}</div></div>'
            f'<p class="state">{text}</p></div>')


def set_view():
    cans = (f'<div style="position:absolute;left:32px;top:88px;display:flex;gap:56px;align-items:flex-end">'
            f'<span style="display:flex;flex-direction:column;align-items:center;gap:16px">{small_can(["#3F6FA8", "#C8553D", "#B85C7A", "#3E8A8A", None, None, None], True)}<b style="font-size:15px">도쿄 밤 산책</b></span>'
            f'<span style="display:flex;flex-direction:column;align-items:center;gap:16px;opacity:.5">{small_can(["#3E8A8A", "#C8553D", None, None, None, None, None])}<span style="font-size:15px">카페 투어</span></span>'
            f'<span style="display:flex;flex-direction:column;align-items:center;gap:16px;opacity:.5">{small_can(["#C8553D", "#D98A3A", "#3F6FA8", "#3E8A8A", "#B85C7A", None, None])}<span style="font-size:15px">여름 휴가 제주</span></span></div>')

    def card(n, nm, f, col):
        if nm is None:
            return (f'<div class="card" style="height:60px;border-style:dashed"><span class="no">{n}</span>'
                    f'<span class="bd"><small style="padding-top:8px">비워 둠</small></span></div>')
        return (f'<div class="card" style="height:60px"><span class="no">{n}</span><span class="bd"><b>'
                f'<i style="display:inline-block;width:8px;height:8px;border-radius:50%;background:{col};margin-right:6px"></i>{nm}</b>'
                f'<small>{f}</small></span></div>')
    left = ''.join(card(*s) for s in SET_SLOTS[:4])
    right = ''.join(card(*s) for s in SET_SLOTS[4:])
    dots = ''.join(f'<i style="width:8px;height:8px;border-radius:50%;background:{C["text"] if s[1] else "none"};'
                   f'border:{"0" if s[1] else "1.5px solid " + C["faint"]}"></i>' for s in SET_SLOTS)
    head = (f'<div style="height:72px;background:{C["plate"]};color:{C["plateText"]};padding:12px 16px;display:flex;flex-direction:column;gap:10px">'
            f'<div style="font-size:18px;font-weight:600">도쿄 밤 산책</div>'
            f'<div style="height:14px;border-radius:7px;background:#131210;display:flex;align-items:center;gap:10px;padding:0 8px">{dots}</div></div>')
    middle = (f'<div style="flex:1;padding:14px 16px;display:flex;flex-direction:column;gap:12px">'
              f'<div style="display:grid;grid-template-columns:1fr 1fr;gap:8px"><div style="display:flex;flex-direction:column;gap:8px">{left}</div>'
              f'<div style="display:flex;flex-direction:column;gap:8px">{right}</div></div>'
              f'<div class="plate"><h4>PHOTOS<em>14장</em></h4><div style="padding:8px">{photo_tiles(8, 8)}</div></div>'
              f'<div style="display:flex;gap:8px;align-items:center;margin-top:auto"><span style="flex:1"></span><span class="ibtn">{icon("pencil")}</span>'
              f'<span class="ibtn">{icon("swap")}</span><span class="btn f">{icon("camera", 16)}카메라에 저장</span></div></div>')
    card_box = (f'<div style="position:absolute;left:16px;right:16px;top:206px;bottom:112px;border:1px solid {C["line"]};border-radius:12px;overflow:hidden;display:flex;flex-direction:column">'
                f'{head}<div style="flex:1;display:flex">{middle}{side_panel(340)}</div></div>'
                f'<i style="position:absolute;left:66px;top:194px;width:0;height:0;border:12px solid transparent;border-bottom-color:{C["plate"]};border-top:0"></i>')
    head = one_head('세트', '3개', ['plus'])
    return f'<div class="shot"><div class="scr">{head}{cans}{card_box}{bottom(1)}</div></div>'


def build():
    pts = lambda xs: '<ul class="pts">' + ''.join(f'<li>{x}</li>' for x in xs) + '</ul>'
    page = f'''<div class="page">
  <div class="eyebrow">DECISIONS · A · REFINED</div>
  <h1>정할 것 A · 답을 반영한 시안 (2026-12-03)</h1>
  <p class="lede">A1 ③ 사진, A2, A4 는 고르신 안 그대로 앱에 넣습니다. 아래는 <b>더 물어보신 것</b>만 다시 그렸습니다.</p>

  <section class="sec">
    <h2><small>A1①+A3</small>카메라 화면: 한 줄 머리 + 슬롯 카드 + 점 줄</h2>
    <p class="say">카드로 바꿔도 <b>왼쪽 점 줄은 그대로</b> 둡니다. 점이 카드 한 장마다 하나씩 맞춰지고, 고르면 지금처럼 빨간 점이 튀어나옵니다.
    C7 아래에 남는 자리에는 <b>카메라 전체(C1–C7)에 대한 일</b>을 둡니다. 지금은 ⋯ 메뉴 안에 숨어 있는 "세트로 저장"·"레시피로 모두 저장"을 꺼내고,
    지금 카메라와 똑같은 세트가 있으면 그 이름을 보여 줍니다(없으면 "같은 세트 없음"). ⋯ 메뉴에도 그대로 남깁니다.</p>
    <div class="row">
      <div class="fig"><div class="tag"><i class="new">1440×900</i>남는 자리가 작을 때</div>{camera_screen(1440, 900)}
      {pts(['카드 일곱 장 아래에 카메라 전체 칸이 붙습니다.', 'C6 처럼 저장 전 변경이 있는 슬롯은 점 둘레에 빨간 고리가 생깁니다.'])}</div>
      <div class="fig"><div class="tag"><i class="new">1920×1080</i>남는 자리가 클 때</div>{camera_screen(1920, 1080)}
      {pts(['카드는 커지지 않고, 카메라 전체 칸은 칸 맨 아래에 붙어 있습니다.', '창이 1440×900 보다 낮아 자리가 모자라면 카드 목록만 스크롤되고 카메라 전체 칸은 아래에 남습니다.'])}</div>
    </div>
  </section>

  <section class="sec">
    <h2><small>A3</small>점 줄의 움직임</h2>
    <p class="say">제 생각: <b>깜박임은 "지금 카메라에 쓰는 중"일 때만</b> 쓰는 것이 좋겠습니다. 고를 때는 지금처럼 한 번 튀어나오고 물결이 한 번 퍼지면 충분합니다.
    늘 깜박이면 눈이 피곤하고 "무슨 문제가 있나"로 읽힙니다. 쓰는 중 깜박임은 로그인 창의 기록등과 같은 박자(0.9초, 완전히 꺼지지 않음)로 맞춰
    앱 전체에서 "깜박임 = 카메라가 일하는 중" 한 가지 뜻만 갖게 합니다. 실제 속도로 움직입니다.</p>
    <div class="row">
      {dot_demo('pick', 6, '고르기', '<b>지금 앱과 같음.</b> 앞 점은 줄며 사라지고, 새 점이 튀어나오며 물결이 한 번 퍼집니다(0.3초).')}
      {dot_demo('pend', 6, '저장 전', '<b>새로 더함.</b> 바꾸고 아직 카메라에 쓰지 않은 슬롯은 점 둘레에 빨간 고리. 깜박이지 않습니다.')}
      {dot_demo('write', 6, '쓰는 중', '<b>새로 더함.</b> 카메라에 쓰는 동안 그 슬롯 점이 기록등처럼 천천히 깜박입니다. 세트 저장이면 쓰는 슬롯을 따라 점이 옮겨 갑니다.')}
      {dot_demo('done', 6, '다 씀', '<b>새로 더함.</b> 쓰기가 끝나면 깜박임이 멈추고 물결이 한 번 퍼진 뒤 그대로 켜져 있습니다. 실패하면 깜박임 없이 고리만 남습니다.')}
    </div>
  </section>

  <section class="sec">
    <h2><small>A1②</small>세트 화면: 선반은 그대로, 펼친 카드를 넓게</h2>
    <p class="say">말씀하신 방식이 좋다고 봅니다. 필름 통 선반과 펼치는 움직임은 그대로 두고, <b>펼쳐진 카드 안만</b> 안 ㄱ 처럼 채웁니다.
    왼쪽에 C1–C7 카드 두 줄(색 점·이름·필름), 그 아래 사진 줄과 단추, 오른쪽 340 에 카메라와 비교·저장 기록·지도.
    1440×900 에서 선반 아래 남는 높이(약 550)에 다 들어갑니다. 휴대폰은 지금처럼 줄 목록으로 펼칩니다.</p>
    <div class="row">
      <div class="fig"><div class="tag"><i class="new">안</i>선반 + 넓게 펼친 카드</div>{set_view()}
      {pts(['펼친 카드 머리(실버)와 점 막대, 통을 가리키는 뾰족 표시는 지금과 같습니다.', '바뀌는 것은 카드 안의 내용과 오른쪽 곁 칸입니다.'])}</div>
    </div>
  </section>
</div>'''
    return f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>화면 배치 다듬은 안</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&amp;display=swap" rel="stylesheet">
<style>{CSS}{MORE_CSS}</style>
</helmet>
{page}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":2300}}}}'>
class Component extends DCLogic {{
  renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
'''


if __name__ == '__main__':
    html = build()
    with open(os.path.join(sys.argv[1], 'WideRefine.dc.html'), 'w') as f:
        f.write(html)
    print('ok', len(html))
