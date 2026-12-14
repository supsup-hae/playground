"""Builds the UI/UX next-step proposals N1-N6 (2026-12-14) as two boards.

  UxWide    N1 set compare in a wide window, N2 empty photo plate,
            N3 import before anything is read
  UxDetail  N4 values the camera did not give, N5 recipe list tile with
            no photo, N6 the "—" on a set card with no save record

"Now" is a real capture of the app (test/capture, 1440x900 and 412x900),
copied or cut next to the boards as ux/*.png. Proposals are drawn at the
same size (wide screens shown at half size). Only token colours and sizes.
Shares the drawing helpers of wide_choices.py.

With --index, also adds the page "uxnext", the two boards and the title
note to <canvas dir>/canvas.json, keeping every other key, and opens the
canvas on that page.

Usage:
    python3 tools/ux_next.py <canvas dir> <capture dir> [--index]
"""
import json
import os
import sys

from PIL import Image

from wide_choices import C, CSS, SET_SLOTS, bottom, icon, mock

# (file in ux/, capture, crop box or None)
SHOTS = {
    'compare': ('app-1-1440x900-c.png', None),
    'recipe': ('app-0-1440x900.png', None),
    'import': ('app-0-1440x900-b.png', None),
    'tone': ('app-2-1440x900.png', (400, 440, 1120, 760)),
    'list': ('app-0-412x900.png', (0, 150, 412, 400)),
    'setcard': ('app-1-412x900.png', (0, 410, 412, 660)),
}
COLORS = {n: c for n, _, _, c in SET_SLOTS if c}

