"""Builds WideChoices.dc.html: the screen layout choices A1-A4 in
docs/decisions.md, each as the app today next to the proposal.

"Today" is a real capture of the app at 1440x900 (test/capture), copied
next to the board as wide/*.png. Proposals are drawn here at the same
size and shown at half size. Only token colours and sizes.
Usage:
    python3 tools/wide_choices.py <canvas dir> <capture dir> <icons.json>
<icons.json> holds the Phosphor regular and fill outlines of the four tab
icons (film-strip, stack, camera, images), cut from the fonts.
"""
import json
import os
import shutil
import sys

C = dict(recess='#0B0A09', bg='#131210', surface='#1A1917', raised='#201F1D', divider='#262523',
         line='#2F2D2B', strong='#3B3936', text='#EDEDEB', muted='#9C9A96', dim='#8A8781', faint='#5E5C59',
         plate='#E6E3DD', plateText='#131210', plateMuted='#5C5954', accent='#E85A47', chip='#B8331F',
         tint='#3B1E1A', success='#3FB27F')
CAPTURES = {
    'camera': 'app-2-1440x900.png',
    'sets': 'app-1-1440x900.png',
    'setEdit': 'app-1-1440x900-b.png',
}
SLOTS = [('C1', 'Recipe 1', 'PROVIA/STANDARD', [('GRAIN', 'OFF')]),
         ('C2', 'Recipe 2', 'Velvia/VIVID', [('GRAIN', 'WEAK, SMALL'), ('WB', 'AUTO')]),
         ('C3', 'Recipe 3', 'ASTIA/SOFT', [('GRAIN', 'STRONG, SMALL')]),
         ('C4', 'Recipe 4', 'PRO Neg. Hi', [('GRAIN', 'WEAK, LARGE'), ('WB', 'DAYLIGHT')]),
         ('C5', 'Recipe 5', 'PRO Neg. Std', [('H', '+0.5'), ('S', '+0.5'), ('GRAIN', 'STRONG, LARGE')]),
         ('C6', 'Recipe 6', 'MONOCHROME', [('WB', 'INCANDESCENT')]),
         ('C7', 'Recipe 7', 'MONOCHROME+Ye FILTER', [('GRAIN', 'OFF')])]
SET_SLOTS = [('C1', 'Recipe 1', 'PROVIA/STANDARD', '#3F6FA8'), ('C2', 'Recipe 2', 'Velvia/VIVID', '#C8553D'),
             ('C3', 'Recipe 3', 'ASTIA/SOFT', '#B85C7A'), ('C4', 'CAFE-ETERNA', 'ETERNA/CINEMA', '#3E8A8A'),
             ('C5', None, None, None), ('C6', None, None, None), ('C7', None, None, None)]
PHOTO_TONES = ['#5B6670', '#7A6A55', '#3E4E5C', '#8C7B6A', '#4C5A4A', '#6B5A66', '#56606B', '#806C58',
               '#44505E', '#6E7A70', '#5A4E48', '#73808A']

ICON = {
    'sync': '<path d="M176 104h48V56M80 152H32v48M200 104a80 80 0 0 0-140-40M56 152a80 80 0 0 0 140 40"/>',
    'more': '<circle cx="64" cy="128" r="10" fill="currentColor"/><circle cx="128" cy="128" r="10" fill="currentColor"/><circle cx="192" cy="128" r="10" fill="currentColor"/>',
    'cloud': '<path d="M80 200h104a56 56 0 1 0-14-110A72 72 0 1 0 80 200Z"/><path d="m100 148 20 20 40-40"/>',
    'user': '<circle cx="128" cy="128" r="96"/><circle cx="128" cy="112" r="32"/><path d="M68 198a72 72 0 0 1 120 0"/>',
    'search': '<circle cx="112" cy="112" r="72"/><path d="m168 168 48 48"/>',
    'folder': '<path d="M32 72a8 8 0 0 1 8-8h56l24 24h96a8 8 0 0 1 8 8v104a8 8 0 0 1-8 8H40a8 8 0 0 1-8-8Z"/>',
    'filter': '<path d="M40 56h176l-68 80v64l-40 16v-80Z"/>',
    'pencil': '<path d="M92 216H48v-44L168 52l44 44ZM136 84l44 44"/>',
    'swap': '<path d="M176 40l40 40-40 40M216 80H48M80 136l-40 40 40 40M40 176h168"/>',
    'camera': '<path d="M208 208H48a16 16 0 0 1-16-16V80a16 16 0 0 1 16-16h32l16-24h64l16 24h32a16 16 0 0 1 16 16v112a16 16 0 0 1-16 16Z"/><circle cx="128" cy="132" r="36"/>',
    'bookmark': '<path d="M192 224l-64-40-64 40V48a8 8 0 0 1 8-8h112a8 8 0 0 1 8 8Z"/>',
    'pin': '<path d="M128 232s72-64 72-128a72 72 0 0 0-144 0c0 64 72 128 72 128Z"/><circle cx="128" cy="104" r="24"/>',
    'down': '<path d="m64 96 64 64 64-64"/>',
    'plus': '<path d="M128 40v176M40 128h176"/>',
}


def icon(name, size=20):
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 256 256" aria-hidden="true" fill="none" '
            f'stroke="currentColor" stroke-width="16" stroke-linecap="round" stroke-linejoin="round">{ICON[name]}</svg>')


def tab_icon(outlines, key, size=22):
    path, _, ascent = outlines[key]
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 1024 1024" aria-hidden="true">'
            f'<path fill="currentColor" transform="translate(0,{ascent}) scale(1,-1)" d="{path}"/></svg>')


