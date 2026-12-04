"""Builds WideFigma.dc.html: the wide-window layouts decided on 2026-12-03
(A1-A4 in docs/plans/mac-window.plan.md), one full-size 1440x900 screen
each and no board text, ready for export_static.js and html_to_figma
(design/README.md "Figma 로 옮기기").

  camera    one header row (A1-1) + slot cards with the dot track (A3)
  sets      shelf + the unfolded card with slot cards, photos, aside (A1-2)
  photos    filters 260, grid of five, picked photo 360 (A1-3)
  set-edit  value plates 520 + photos (A2)
The bottom bar carries the tab icons, filled on the picked tab (A4).
Reuses the drawing helpers of wide_choices.py and wide_refine.py. The tab
icon outlines are cut from assets/fonts (needs fontTools).
Usage:
    python3 tools/wide_figma.py <out dir>
"""
import os
import sys

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont

import wide_choices
import wide_refine
from wide_choices import C, CSS, PHOTO_TONES, a2_new, filters, icon, photo_list, tab_icon
from wide_refine import MORE_CSS, camera_screen, set_view

FONTS = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'fonts')
TABS = [('film', 0xe792, '레시피'), ('stack', 0xe466, '세트'), ('camera', 0xe10e, '카메라'),
        ('images', 0xe836, '사진')]


def outlines():
    """Phosphor regular and fill outlines of the four tab icons."""
    out = {}
    for name, style in [('Phosphor.ttf', 'reg'), ('Phosphor-Fill.ttf', 'fill')]:
        font = TTFont(os.path.join(FONTS, name))
        glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
        for key, code, _ in TABS:
            pen = SVGPathPen(glyphs)
            glyphs[cmap[code]].draw(pen)
            out[f'{key}_{style}'] = (pen.getCommands(), None, font['hhea'].ascent)
    return out


def bottom_with_icons(lines):
    def bottom(active):
        log = '<div class="log"><span>07:01</span><i class="dot"></i>사용자 설정 읽기: 7ms, 왕복 182회</div>'
        tabs = ''.join(
            f'<div class="t{" on" if i == active else ""}">'
            f'{tab_icon(lines, key + ("_fill" if i == active else "_reg"), 20)}{label}</div>'
            for i, (key, _, label) in enumerate(TABS))
        return log + f'<div class="nav">{tabs}</div>'
    return bottom


def photos_screen():
    """A1-3 under the one header row (A1-1): the search and views sit in the row."""
    head = (f'<div class="one"><span class="mark"></span><span class="dot"></span><span class="model">X-T5</span>'
            f'<span class="sep"></span><span class="ttl">사진</span>'
            f'<span class="srch" style="height:40px">{icon("search", 18)}장소, 레시피, 필름 이름</span>'
            f'<span class="seg"><span class="on">목록</span><span>지도</span><span>기록</span></span>'
            f'<span class="ibtn">{icon("folder")}</span><span class="sep"></span>'
            f'<span class="ibtn">{icon("cloud")}</span><span class="ibtn">{icon("user")}</span></div>')
    peek = (f'<div style="width:360px;border-left:1px solid {C["divider"]};padding:16px;display:flex;flex-direction:column;gap:12px">'
            f'<div class="ph" style="height:220px;background:linear-gradient(160deg,{PHOTO_TONES[3]},{PHOTO_TONES[8]})"></div>'
            f'<div style="font-size:15px;font-weight:600">DSCF0319.JPG</div>'
            f'<div style="font-size:13px;color:{C["muted"]};line-height:20px">ETERNA/CINEMA · DR200 · H −1 · S +1 · WB AUTO R+2 B−3</div>'
            f'<div style="font-size:13px;color:{C["muted"]}">2026-12-02 19:40 · X-T5</div>'
            f'<div style="display:flex;align-items:center;gap:6px;font-size:13px;color:{C["text"]}">{icon("pin", 16)}서울 · 노량진</div>'
            f'<div style="font-size:13px;color:{C["muted"]}">레시피 도쿄 밤</div>'
            f'<div style="margin-top:auto;display:flex;gap:8px;justify-content:flex-end">'
            f'<span class="btn o">크게 보기</span><span class="btn f">{icon("camera", 16)}카메라에 저장</span></div></div>')
    inner = (head + f'<div style="position:absolute;left:0;right:0;top:57px;bottom:96px;display:flex">{filters(260)}'
             f'<div style="flex:1;overflow:hidden"><div style="padding:12px 16px 0;font-size:13px;color:{C["muted"]}">24장</div>'
             f'{photo_list(5, sel=3)}</div>{peek}</div>' + wide_choices.bottom(3))
    return f'<div class="shot"><div class="scr">{inner}</div></div>'


FIGMA_CSS = f"""
body{{background:{C['recess']}}}
.scr{{transform:none !important;margin:0 0 40px}}
.shot{{width:auto;height:auto !important;border:0;border-radius:0;overflow:visible}}
.nav .t svg{{display:block}}
.btn{{border-radius:8px}}
.nav .t.on::after{{background:{C['accent']}}}
"""


def build():
    lines = outlines()
    wide_choices.bottom = wide_refine.bottom = bottom_with_icons(lines)
    screens = [('camera', camera_screen(1440, 900)), ('sets', set_view()),
               ('photos', photos_screen()), ('set-edit', a2_new())]
    body = ''.join(f'<div id="{name}">{html}</div>' for name, html in screens)
    return f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>넓은 창 화면 (Figma 로 옮길 것)</title>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&amp;display=swap" rel="stylesheet">
<style>{CSS}{MORE_CSS}{FIGMA_CSS}</style>
</head>
<body>{body}</body>
</html>
'''


if __name__ == '__main__':
    html = build()
    with open(os.path.join(sys.argv[1], 'WideFigma.dc.html'), 'w') as f:
        f.write(html)
    print('ok', len(html))