MORE_CSS = f"""
.shot.crop{{width:auto;height:auto}}
.shot.crop img{{width:auto;height:auto}}
.box{{border:1px solid {C['line']};border-radius:8px;overflow:hidden;background:{C['bg']};position:relative}}
.tag i.rec{{background:{C['tint']};color:{C['accent']}}}
h3{{font-size:17px;margin:28px 0 12px}}
.none{{width:56px;height:56px;border-radius:12px;border:1px solid {C['line']};background:{C['surface']};display:grid;place-items:center;position:relative;color:{C['muted']}}}
.none::after{{content:'';position:absolute;width:44px;height:2px;background:{C['accent']};transform:rotate(-45deg);border-radius:1px}}
.empty{{display:flex;flex-direction:column;align-items:center;gap:12px;font-size:15px;font-weight:600}}
.shutter{{display:flex;flex-direction:column;align-items:center;gap:8px;font-size:13px;font-weight:600}}
.shutter i{{width:48px;height:48px;border-radius:50%;background:{C['accent']};box-shadow:0 0 0 3px {C['bg']},0 0 0 5px {C['text']}}}
.cmp .r{{height:36px;display:flex;align-items:center;gap:16px;padding:0 12px;border-bottom:1px solid {C['divider']};font-size:13px;color:{C['dim']}}}
.cmp .r .n{{font:600 12px 'Barlow Condensed',sans-serif;width:22px}}
.cmp .r .a{{flex:1}}
.cmp .r .b{{flex:1;color:{C['muted']}}}
.cmp .r.ch{{background:{C['plate']};color:{C['plateMuted']}}}
.cmp .r.ch .b{{color:{C['plateText']};font-weight:600}}
.cmp .r.ch .b::before{{content:'→ ';color:{C['accent']}}}
.cmp .sum{{height:40px;display:flex;align-items:center;padding:0 12px;font-size:13px;color:{C['text']}}}
.hd{{position:absolute;left:16px;top:14px;display:flex;align-items:center;gap:14px}}
.hd .ibtn{{border:1px solid {C['line']}}}
.hd b{{font-size:22px}}
.slog{{position:absolute;left:0;right:0;bottom:0;height:30px;display:flex;align-items:center;gap:12px;padding:0 12px;font-size:13px;border-top:1px solid {C['divider']}}}
.slog span{{font:500 12px 'Barlow Condensed',sans-serif;color:{C['dim']}}}
.lrow{{height:52px;display:flex;align-items:center;gap:12px;padding:0 12px;border-bottom:1px solid {C['divider']}}}
.lrow .tl{{width:40px;height:28px;border-radius:4px;flex:none;position:relative;overflow:hidden}}
.lrow .tl.film::before,.lrow .tl.film::after{{content:'';position:absolute;left:3px;right:3px;height:3px;
  background:repeating-linear-gradient(90deg,rgba(11,10,9,.55) 0 3px,transparent 3px 6px)}}
.lrow .tl.film::before{{top:2px}}.lrow .tl.film::after{{bottom:2px}}
.lrow .nm{{flex:1;font-size:15px;font-weight:600}}
.lrow .nm small{{display:block;font-size:12px;font-weight:400;color:{C['muted']}}}
.lrow .cn{{font:700 14px 'Barlow Condensed',sans-serif;color:{C['accent']}}}
.dial{{width:150px;height:150px;border-radius:50%;background:radial-gradient(circle,#F1EFEA 0 12%,#BDB9B2 13% 16%,#E6E3DD 17% 60%,#CFCBC4 61% 88%,#8F8B85 89%);
  box-shadow:inset 0 0 0 6px #DCD9D2}}
.wbl{{border:1px solid {C['line']};border-radius:8px;padding:6px 0}}
.wbl div{{height:32px;display:flex;align-items:center;padding:0 14px;font:600 13px 'Barlow Condensed',sans-serif;letter-spacing:.06em;color:{C['muted']}}}
.wbl div.unk{{margin:0 6px 4px;border:1px dashed {C['accent']};border-radius:6px;background:{C['tint']};color:{C['text']};gap:8px;font-family:inherit;letter-spacing:0;font-size:13px}}
.wbl div.unk em{{margin-left:auto;font:500 12px 'Barlow Condensed',sans-serif;font-style:normal;color:{C['dim']}}}
.band{{height:44px;display:flex;align-items:center;gap:10px;padding:0 12px;border:1px solid {C['strong']};border-radius:8px;background:{C['surface']};font-size:13px}}
.band b{{font-weight:600}}
.band small{{color:{C['muted']};font-size:13px}}
.sbtn{{height:32px;display:inline-flex;align-items:center;padding:0 12px;border:1px solid {C['strong']};border-radius:999px;font-size:13px;color:{C['text']}}}
.card6{{width:412px;border:1px solid {C['line']};border-radius:12px;background:{C['surface']}}}
.card6 .acts{{height:68px;display:flex;align-items:center;gap:8px;padding:0 12px;border-top:1px solid {C['divider']}}}
.card6 .acts .sp{{flex:1}}
.card6 .acts .btn{{height:44px}}
.card6 .acts small{{font-size:13px;color:{C['muted']}}}
"""

SYNC = '<span class="ibtn">' + icon('sync') + '</span>'


def shot(key):
    return f'<div class="shot"><img src="ux/{key}.png" alt=""></div>'


def crop(key):
    return f'<div class="shot crop"><img src="ux/{key}.png" alt=""></div>'


def fig(tag, title, body, points, rec=False):
    pts = ''.join(f'<li>{p}</li>' for p in points)
    if tag == '지금':
        t = '<i>지금</i>'
    elif rec:
        t = f'<i class="rec">{tag} · 권장</i>'
    else:
        t = f'<i class="new">{tag}</i>'
    return f'<div class="fig"><div class="tag">{t}{title}</div>{body}<ul class="pts">{pts}</ul></div>'


def section(key, title, say, figs):
    return (f'<section class="sec"><h2><small>{key}</small>{title}</h2><p class="say">{say}</p>'
            f'<div class="row">{"".join(figs)}</div></section>')


def none_icon(name):
    return f'<span class="none">{icon(name, 26)}</span>'


# ---- N1: set compare in a wide window ----

COMPARE = [('C1', 'Recipe 1', '같음', False), ('C2', 'Recipe 2', '같음', False), ('C3', 'Recipe 3', '같음', False),
           ('C4', 'Recipe 4', 'CAFE-ETERNA', True), ('C5', 'Recipe 5', '카메라 그대로', False),
           ('C6', 'Recipe 6', '카메라 그대로', False), ('C7', 'Recipe 7', '카메라 그대로', False)]