CSS = f"""
*{{box-sizing:border-box}}
body{{margin:0;background:{C['recess']};color:{C['text']};font-family:-apple-system,'Noto Sans KR',sans-serif}}
.page{{padding:48px 56px 72px;width:1920px}}
.eyebrow{{font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.18em;color:{C['dim']}}}
h1{{margin:6px 0 10px;font-size:30px;font-weight:700}}
h2{{margin:0 0 6px;font-size:22px;font-weight:700}}
h2 small{{font:700 14px 'Barlow Condensed',sans-serif;letter-spacing:.12em;color:{C['accent']};margin-right:10px}}
.lede{{max-width:900px;font-size:15px;line-height:24px;color:{C['muted']};margin:0 0 40px}}
.lede b,.say b{{color:{C['text']};font-weight:600}}
.sec{{margin:0 0 64px;padding-top:32px;border-top:1px solid {C['divider']}}}
.say{{max-width:980px;font-size:15px;line-height:24px;color:{C['muted']};margin:0 0 20px}}
.row{{display:flex;gap:40px;align-items:flex-start;flex-wrap:wrap}}
.fig{{display:flex;flex-direction:column;gap:10px}}
.tag{{display:flex;align-items:center;gap:8px;font-size:15px;font-weight:600}}
.tag i{{font:700 12px 'Barlow Condensed',sans-serif;font-style:normal;letter-spacing:.12em;padding:3px 8px;border-radius:4px;background:{C['raised']};color:{C['muted']}}}
.tag i.new{{background:{C['tint']};color:{C['accent']}}}
.pts{{margin:0;padding-left:18px;max-width:720px;font-size:14px;line-height:22px;color:{C['muted']}}}
.pts b{{color:{C['text']};font-weight:600}}
.shot{{width:720px;height:450px;border:1px solid {C['line']};border-radius:8px;overflow:hidden;background:{C['bg']}}}
.shot img{{width:720px;height:450px;display:block}}
.scr{{width:1440px;height:900px;transform:scale(.5);transform-origin:0 0;position:relative;background:{C['bg']};overflow:hidden}}
.mark{{width:28px;height:28px;border-radius:50%;background:linear-gradient(#ECE9E4 0 46%,#34373C 46%);position:relative}}
.mark::after{{content:'';position:absolute;left:4px;top:11px;width:6px;height:6px;border-radius:50%;background:{C['accent']}}}
.cbar{{position:absolute;left:0;right:0;top:0;height:44px;display:flex;align-items:center;gap:16px;padding:0 16px;border-bottom:1px solid {C['divider']}}}
.dot{{width:8px;height:8px;border-radius:50%;background:{C['success']}}}
.model{{font:700 15px 'Barlow Condensed',sans-serif;letter-spacing:.04em}}
.one{{position:absolute;left:0;right:0;top:0;height:56px;display:flex;align-items:center;gap:14px;padding:0 16px;border-bottom:1px solid {C['divider']}}}
.one .sep{{width:1px;height:24px;background:{C['line']}}}
.one .ttl{{font-size:20px;font-weight:700}}
.one .sub{{font-size:13px;color:{C['muted']}}}
.one .sp{{flex:1}}
.ibtn{{width:40px;height:40px;display:grid;place-items:center;color:{C['muted']};border-radius:8px}}
.log{{position:absolute;left:0;right:0;bottom:66px;height:30px;display:flex;align-items:center;gap:12px;padding:0 12px;font-size:13px;color:{C['text']};border-top:1px solid {C['divider']};background:{C['bg']}}}
.log span{{font:500 12px 'Barlow Condensed',sans-serif;color:{C['dim']}}}
.nav{{position:absolute;left:0;right:0;bottom:0;height:66px;display:flex;justify-content:center;background:{C['recess']}}}
.nav .t{{width:140px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;font-size:13px;color:{C['muted']};position:relative}}
.nav .t.on{{background:{C['surface']};color:{C['text']};font-weight:700;border-radius:12px 12px 0 0}}
.nav .t::after{{content:'';width:5px;height:5px;border-radius:50%;background:{C['faint']};margin-top:3px}}
.nav .t.on::after{{background:{C['accent']};width:8px;height:8px}}
.frame{{position:absolute;border:1px solid {C['line']};border-radius:12px;background:{C['bg']};overflow:hidden}}
.plate{{border:1px solid {C['line']};border-radius:12px;overflow:hidden;background:{C['surface']}}}
.plate>h4{{margin:0;height:32px;display:flex;align-items:center;padding:0 12px;background:{C['plate']};color:{C['plateText']};font:700 13px 'Barlow Condensed',sans-serif;letter-spacing:.14em}}
.plate>h4 em{{margin-left:auto;font-style:normal}}
.kv{{height:36px;display:flex;align-items:center;padding:0 12px;border-top:1px solid {C['divider']};font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.14em;color:{C['muted']}}}
.kv:first-of-type{{border-top:0}}
.kv b{{margin-left:auto;font:700 17px 'Barlow Condensed',sans-serif;letter-spacing:.02em;color:{C['text']}}}
.cols2{{display:grid;grid-template-columns:1fr 1fr}}
.cols2 .kv:nth-child(2){{border-top:0}}
.cols2 .kv:nth-child(odd){{border-right:1px solid {C['divider']}}}
.scol .r{{height:52px;display:flex;align-items:center;gap:12px;padding:0 12px 0 16px;border-bottom:1px solid {C['divider']}}}
.scol .r .n{{font:600 13px 'Barlow Condensed',sans-serif;color:{C['dim']};width:22px}}
.scol .r .nm{{display:flex;flex-direction:column;font-size:15px}}
.scol .r .nm small{{font-size:12px;color:{C['muted']}}}
.scol .r.on{{background:{C['raised']};box-shadow:inset 3px 0 {C['accent']}}}
.scol .r.empty .nm{{color:{C['faint']}}}
.card{{border:1px solid {C['line']};border-radius:8px;background:{C['surface']};padding:10px 12px 10px 0;display:flex;gap:4px}}
.card.on{{border-color:{C['accent']}}}
.card .no{{width:52px;text-align:center;font:700 22px 'Barlow Condensed',sans-serif;color:{C['dim']};padding-top:2px}}
.card.on .no{{color:{C['accent']}}}
.card .bd{{display:flex;flex-direction:column;gap:2px;min-width:0}}
.card .bd b{{font-size:15px;font-weight:600}}
.card .bd small{{font-size:12px;color:{C['muted']}}}
.chips{{display:flex;gap:6px;margin-top:6px;flex-wrap:wrap}}
.vchip{{height:26px;display:flex;align-items:center;gap:6px;padding:0 8px;border:1px solid {C['strong']};border-radius:4px;font:700 13px 'Barlow Condensed',sans-serif}}
.vchip i{{font-style:normal;font-size:11px;letter-spacing:.1em;color:{C['dim']}}}
.ed-head{{height:48px;display:flex;align-items:center;gap:12px}}
.ed-head .cn{{font:700 30px 'Barlow Condensed',sans-serif;color:{C['accent']};width:40px}}
.ed-head .sel{{flex:1;height:46px;border:1px solid {C['line']};border-radius:8px;display:flex;align-items:center;padding:0 12px;font-size:16px;gap:8px}}
.ed-head .sel small{{margin-left:auto;font-size:13px;color:{C['muted']}}}
.ph{{border-radius:4px}}
.can{{width:44px;height:58px;border-radius:5px;background:#2F2D2B;border:2px solid {C['strong']};position:relative;flex:none}}
.can::before{{content:'';position:absolute;left:-2px;right:-2px;top:-7px;height:5px;border-radius:2px;background:#DCD9D2}}
.can::after{{content:'';position:absolute;left:-2px;right:-2px;bottom:-7px;height:5px;border-radius:2px;background:#DCD9D2}}
.can.on{{border-color:{C['accent']}}}
.can .st{{position:absolute;left:5px;right:5px;bottom:8px;height:7px;display:flex;gap:2px}}
.can .st i{{flex:1;border:1px solid #8F8B85}}
.lst .it{{height:76px;display:flex;align-items:center;gap:16px;padding:0 16px;border-bottom:1px solid {C['divider']}}}
.lst .it.on{{background:{C['raised']};box-shadow:inset 3px 0 {C['accent']}}}
.lst .it b{{font-size:16px}}
.lst .it small{{display:block;font-size:12px;color:{C['muted']};margin-top:2px}}
.side h5{{margin:0 0 10px;font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.16em;color:{C['dim']}}}
.side .blk{{padding:16px;border-bottom:1px solid {C['divider']}}}
.side .ln{{display:flex;justify-content:space-between;font-size:14px;padding:6px 0;color:{C['text']}}}
.side .ln small{{color:{C['muted']}}}
.map{{height:180px;border-radius:8px;background:repeating-linear-gradient(35deg,#1D1C1A 0 18px,#22211E 18px 36px);position:relative}}
.map i{{position:absolute;width:12px;height:12px;border-radius:50%;background:{C['accent']};border:2px solid {C['text']}}}
.btn{{height:40px;display:inline-flex;align-items:center;gap:8px;padding:0 16px;border-radius:999px;font-size:14px}}
.btn.f{{background:{C['plate']};color:{C['plateText']};font-weight:600}}
.btn.o{{border:1px solid {C['strong']}}}
.srch{{height:46px;flex:1;border:1px solid {C['strong']};border-radius:8px;display:flex;align-items:center;gap:12px;padding:0 14px;color:{C['dim']};font-size:15px}}
.seg{{height:40px;display:flex;border:1px solid {C['line']};border-radius:8px;padding:3px;gap:2px;font-size:13px}}
.seg span{{padding:0 14px;display:flex;align-items:center;border-radius:6px;color:{C['muted']}}}
.seg span.on{{background:{C['chip']};color:#fff;font-weight:600}}
.fpanel h6{{margin:0 0 8px;font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.16em;color:{C['dim']}}}
.fpanel .fc{{display:flex;flex-wrap:wrap;gap:6px;margin-bottom:20px}}
.fpanel .fc span{{height:30px;padding:0 10px;border:1px solid {C['line']};border-radius:15px;display:flex;align-items:center;font-size:13px;color:{C['muted']}}}
.fpanel .fc span.on{{border-color:{C['accent']};color:{C['text']}}}
.day{{font-size:14px;font-weight:600;margin:0 0 8px}}
.day small{{color:{C['muted']};font-weight:400;margin-left:6px}}
.grid{{display:grid;gap:4px;margin-bottom:18px}}
.grid i{{aspect-ratio:3/2;border-radius:2px}}
.grid i.on{{outline:3px solid {C['accent']};outline-offset:-3px}}
.navdemo{{width:620px;height:66px;display:flex;justify-content:center;background:{C['recess']};border:1px solid {C['line']};border-radius:8px}}
.navdemo .t{{width:140px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:3px;font-size:13px;color:{C['muted']}}}
.navdemo .t.on{{background:{C['surface']};color:{C['text']};font-weight:700}}
.navdemo .t::after{{content:'';width:5px;height:5px;border-radius:50%;background:{C['faint']};margin-top:2px}}
.navdemo .t.on::after{{background:{C['accent']};width:8px;height:8px}}
.zoom{{display:flex;gap:28px;align-items:center;margin-top:6px}}
.zoom span{{display:flex;flex-direction:column;align-items:center;gap:6px;font-size:12px;color:{C['dim']}}}
.zoom svg{{color:{C['text']}}}
"""


def cam_bar():
    return f'<div class="cbar"><span class="mark"></span><span class="dot"></span><span class="model">X-T5</span></div>'


def bottom(active):
    tabs = ['레시피', '세트', '카메라', '사진']
    log = '<div class="log"><span>07:01</span><i class="dot"></i>사용자 설정 읽기: 7ms, 왕복 182회</div>'
    nav = '<div class="nav">' + ''.join(
        f'<div class="t{" on" if i == active else ""}">{t}</div>' for i, t in enumerate(tabs)) + '</div>'
    return log + nav


def slot_column(selected='C1', rows=None, width=300, top=0, height=656):
    rows = rows or [(n, nm, f) for n, nm, f, _ in SLOTS]
    body = ''
    for n, nm, f in rows:
        cls = ' on' if n == selected else (' empty' if nm is None else '')
        name = nm or '비워 둠'
        sub = f'<small>{f}</small>' if f else ''
        body += f'<div class="r{cls}"><span class="n">{n}</span><span class="nm">{name}{sub}</span></div>'
    return f'<div class="scol" style="width:{width}px;border-right:1px solid {C["divider"]};height:{height}px">{body}</div>'


def value_plates(width, film_cols=2):
    film = [('FILM SIMULATION', 'PROVIA/STANDARD'), ('COLOR CHROME EFFECT', 'OFF'), ('DYNAMIC RANGE', '—'),
            ('COLOR CHROME FX BLUE', 'OFF'), ('GRAIN EFFECT', 'OFF'), ('SMOOTH SKIN EFFECT', 'OFF')]
    if film_cols == 1:
        film = [film[0], film[2], film[4], film[1], film[3], film[5]]
    tone = ['HIGHLIGHT', 'SHADOW', 'COLOR', 'SHARPNESS', 'HIGH ISO NR', 'CLARITY']
    kv = lambda k, v: f'<div class="kv">{k}<b>{v}</b></div>'
    film_html = ''.join(kv(k, v) for k, v in film)
    film_body = f'<div class="cols2">{film_html}</div>' if film_cols == 2 else film_html
    tone_html = ''.join(kv(k, '—') for k in tone)
    wb_html = kv('MODE', '—') + kv('WB SHIFT', 'R +1  B +1')
    return (f'<div style="width:{width}px;display:flex;flex-direction:column;gap:14px">'
            f'<div class="plate"><h4>FILM</h4>{film_body}</div>'
            f'<div style="display:flex;gap:14px"><div class="plate" style="flex:1"><h4>TONE</h4>{tone_html}</div>'
            f'<div class="plate" style="flex:1"><h4>WHITE BALANCE</h4>{wb_html}</div></div></div>')