def compare_table(width):
    rows = ''.join(f'<div class="r{" ch" if ch else ""}"><span class="n">{n}</span><span class="a">{a}</span>'
                   f'<span class="b">{"" if ch else "= "}{b}</span></div>' for n, a, b, ch in COMPARE)
    return (f'<div class="cmp plate" style="width:{width}px">{rows}'
            f'<div class="sum">바뀌는 슬롯 1개 · C4</div></div>')


def head(title):
    return (f'<div class="hd"><span class="ibtn">←</span><b>{title}</b></div>'
            f'<div class="slog"><span>05:14</span><i class="dot"></i>사용자 설정 읽기: 5ms, 왕복 182회</div>')


def n1_center():
    body = (f'<div style="position:absolute;left:0;right:0;top:96px;display:flex;flex-direction:column;align-items:center;gap:36px">'
            f'{compare_table(720)}<span class="shutter"><i></i>카메라에 저장</span></div>')
    return mock(head('도쿄 밤 산책') + body)


def n1_aside():
    side = (f'<div class="side" style="position:absolute;right:16px;top:72px;bottom:46px;width:340px;'
            f'border:1px solid {C["line"]};border-radius:12px;display:flex;flex-direction:column">'
            f'<div class="blk"><h5>저장 기록</h5><div class="ln">12월 2일 19:40<small>서울 · 노량진</small></div>'
            f'<div class="ln">11월 28일 21:05<small>도쿄 · 시부야</small></div></div>'
            f'<div class="blk"><h5>지도</h5><div class="map"><i style="left:40%;top:40%"></i><i style="left:70%;top:62%"></i></div></div>'
            f'<div style="margin-top:auto;padding:24px;display:flex;justify-content:center"><span class="shutter"><i></i>카메라에 저장</span></div></div>')
    body = f'<div style="position:absolute;left:16px;top:72px">{compare_table(1020)}</div>'
    return mock(head('도쿄 밤 산책') + body + side)


# ---- N2: empty photo plate ----

def recipe_list():
    def row(nm, on, slot):
        bg = f'background:{C["tint"]};box-shadow:inset 3px 0 {C["accent"]};' if on else ''
        return (f'<div style="height:52px;display:flex;align-items:center;gap:10px;padding:0 10px;{bg}">'
                f'<i style="width:40px;height:28px;border-radius:4px;background:{C["raised"]}"></i>'
                f'<span style="flex:1;font-size:15px">{nm}<small style="display:block;font-size:11px;color:{C["muted"]}">v1 · #밤</small></span>'
                f'<b style="font:700 13px Barlow Condensed;color:{C["accent"]}">{slot}</b></div>')
    grp = lambda t, n: (f'<div style="height:26px;margin:8px 0 4px;display:flex;align-items:center;padding:0 10px;border-radius:6px;'
                        f'background:{C["plate"]};color:{C["plateText"]};font:700 12px Barlow Condensed;letter-spacing:.14em">{t}'
                        f'<span style="margin-left:auto">{n}</span></div>')
    return (f'<div style="width:290px;padding:12px;border-right:1px solid {C["divider"]}">'
            f'<div class="srch" style="flex:none;height:40px">{icon("search", 18)}이름, 필름, 태그</div>'
            f'<div style="font-size:12px;color:{C["muted"]};margin:10px 0">#밤 &nbsp; #카페</div>'
            f'{grp("CAMERA", 3)}{row("Recipe 1", True, "C1")}{row("Recipe 2", False, "C2")}{row("Recipe 3", False, "C3")}'
            f'{grp("ETERNA", 1)}</div>')


def kvs(pairs):
    return ''.join(f'<div class="kv">{k}<b>{v}</b></div>' for k, v in pairs)