def photo_tiles(n, cols, size_note=''):
    tiles = ''.join(f'<i style="background:linear-gradient(160deg,{PHOTO_TONES[i % 12]},{PHOTO_TONES[(i + 5) % 12]})"></i>'
                    for i in range(n))
    return f'<div class="grid" style="grid-template-columns:repeat({cols},1fr)">{tiles}</div>'


def shot(name):
    return f'<div class="shot"><img src="wide/{CAPTURES[name]}" alt=""></div>'


def mock(inner):
    return f'<div class="shot"><div class="scr">{inner}</div></div>'


def fig(tag, title, body, points):
    pts = ''.join(f'<li>{p}</li>' for p in points)
    cls = 'new' if tag != '지금' else ''
    return (f'<div class="fig"><div class="tag"><i class="{cls}">{tag}</i>{title}</div>{body}'
            f'<ul class="pts">{pts}</ul></div>')


# ---- A1-1: one header row ----

def a1_header():
    head = (f'<div class="one"><span class="mark"></span><span class="dot"></span><span class="model">X-T5</span>'
            f'<span class="sep"></span><span class="ttl">카메라</span><span class="sub">X-T5 · 사용자 설정 C1–C7</span>'
            f'<span class="sp"></span><span class="ibtn">{icon("sync")}</span><span class="ibtn">{icon("more")}</span>'
            f'<span class="sep"></span><span class="ibtn">{icon("cloud")}</span><span class="ibtn">{icon("user")}</span></div>')
    body = (f'<div class="frame" style="left:16px;right:16px;top:72px;bottom:112px;display:flex">'
            f'{slot_column(height=716)}<div style="flex:1;padding:12px 14px;display:flex;flex-direction:column;gap:14px">'
            f'<div class="ed-head"><span class="cn">C1</span><span class="sel">Recipe 1<small>PROVIA/STANDARD</small>'
            f'{icon("down", 16)}</span><span class="ibtn">{icon("bookmark")}</span></div>{value_plates(1060)}</div></div>')
    return mock(head + body + bottom(2))


# ---- A1-2: sets ----

def small_can(colors, on=False):
    stripes = ''.join(f'<i style="background:{c}"></i>' if c else '<i></i>' for c in colors)
    return f'<span class="can{" on" if on else ""}"><span class="st">{stripes}</span></span>'


def set_cards_2col():
    def card(n, nm, f, col):
        if nm is None:
            return (f'<div class="card" style="height:64px;border-style:dashed"><span class="no">{n}</span>'
                    f'<span class="bd"><small style="padding-top:8px">비워 둠</small></span></div>')
        return (f'<div class="card" style="height:64px"><span class="no">{n}</span><span class="bd"><b>'
                f'<i style="display:inline-block;width:8px;height:8px;border-radius:50%;background:{col};margin-right:6px"></i>{nm}</b>'
                f'<small>{f}</small></span></div>')
    left = ''.join(card(*s) for s in SET_SLOTS[:4])
    right = ''.join(card(*s) for s in SET_SLOTS[4:])
    return (f'<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">'
            f'<div style="display:flex;flex-direction:column;gap:10px">{left}</div>'
            f'<div style="display:flex;flex-direction:column;gap:10px">{right}</div></div>')


def side_panel(width):
    return (f'<div class="side" style="width:{width}px;border-left:1px solid {C["divider"]}">'
            f'<div class="blk"><h5>카메라와 비교</h5><div class="ln">바뀌는 슬롯<small>C2 · C3 · C4</small></div>'
            f'<div class="ln">그대로<small>C1 · C5–C7</small></div></div>'
            f'<div class="blk"><h5>저장 기록</h5><div class="ln">12월 2일 19:40<small>서울 · 노량진</small></div>'
            f'<div class="ln">11월 28일 21:05<small>도쿄 · 시부야</small></div><div class="ln">11월 27일 18:12<small>위치 없음</small></div></div>'
            f'<div class="blk"><h5>지도</h5><div class="map"><i style="left:40%;top:40%"></i><i style="left:70%;top:62%"></i></div></div></div>')


def a1_sets_list():
    sets = [('도쿄 밤 산책', '4/7 · 12월 2일 저장', ['#3F6FA8', '#C8553D', '#B85C7A', '#3E8A8A', None, None, None], True),
            ('카페 투어', '2/7', ['#3E8A8A', '#C8553D', None, None, None, None, None], False),
            ('여름 휴가 제주', '5/7', ['#C8553D', '#D98A3A', '#3F6FA8', '#3E8A8A', '#B85C7A', None, None], False)]
    lst = ''.join(f'<div class="it{" on" if on else ""}">{small_can(cols, on)}<span><b>{nm}</b><small>{sub}</small></span></div>'
                  for nm, sub, cols, on in sets)
    actions = (f'<div style="display:flex;gap:8px;align-items:center;margin-top:16px"><span class="ibtn">{icon("pencil")}</span>'
               f'<span class="ibtn">{icon("swap")}</span><span style="flex:1"></span>'
               f'<span class="btn f">{icon("camera", 16)}카메라에 저장</span></div>')
    middle = (f'<div style="flex:1;padding:20px 24px;display:flex;flex-direction:column;gap:16px">'
              f'<div style="font-size:22px;font-weight:700">도쿄 밤 산책</div>{set_cards_2col()}'
              f'<div class="plate"><h4>PHOTOS<em>14장</em></h4><div style="padding:10px">{photo_tiles(7, 7)}</div></div>{actions}</div>')
    inner = (cam_bar() + f'<div style="position:absolute;left:16px;top:60px;font-size:22px;font-weight:700">세트 <span style="color:{C["dim"]};font-size:16px">3</span></div>'
             f'<div class="frame" style="left:16px;right:16px;top:104px;bottom:112px;display:flex">'
             f'<div class="lst" style="width:320px;border-right:1px solid {C["divider"]}">{lst}</div>{middle}{side_panel(340)}</div>'
             + bottom(1))
    return mock(inner)


def a1_sets_shelf():
    cans = (f'<div style="position:absolute;left:32px;top:110px;display:flex;gap:56px;align-items:flex-end">'
            f'<span style="display:flex;flex-direction:column;align-items:center;gap:16px">{small_can(["#3F6FA8", "#C8553D", "#B85C7A", "#3E8A8A", None, None, None], True)}<b style="font-size:15px">도쿄 밤 산책</b></span>'
            f'<span style="display:flex;flex-direction:column;align-items:center;gap:16px;opacity:.5">{small_can(["#3E8A8A", "#C8553D", None, None, None, None, None])}<span style="font-size:15px">카페 투어</span></span>'
            f'<span style="display:flex;flex-direction:column;align-items:center;gap:16px;opacity:.5">{small_can(["#C8553D", "#D98A3A", "#3F6FA8", "#3E8A8A", "#B85C7A", None, None])}<span style="font-size:15px">여름 휴가 제주</span></span></div>')
    rows = ''
    for n, nm, f, col in SET_SLOTS:
        if nm:
            rows += (f'<div style="height:44px;display:flex;align-items:center;gap:14px;border-bottom:1px solid {C["divider"]};padding:0 12px">'
                     f'<span style="font:600 13px Barlow Condensed;color:{C["dim"]};width:22px">{n}</span><b style="font-size:15px;font-weight:500">{nm}</b>'
                     f'<small style="margin-left:auto;color:{C["muted"]};font-size:13px">{f}</small></div>')
        else:
            rows += (f'<div style="height:44px;display:flex;align-items:center;gap:14px;border-bottom:1px solid {C["divider"]};padding:0 12px;color:{C["faint"]}">'
                     f'<span style="font:600 13px Barlow Condensed;width:22px">{n}</span>비워 둠</div>')
    card = (f'<div style="position:absolute;left:16px;right:16px;top:240px;bottom:112px;border:1px solid {C["line"]};border-radius:12px;overflow:hidden;display:flex;flex-direction:column">'
            f'<div style="height:60px;background:{C["plate"]};color:{C["plateText"]};display:flex;align-items:center;padding:0 16px;font-size:18px;font-weight:600">도쿄 밤 산책</div>'
            f'<div style="flex:1;display:flex"><div style="flex:1;padding:8px 12px">{rows}'
            f'<div style="display:flex;gap:8px;align-items:center;margin-top:14px"><span style="flex:1"></span><span class="ibtn">{icon("pencil")}</span>'
            f'<span class="ibtn">{icon("swap")}</span><span class="btn f">{icon("camera", 16)}카메라에 저장</span></div></div>{side_panel(340)}</div></div>')
    return mock(cam_bar() + f'<div style="position:absolute;left:16px;top:60px;font-size:22px;font-weight:700">세트 <span style="color:{C["dim"]};font-size:16px">3</span></div>' + cans + card + bottom(1))