def n2_center():
    top = (f'<div class="one"><span class="mark"></span><span class="dot"></span><span class="model">X-T5</span>'
           f'<span class="sep"></span><span class="ttl">레시피</span><span class="sp"></span>'
           f'<span class="ibtn">{icon("plus")}</span></div>')
    film = kvs([('FILM SIMULATION', 'PROVIA/STANDARD'), ('GRAIN EFFECT', 'OFF'), ('COLOR CHROME EFFECT', 'OFF'),
                ('COLOR CHROME FX BLUE', 'OFF'), ('SMOOTH SKIN EFFECT', 'OFF')])
    wb = kvs([('WB SHIFT R', '+1'), ('WB SHIFT B', '+1')])
    empty = (f'<div class="empty" style="flex:1;justify-content:center">{none_icon("camera")}사진 없음'
             f'<span class="btn o" style="font-weight:400">{icon("folder", 16)}사진 폴더 고르기</span></div>')
    right = (f'<div style="flex:1;padding:14px 16px;display:flex;flex-direction:column;gap:14px">'
             f'<div style="display:flex;align-items:center;gap:10px"><b style="font:700 24px Barlow Condensed;color:{C["accent"]}">v1</b>'
             f'<i style="width:10px;height:10px;border-radius:50%;background:{COLORS["C1"]}"></i>'
             f'<span style="font-size:20px;font-weight:700">Recipe 1</span><span style="font-size:13px;color:{C["muted"]}">PROVIA/STANDARD · #밤</span>'
             f'<span style="flex:1"></span><span class="ibtn">{icon("camera")}</span><span class="btn o">{icon("pencil", 16)}수정</span></div>'
             f'<div style="display:flex;gap:14px"><div class="plate" style="flex:1"><h4>FILM</h4>{film}</div>'
             f'<div class="plate" style="flex:1"><h4>WHITE BALANCE</h4>{wb}</div></div>'
             f'<div class="plate" style="flex:1;display:flex;flex-direction:column"><h4>사진<em>0장</em></h4>{empty}</div></div>')
    body = f'<div class="frame" style="left:16px;right:16px;top:72px;bottom:112px;display:flex">{recipe_list()}{right}</div>'
    return mock(top + body + bottom(0))


# ---- N3: import before anything is read ----

def n3_center():
    tabs = ''.join(
        f'<div style="flex:1;height:56px;border:1px solid {C["accent"] if on else C["line"]};border-radius:8px;'
        f'background:{C["tint"] if on else C["surface"]};display:flex;align-items:center;gap:10px;padding:0 14px">'
        f'{icon(ic, 18)}<span style="font-size:14px;font-weight:600">{t}<small style="display:block;font:500 11px Barlow Condensed;color:{C["dim"]}">{s}</small></span></div>'
        for ic, t, s, on in [('camera', '카메라', 'USB', False), ('search', '사진 정보', 'EXIF', False), ('pencil', '이미지 텍스트', 'OCR', True)])
    drop = (f'<div style="height:400px;border:1px dashed {C["strong"]};border-radius:12px;background:{C["surface"]};'
            f'display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px">'
            f'<span style="color:{C["muted"]}">{icon("folder", 32)}</span><b style="font-size:16px">갤러리에서 고르기</b>'
            f'<small style="font:500 12px Barlow Condensed;letter-spacing:.1em;color:{C["dim"]}">JPG · PNG · HEIC · WEBP</small></div>')
    body = (f'<div style="position:absolute;left:50%;top:96px;width:760px;margin-left:-380px;display:flex;flex-direction:column;gap:16px">'
            f'<div style="display:flex;gap:10px">{tabs}</div>{drop}</div>')
    return mock(f'<div class="hd"><span class="ibtn">←</span><b>레시피 가져오기</b></div>' + body)


# ---- N4: values the camera did not give ----