# ---- A1-4: photos ----

def photo_header():
    return (f'<div style="position:absolute;left:16px;right:16px;top:60px;display:flex;align-items:center;gap:14px">'
            f'<span style="font-size:22px;font-weight:700">사진</span><span class="srch">{icon("search", 18)}장소, 레시피, 필름 이름</span>'
            f'<span class="seg"><span class="on">목록</span><span>지도</span><span>기록</span></span>'
            f'<span class="ibtn">{icon("folder")}</span></div>')


def filters(width):
    return (f'<div class="fpanel" style="width:{width}px;padding:12px 16px">'
            f'<h6>기간</h6><div class="fc"><span class="on">전체</span><span>이번 달</span><span>1년 전</span></div>'
            f'<h6>나라</h6><div class="fc"><span>한국</span><span>일본</span></div>'
            f'<h6>필름</h6><div class="fc"><span>CLASSIC CHROME</span><span class="on">ETERNA</span><span>ACROS</span><span>Velvia</span></div>'
            f'<h6>레시피</h6><div class="fc"><span>도쿄 밤</span><span>CAFE-ETERNA</span></div></div>')


def photo_list(cols, sel=None):
    days = [('12월 2일', '서울 · 노량진', 12), ('11월 28일', '도쿄 · 시부야', 12)]
    out = '<div style="padding:12px 16px">'
    i0 = 0
    for d, place, n in days:
        tiles = ''
        for i in range(n):
            k = i0 + i
            on = ' class="on"' if sel == k else ''
            tiles += f'<i{on} style="background:linear-gradient(160deg,{PHOTO_TONES[k % 12]},{PHOTO_TONES[(k + 5) % 12]})"></i>'
        out += (f'<div class="day">{d}<small>{place} · {n}장</small></div>'
                f'<div class="grid" style="grid-template-columns:repeat({cols},1fr)">{tiles}</div>')
        i0 += n
    return out + '</div>'


def a1_photos_now():
    inner = (cam_bar() + photo_header()
             + f'<div style="position:absolute;left:0;right:0;top:122px;bottom:96px;display:flex">{filters(300)}'
               f'<div style="flex:1;overflow:hidden"><div style="padding:4px 16px 0;font-size:13px;color:{C["muted"]}">24장</div>{photo_list(6)}</div></div>'
             + bottom(3))
    return mock(inner)


def a1_photos_new():
    detail = (f'<div style="width:360px;border-left:1px solid {C["divider"]};padding:16px;display:flex;flex-direction:column;gap:12px">'
              f'<div class="ph" style="height:220px;background:linear-gradient(160deg,{PHOTO_TONES[3]},{PHOTO_TONES[8]})"></div>'
              f'<div style="font-size:15px;font-weight:600">DSCF0319.JPG</div>'
              f'<div style="font-size:13px;color:{C["muted"]};line-height:20px">ETERNA/CINEMA · DR200 · H −1 · S +1 · WB AUTO R+2 B−3</div>'
              f'<div style="display:flex;align-items:center;gap:6px;font-size:13px;color:{C["text"]}">{icon("pin", 16)}서울 · 노량진</div>'
              f'<div style="font-size:13px;color:{C["muted"]}">레시피 도쿄 밤</div>'
              f'<div style="margin-top:auto;display:flex;gap:8px"><span class="btn o">크게 보기</span><span class="btn f">C1–C7에 넣기</span></div></div>')
    inner = (cam_bar() + photo_header()
             + f'<div style="position:absolute;left:0;right:0;top:122px;bottom:96px;display:flex">{filters(260)}'
               f'<div style="flex:1;overflow:hidden"><div style="padding:4px 16px 0;font-size:13px;color:{C["muted"]}">24장</div>{photo_list(5, sel=3)}</div>{detail}</div>'
             + bottom(3))
    return mock(inner)


# ---- A2: set edit plates ----

def a2_new():
    head = (f'<div style="position:absolute;left:16px;top:14px;display:flex;align-items:center;gap:14px">'
            f'<span class="ibtn" style="border:1px solid {C["line"]}">←</span><span style="font-size:22px;font-weight:700">도쿄 밤 산책</span></div>')
    rows = [(n, nm, f) for n, nm, f, _ in SET_SLOTS]
    photos = (f'<div class="plate" style="flex:1"><h4>PHOTOS<em>6장</em></h4><div style="padding:12px">'
              f'<div class="ph" style="height:330px;background:linear-gradient(160deg,{PHOTO_TONES[0]},{PHOTO_TONES[6]})"></div>'
              f'<div style="margin-top:10px">{photo_tiles(5, 5)}</div></div></div>')
    editor = (f'<div style="flex:1;padding:12px 14px;display:flex;flex-direction:column;gap:14px">'
              f'<div class="ed-head"><span class="cn">C1</span><span class="sel">Recipe 1<small>PROVIA/STANDARD</small>{icon("down", 16)}</span></div>'
              f'<div style="display:flex;gap:14px;align-items:flex-start">{value_plates(520, film_cols=1)}{photos}</div></div>')
    inner = head + (f'<div class="frame" style="left:16px;right:16px;top:72px;bottom:16px;display:flex">'
                    f'{slot_column(rows=rows, height=812)}{editor}</div>')
    return mock(inner)


# ---- A3: camera cards ----

def a3_new():
    title = (f'<div style="position:absolute;left:16px;top:60px"><div style="font-size:22px;font-weight:700">카메라</div>'
             f'<div style="font-size:13px;color:{C["muted"]};margin-top:4px">X-T5 · 사용자 설정 C1–C7</div></div>'
             f'<div style="position:absolute;right:16px;top:62px;display:flex"><span class="ibtn">{icon("sync")}</span><span class="ibtn">{icon("more")}</span></div>')
    cards = ''
    for i, (n, nm, f, ch) in enumerate(SLOTS):
        chips = ''.join(f'<span class="vchip"><i>{k}</i>{v}</span>' for k, v in ch)
        cards += (f'<div class="card{" on" if i == 0 else ""}" style="height:82px"><span class="no">{n}</span>'
                  f'<span class="bd"><b>{nm}</b><small>{f}</small><span class="chips" style="margin-top:4px">{chips}</span></span></div>')
    column = f'<div style="width:380px;padding:12px;display:flex;flex-direction:column;gap:8px;border-right:1px solid {C["divider"]}">{cards}</div>'
    editor = (f'<div style="flex:1;padding:12px 14px;display:flex;flex-direction:column;gap:14px">'
              f'<div class="ed-head"><span class="cn">C1</span><span class="sel">Recipe 1<small>PROVIA/STANDARD</small>'
              f'{icon("down", 16)}</span><span class="ibtn">{icon("bookmark")}</span></div>{value_plates(980)}</div>')
    inner = cam_bar() + title + f'<div class="frame" style="left:16px;right:16px;top:131px;bottom:112px;display:flex">{column}{editor}</div>' + bottom(2)
    return mock(inner)


# ---- A4: tab icons ----

def a4(outlines, fill_selected):
    tabs = [('film', '레시피'), ('stack', '세트'), ('camera', '카메라'), ('images', '사진')]
    out = '<div class="navdemo">'
    for i, (k, t) in enumerate(tabs):
        on = i == 1
        style = 'fill' if (on and fill_selected) else 'reg'
        out += f'<div class="t{" on" if on else ""}">{tab_icon(outlines, f"{k}_{style}")}{t}</div>'
    out += '</div>'
    return out


def a4_zoom(outlines):
    tabs = [('film', '레시피'), ('stack', '세트'), ('camera', '카메라'), ('images', '사진')]
    return '<div class="zoom">' + ''.join(
        f'<span>{tab_icon(outlines, k + "_reg", 40)}{tab_icon(outlines, k + "_fill", 40)}{t}</span>' for k, t in tabs) + '</div>'