def tone_plate(badge, message):
    rows = ['HIGHLIGHT', 'SHADOW', 'COLOR', 'SHARPNESS', 'HIGH ISO NR', 'CLARITY']
    lines = ''.join(
        f'<div class="kv" style="{"background:" + C["tint"] + ";box-shadow:inset 3px 0 " + C["accent"] + ";color:" + C["text"] if i == 0 else ""}">'
        f'{k}<b>—</b></div>' for i, k in enumerate(rows))
    em = f'<em style="color:{C["chip"]}">못 읽음 6</em>' if badge else ''
    note = (f'<div style="font-size:12px;color:{C["muted"]};word-break:keep-all;text-align:center">카메라 값을 읽지 못했습니다</div>'
            f'<span class="sbtn">{icon("sync", 14)}&nbsp;다시 불러오기</span>') if message else ''
    editor = (f'<div style="flex:1;display:flex;flex-direction:column;align-items:center;gap:10px;padding:12px 8px;border-left:1px solid {C["divider"]}">'
              f'<b style="font:700 13px Barlow Condensed;letter-spacing:.14em">HIGHLIGHT</b>'
              f'<span class="dial" style="opacity:{.35 if message else 1}"></span>{note}</div>')
    return (f'<div class="plate" style="width:440px;flex:none"><h4>TONE{em}</h4>'
            f'<div style="display:flex"><div style="width:230px">{lines}</div>{editor}</div></div>')


def wb_list(unknown_row):
    unk = '<div class="unk">알 수 없는 값<em>0x0001</em></div>' if unknown_row else ''
    names = ['AUTO', 'AMBIENCE PRIORITY', 'COLOR TEMP.', 'DAYLIGHT', 'SHADE']
    return (f'<div class="plate" style="flex:1"><h4>WHITE BALANCE</h4><div style="padding:10px">'
            f'<div class="wbl">{unk}{"".join(f"<div>{n}</div>" for n in names)}</div></div></div>')


def n4_a():
    return (f'<div class="box" style="width:720px;height:320px;padding:12px;display:flex;gap:12px;align-items:flex-start">'
            f'{tone_plate(True, True)}{wb_list(True)}</div>')


def n4_b():
    band = (f'<div class="band" style="position:absolute;left:12px;right:12px;top:12px">{icon("sync", 16)}'
            f'<b>C1 값 7개를 읽지 못했습니다</b><small>TONE 6 · WB 1</small><span style="flex:1"></span>'
            f'<span class="sbtn">다시 불러오기</span></div>')
    return (f'<div class="box" style="width:720px;height:320px">{band}'
            f'<div style="position:absolute;left:12px;right:12px;top:68px;display:flex;gap:12px;align-items:flex-start;'
            f'transform:scale(.9);transform-origin:0 0;width:790px">{tone_plate(False, False)}{wb_list(False)}</div></div>')


# ---- N5: recipe list tile with no photo ----

def list_rows(kind):
    out = ''
    for n, nm in [('C1', 'Recipe 1'), ('C2', 'Recipe 2'), ('C3', 'Recipe 3')]:
        col = COLORS[n]
        if kind == 'tile':
            lead = f'<i class="tl film" style="background:{col}"></i>'
        else:
            lead = f'<i style="width:10px;height:10px;border-radius:50%;background:{col};flex:none;margin:0 4px"></i>'
        out += (f'<div class="lrow">{lead}<span class="nm">{nm}<small>v1 · #밤</small></span>'
                f'<span class="cn">{n}</span><span style="color:{C["muted"]}">{icon("down", 16)}</span></div>')
    group = (f'<div style="height:34px;margin:12px 6px 4px;display:flex;align-items:center;padding:0 10px;border-radius:6px;'
             f'background:{C["plate"]};color:{C["plateText"]};font:700 13px Barlow Condensed;letter-spacing:.14em">CAMERA'
             f'<span style="margin-left:auto">3</span></div>')
    return f'<div class="box" style="width:412px;height:250px">{group}{out}</div>'


# ---- N6: set card action row with no save record ----

def set_actions(kind):
    rows = ''.join(
        f'<div style="height:44px;display:flex;align-items:center;gap:14px;padding:0 12px;color:{C["faint"] if nm is None else C["text"]}">'
        f'<span style="font:600 12px Barlow Condensed;color:{C["dim"]};width:22px">{n}</span>'
        f'<span style="font-size:15px;font-weight:{400 if nm is None else 600}">{nm or "비워 둠"}</span>'
        f'<small style="margin-left:auto;font-size:12px;color:{C["muted"]}">{f or ""}</small></div>'
        for n, nm, f, _ in SET_SLOTS[2:5])
    left = '<small>저장 기록 없음</small>' if kind == 'text' else ''
    acts = (f'<div class="acts">{left}<span class="sp"></span><span class="ibtn">{icon("pencil")}</span>'
            f'<span class="ibtn">{icon("swap")}</span><span class="btn f">{icon("camera", 16)}카메라에 저장</span></div>')
    return f'<div class="box" style="width:412px;height:250px;padding:0"><div class="card6" style="border:0">{rows}{acts}</div></div>'