def build(outlines):
    a1 = f'''<section class="sec">
  <h2><small>A1</small>맥에서 창을 넓게 열었을 때의 배치</h2>
  <p class="say">창을 넓게 열면 내용 없이 바탕만 보이는 곳이 많습니다. 레시피와 세트 편집은 이미 정했고, 남은 것은 아래 넷입니다.
  넷은 따로 고르셔도 됩니다. <b>카메라 화면은 A3 와 같은 안</b>이라 A3 에서 봅니다.</p>
  <h3 style="font-size:17px;margin:28px 0 12px">① 위쪽 두 줄을 한 줄로</h3>
  <div class="row">
    {fig('지금', '카메라 상태 줄 + 화면 제목 줄', shot('camera'), ['맨 위 줄에는 앱 마크와 카메라 이름만 있고, 그 아래 줄에 화면 제목과 단추가 따로 있습니다.', '두 줄이 합쳐 약 130px 를 씁니다.'])}
    {fig('안', '두 줄을 높이 56 한 줄로', a1_header(), ['카메라 이름 옆에 화면 제목과 부제, 오른쪽 끝에 화면 단추(다시 읽기·⋯)와 동기화·계정 아이콘이 함께 놓입니다.', '본문이 약 60px 길어집니다. 모든 탭에 같이 적용됩니다.', '휴대폰은 지금처럼 두 줄로 둡니다.', '안 그림의 편집 칸은 줄여 그렸습니다(배치만 보세요).'])}
  </div>
  <h3 style="font-size:17px;margin:40px 0 12px">② 세트 화면</h3>
  <p class="say">세트 화면은 처음 안을 그린 뒤 필름 통 선반 모양으로 바뀌었습니다. 그래서 선반을 버리는 안과 살리는 안을 함께 그렸습니다.
  둘 다 오른쪽에 <b>곁 칸(카메라와 비교, 저장 기록, 지도)</b>을 더하는 것이 핵심입니다.</p>
  <div class="row">
    {fig('지금', '선반 + 아래로 펼친 카드', shot('sets'), ['고른 통 아래로 카드가 펼쳐지고 C1–C7 이 두 줄로 보입니다.', '카메라와 견주거나 저장 기록을 보려면 다른 화면으로 가야 합니다.'])}
    {fig('안 ㄱ', '목록 칸 + 슬롯 카드 + 곁 칸', a1_sets_list(), ['왼쪽 320 에 작은 통과 이름이 세로 목록으로 섭니다. 세트가 많아도 스크롤만 하면 됩니다.', '가운데에 고른 세트의 C1–C7 카드 두 줄과 사진, 오른쪽 340 에 곁 칸.', '선반 모양은 사라집니다.'])}
    {fig('안 ㄴ', '선반은 그대로, 펼친 카드 안에 곁 칸', a1_sets_shelf(), ['지금 선반과 펼치는 움직임은 그대로 둡니다.', '펼친 카드의 오른쪽 340 에 곁 칸이 들어갑니다.', '세트가 많으면 선반이 옆으로 길어지는 것은 지금과 같습니다.'])}
  </div>
  <h3 style="font-size:17px;margin:40px 0 12px">③ 사진 화면</h3>
  <p class="say">지금 앱은 사진 폴더가 없으면 빈 화면이라, 사진이 있을 때의 지금 모습을 코드대로 그렸습니다(거르기 칸 300, 격자 6칸).</p>
  <div class="row">
    {fig('지금', '거르기 + 격자, 누르면 상세 화면으로 넘어감', a1_photos_now(), ['사진을 누르면 상세 화면이 새로 열려 격자가 가려집니다.', '여러 장을 번갈아 볼 때 들어갔다 나오기를 되풀이합니다.'])}
    {fig('안', '거르기 260 + 격자 + 고른 사진 360', a1_photos_new(), ['사진을 누르면 오른쪽 칸에 큰 사진·값·장소가 바로 보이고 격자는 그대로 남습니다.', '격자는 6칸에서 5칸으로 줄어듭니다.', '크게 보려면 [크게 보기]로 지금의 상세 화면을 엽니다.'])}
  </div>
</section>'''
    a2 = f'''<section class="sec">
  <h2><small>A2</small>세트 편집 화면의 값 판 폭</h2>
  <p class="say">세트 편집(가져오기 화면도 같은 부품)의 FILM·TONE·WHITE BALANCE 판이 칸 폭을 꽉 채웁니다.
  값은 짧은데 판이 넓어 <b>이름과 값 사이가 멀고</b>, 사진 판은 맨 아래로 밀려 작게 보입니다.</p>
  <div class="row">
    {fig('지금', '판이 칸 폭을 다 씀, 사진 판은 맨 아래', shot('setEdit'), ['FILM 은 두 단, TONE·WHITE BALANCE 는 반씩 나눠 칸 끝까지 늘어납니다.', 'PHOTOS 판은 값 판 아래에 한 줄로 붙습니다.'])}
    {fig('안', '판은 520 으로 고정, 남는 폭은 사진 판', a2_new(), ['값 판 묶음을 폭 520 으로 고정해 이름과 값이 가까워집니다(FILM 은 한 단).', '오른쪽 남는 폭에 PHOTOS 판이 서서 큰 사진과 작은 사진 줄이 보입니다.', '창이 좁으면(1200 아래) 지금처럼 위아래로 쌓습니다.'])}
  </div>
</section>'''
    a3 = f'''<section class="sec">
  <h2><small>A3</small>맥 카메라 탭 왼쪽의 C1–C7</h2>
  <p class="say">휴대폰 카메라 탭은 C1–C7 을 카드로 보여 주고, 카드마다 그레인·WB 같은 주요 값이 작은 칩으로 붙습니다.
  맥의 넓은 창은 아직 한 줄짜리 목록입니다. 카드로 바꾸면 <b>휴대폰과 같은 화면</b>이 되고, 슬롯을 고르기 전에 값을 미리 볼 수 있습니다.</p>
  <div class="row">
    {fig('지금', '한 줄 목록(폭 300)', shot('camera'), ['슬롯마다 이름과 필름만 보입니다.', '세트 편집·비교 화면과 같은 부품입니다.'])}
    {fig('안', '휴대폰과 같은 슬롯 카드(폭 380)', a3_new(), ['카드에 이름·필름과 값 칩이 붙고, 고른 카드는 빨간 테두리입니다.', '칸이 80px 넓어지는 만큼 편집 칸이 좁아집니다.', '1440×900 에서 C1–C7 일곱 장이 스크롤 없이 들어갑니다.'])}
  </div>
</section>'''
    a4s = f'''<section class="sec">
  <h2><small>A4</small>아래 탭에서 고른 아이콘의 모양</h2>
  <p class="say">지금은 네 탭 모두 선 아이콘이고, 고른 탭은 바탕·굵은 글자·빨간 점으로 구분합니다.
  안은 <b>고른 탭의 아이콘만 속을 채운 모양</b>으로 바꿉니다. 채운 아이콘 글꼴(Phosphor Fill)을 앱에 더해야 합니다. 아래는 세트 탭을 고른 모습이며 실제 크기입니다.</p>
  <div class="row">
    {fig('지금', '선 아이콘', a4(outlines, False), ['고른 탭도 선 아이콘 그대로입니다.'])}
    {fig('안', '고른 탭만 채운 아이콘', a4(outlines, True), ['고른 탭이 한눈에 더 잘 띕니다.', '채운 아이콘 글꼴 파일이 하나 늘어납니다.'])}
  </div>
  <p class="say" style="margin-top:24px">네 아이콘을 크게 본 모습(위 선, 아래 채움)</p>
  {a4_zoom(outlines)}
</section>'''
    page = f'''<div class="page">
  <div class="eyebrow">DECISIONS · A · LAYOUT</div>
  <h1>정할 것 A · 화면 배치 (2026-12-03)</h1>
  <p class="lede">각 항목마다 <b>지금 앱</b>과 <b>바꾸는 안</b>을 나란히 놓았습니다. 지금 앱은 1440×900 창을 실제로 찍은 것이고, 안은 같은 크기로 그려 절반으로 줄였습니다.
  사진 자리는 색 띠로 대신했습니다. 고르시면 <code>docs/decisions.md</code> 에서 지우고 앱에 넣습니다.</p>
  {a1}{a2}{a3}{a4s}
</div>'''
    return f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>화면 배치 정할 것</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&amp;display=swap" rel="stylesheet">
<style>{CSS}</style>
</helmet>
{page}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":5120}}}}'>
class Component extends DCLogic {{
  renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
'''


if __name__ == '__main__':
    canvas, captures, icons = sys.argv[1:4]
    outlines = json.load(open(icons))
    os.makedirs(os.path.join(canvas, 'wide'), exist_ok=True)
    for name in CAPTURES.values():
        shutil.copy(os.path.join(captures, name), os.path.join(canvas, 'wide', name))
    html = build(outlines)
    with open(os.path.join(canvas, 'WideChoices.dc.html'), 'w') as f:
        f.write(html)
    print('ok', len(html))