# ---- boards ----

def page(eyebrow, title, lede, sections):
    return (f'<div class="page"><div class="eyebrow">{eyebrow}</div><h1>{title}</h1>'
            f'<p class="lede">{lede}</p>{"".join(sections)}</div>')


def wrap(title, body, height):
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
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&amp;display=swap" rel="stylesheet">
<style>{CSS}{MORE_CSS}</style>
</helmet>
{body}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":{height}}}}}'>
class Component extends DCLogic {{
  renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
'''


LEDE = ('지금 앱(1440×900 과 휴대폰 412×900 을 실제로 찍은 것)과 바꾸는 안을 나란히 놓았습니다. '
        '넓은 화면 안은 같은 크기로 그려 절반으로 줄였습니다. 항목마다 따로 고르시면 되고, '
        '<b>"지금 그대로"</b>도 고를 수 있습니다. 색·크기·간격은 디자인 단계 안의 값만 썼습니다.')


def ux_wide():
    n1 = section('N1', '세트 비교 · 넓은 창에서 표와 셔터가 떨어져 있음',
                 '내용(R2-E: 레시피가 바뀌는 슬롯만 실버, 값 비교 없음)은 그대로 두고 <b>배치만</b> 봅니다. '
                 '지금은 표가 왼쪽에 붙고 오른쪽이 비며, 저장 셔터는 표에서 멀리 화면 맨 아래 가운데에 있습니다.', [
                     fig('지금', '표는 왼쪽, 셔터는 맨 아래', shot('compare'),
                         ['표 폭이 창의 약 60% 이고 오른쪽 40% 가 빕니다.', '표를 보고 셔터까지 눈과 손이 화면 끝까지 내려가야 합니다.']),
                     fig('안 A', '표를 가운데 720 으로, 셔터는 표 바로 아래', n1_center(),
                         ['표는 폭 720 으로 가운데. 줄 높이·실버 표시는 그대로입니다.', '셔터는 요약 줄("바뀌는 슬롯 1개") 아래 36px 에 붙습니다.',
                          '휴대폰은 지금과 같습니다.'], rec=True),
                     fig('안 B', '표 + 오른쪽 곁 칸 340, 셔터는 곁 칸 아래', n1_aside(),
                         ['세트 화면의 곁 칸(저장 기록·지도)을 다시 씁니다.', '빈 곳은 없어지지만 이 화면에서 할 일(저장)과 상관이 적은 정보가 늘어납니다.']),
                 ])
    n2 = section('N2', '사진 판 · 사진이 없을 때 큰 판에 글자 한 줄',
                 '레시피 화면과 세트 편집의 사진 판은 사진이 없으면 왼쪽 위에 "사진 없음" 한 줄만 보이고 판 나머지가 빕니다. '
                 '다른 빈 화면은 이미 <b>가운데 + 빗금 아이콘 + 할 일 하나</b>(R3)로 맞췄는데 이 판만 빠져 있습니다.', [
                     fig('지금', '"사진 없음" 한 줄', shot('recipe'),
                         ['판은 창 아래까지 늘어나는데 글자는 왼쪽 위 작은 글씨입니다.', '세트 편집(사진 판 옆 칸)도 같습니다.']),
                     fig('안', '판 가운데에 빈 상태(R3 와 같은 모양)', n2_center(),
                         ['카메라 아이콘에 빨간 빗금 + "사진 없음".', '사진 폴더를 아직 고르지 않았을 때만 [사진 폴더 고르기]를 보입니다. 폴더가 있는데 사진이 없으면 단추 없이 글자만.',
                          '사진이 생기면 지금처럼 큰 사진 + 사진 띠.'], rec=True),
                 ])
    n3 = section('N3', '가져오기 · 읽기 전부터 빈 값 판이 보임',
                 '가져오기 화면을 열면 아직 아무것도 읽지 않았는데 오른쪽에 이름 칸과 FILM·TONE·WB 판이 "—" 로 흐리게 서 있습니다. '
                 '처음 할 일(사진 고르기)보다 빈 판이 더 넓게 보입니다.', [
                     fig('지금', '왼쪽 고르기 칸 + 오른쪽 빈 판', shot('import'),
                         ['오른쪽 판은 줄 이름만 있고 값은 모두 "—" 입니다.', '읽은 뒤의 배치(R4-B: 큰 미리보기 + 값 판)는 좋으니 그대로 둡니다.']),
                     fig('안', '읽기 전에는 고르는 칸만 가운데', n3_center(),
                         ['읽을 곳(카메라·사진 정보·이미지 텍스트)과 고르기 칸만 폭 760 으로 가운데에 둡니다.',
                          '읽고 나면 지금(R4-B) 배치로 펼쳐지며 값 판이 차례로 나타납니다(Reveal).', '휴대폰도 같은 규칙(읽기 전에는 판 없음).'], rec=True),
                 ])
    body = page('NEXT · UI/UX · WIDE', '다음 UI/UX 제안 ① 넓은 창 (2026-12-14)', LEDE, [n1, n2, n3])
    return wrap('다음 UI/UX 제안 · 넓은 창', body, 3160)


def ux_detail():
    n4 = section('N4', '카메라 탭 · 카메라가 주지 않은 값의 표시',
                 '카메라가 값을 주지 않거나 앱이 모르는 값을 주면 지금은 편집 칸에 긴 글이 좁게 접혀 들어가고("못했습/니다"), '
                 'WB 는 "인식할 수 없는 설정값 (0x0001)" 처럼 <b>코드값</b>이 그대로 보입니다. 목록의 "COLOR TEMPERATU…" 도 잘립니다.', [
                     fig('지금', '편집 칸 옆 긴 글, 코드값, 잘린 이름', crop('tone'),
                         ['글이 다이얼 위에서 낱말 중간에 줄이 바뀝니다.', '모르는 WB 값은 목록 아래 따로 떨어져 있어 지금 무엇이 골라져 있는지 알기 어렵습니다.']),
                     fig('안 A', '판마다 표시: 판 머리 "못 읽음 6", 다이얼 아래 한 줄 + 다시 불러오기', n4_a(),
                         ['판 머리 오른쪽에 못 읽은 줄 수. 다이얼은 흐리게, 글은 다이얼 아래 한 줄(낱말 단위로만 줄 바꿈).',
                          '모르는 WB 값은 목록 맨 위에 점선 줄 "알 수 없는 값" 으로, 코드는 작게 옆에.', '목록 이름은 판 줄처럼 짧은 이름(COLOR TEMP.)을 씁니다.'], rec=True),
                     fig('안 B', '위에 한 줄 띠로 모음', n4_b(),
                         ['편집 칸 위에 "C1 값 7개를 읽지 못했습니다 · TONE 6 · WB 1 [다시 불러오기]" 띠 하나.',
                          '판 안에는 "—" 만 남아 깔끔하지만, 어느 줄인지는 판을 봐야 압니다.']),
                 ])
    n5 = section('N5', '레시피 목록 · 사진이 없는 레시피의 회색 칸',
                 '목록 줄 앞의 작은 칸은 그 레시피로 찍은 가장 새 사진입니다. 사진이 없으면 <b>빈 회색 칸</b>이라, 처음 쓰는 사람에게는 '
                 '모든 줄이 같은 회색으로 보입니다. 레시피마다 대표 색(P1)이 이미 있습니다.', [
                     fig('지금', '빈 회색 칸 (휴대폰)', crop('list'), ['넓은 창 목록도 같습니다.']),
                     fig('안 A', '대표 색으로 칠한 필름 칸', list_rows('tile'),
                         ['사진이 없으면 그 레시피의 대표 색을 칠하고 위아래에 필름 구멍 줄(사진 띠와 같은 모양)을 그립니다.',
                          '사진이 생기면 지금처럼 사진.'], rec=True),
                     fig('안 B', '칸 대신 색 점', list_rows('dot'),
                         ['사진이 없으면 칸을 빼고 레시피 머리와 같은 색 점만.', '사진이 있는 줄과 없는 줄의 글자 시작 자리가 달라집니다.']),
                 ])
    n6 = section('N6', '세트 카드 · 저장 기록이 없을 때의 "—"',
                 '휴대폰 세트 카드 아래 줄 왼쪽에는 마지막 저장 때·곳이 들어가는데, 아직 저장한 적이 없으면 <b>"—"</b> 하나만 덩그러니 남습니다.', [
                     fig('지금', '왼쪽 "—"', crop('setcard'), ['넓은 창은 곁 칸의 "저장 기록" 묶음이라 해당 없습니다.']),
                     fig('안 A', '아무것도 두지 않음', set_actions('none'), ['기록이 생기면 그때 때·곳이 나타납니다.'], rec=True),
                     fig('안 B', '"저장 기록 없음" 글자', set_actions('text'), ['뜻은 분명하지만 카드마다 같은 글이 반복됩니다.']),
                 ])
    body = page('NEXT · UI/UX · DETAIL', '다음 UI/UX 제안 ② 작은 곳 (2026-12-14)', LEDE, [n4, n5, n6])
    return wrap('다음 UI/UX 제안 · 작은 곳', body, 2390)


BOARDS = {
    'UxWide.dc.html': (ux_wide, 'N1–N3 넓은 창 · 세트 비교 배치, 빈 사진 판, 가져오기 읽기 전'),
    'UxDetail.dc.html': (ux_detail, 'N4–N6 작은 곳 · 못 읽은 값, 빈 목록 칸, 세트 카드 "—"'),
}


def add_index(path, heights):
    c = json.load(open(path))
    pages = c.setdefault('pages', [])
    if not any(p['id'] == 'uxnext' for p in pages):
        pages.insert(0, {'id': 'uxnext', 'name': '⓪ 다음 UI/UX 제안 N1–N6 (2026-12-14)'})
    x = 0
    for name, (_, title) in BOARDS.items():
        key = f'project/{name}' if any(k.startswith('project/') for k in c['boards']) else name
        c['boards'][key] = {'x': x, 'y': 260, 'w': 1920, 'h': heights[name], 'title': title,
                            'page': 'uxnext', 'expand': 'fill', 'is_interactive': True}
        if key not in c['order']:
            c['order'].append(key)
        x += 2000
    c.setdefault('notes', {})['uxnext-1'] = {
        'x': 0, 'y': 20, 'kind': 'title1', 'maxW': 3920, 'page': 'uxnext',
        'text': '다음 UI/UX 제안 · N1 세트 비교 배치 · N2 빈 사진 판 · N3 가져오기 읽기 전 · N4 못 읽은 값 · N5 빈 목록 칸 · N6 세트 카드 "—"'}
    order = c.setdefault('noteOrder', [])
    if 'uxnext-1' not in order:
        order.insert(0, 'uxnext-1')
    c['launch'] = {'view': 'canvas', 'page': 'uxnext'}
    with open(path, 'w') as f:
        json.dump(c, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    canvas, captures = sys.argv[1:3]
    os.makedirs(os.path.join(canvas, 'ux'), exist_ok=True)
    for key, (name, box) in SHOTS.items():
        im = Image.open(os.path.join(captures, name))
        (im.crop(box) if box else im).save(os.path.join(canvas, 'ux', f'{key}.png'), optimize=True)
    heights = {}
    for name, (make, _) in BOARDS.items():
        html = make()
        heights[name] = int(html.split('"height":')[1].split('}')[0])
        with open(os.path.join(canvas, name), 'w') as f:
            f.write(html)
    if '--index' in sys.argv[3:]:
        add_index(os.path.join(canvas, 'canvas.json'), heights)
    print('ok', heights)
