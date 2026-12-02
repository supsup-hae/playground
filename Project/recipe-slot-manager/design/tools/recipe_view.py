"""Builds RecipeView.dc.html: the recipe tab on a wide window, view first.

Two choices on one board:
  V1-V3  how a recipe is shown and how editing starts (no editor on open)
  H1-H3  how the left list marks the recipe that is open
Usage:
    python3 tools/recipe_view.py <canvas dir>
"""
import json
import os
import re
import sys

EASE = 'cubic-bezier(.22,1,.36,1)'
FILMS = ['PROVIA/STANDARD', 'Velvia/VIVID', 'ASTIA/SOFT', 'CLASSIC CHROME', 'REALA ACE', 'PRO Neg. Hi',
         'PRO Neg. Std', 'CLASSIC Neg.', 'NOSTALGIC Neg.', 'ETERNA/CINEMA', 'ETERNA BLEACH BYPASS', 'ACROS']
WB_MODES = ['AUTO', 'AMBIENCE PRIORITY', 'CUSTOM 1', 'COLOR TEMPERATURE', 'DAYLIGHT', 'SHADE']

# (group head, [(id, name, film, colour, tags, photos, tone, wb, (r, b))])
GROUPS = [
    ('CLASSIC CHROME', [
        ('r1', '거리 오후', 'CLASSIC CHROME', '#7A8C8E', ['거리'], 6, (-1, 1, -2, 0, -4, 2), 'DAYLIGHT', (2, -3)),
        ('r2', 'DAY (LEICA X)', 'CLASSIC CHROME', '#C9A23B', ['낮'], 3, (0, 2, 1, -1, -4, 0), 'AUTO', (1, -2)),
    ]),
    ('ETERNA', [
        ('r3', '도쿄 밤', 'ETERNA/CINEMA', '#3E8A8A', ['밤', '도쿄'], 9, (-2, 1, -1, -2, -4, -1), 'COLOR TEMPERATURE', (-1, 3)),
        ('r4', 'CAFE-ETERNA', 'ETERNA/CINEMA', '#B85C7A', ['카페'], 4, (1, 0, 2, 0, -2, 0), 'AUTO', (3, -1)),
    ]),
    ('CLASSIC NEG.', [
        ('r5', 'Night (Vintage Memory)', 'CLASSIC Neg.', '#8C9A4B', ['밤'], 0, (-1, 2, 3, -1, -4, -2), 'SHADE', (0, 0)),
        ('r6', '저녁 필름', 'CLASSIC Neg.', '#D98A3A', ['저녁'], 2, (0, 1, 2, 0, -3, 0), 'AUTO', (2, 0)),
    ]),
    ('ACROS', [
        ('r7', 'Acros Street', 'ACROS', '#B4B4B4', ['흑백', '거리'], 5, (1, 3, 0, 1, -4, 3), 'AUTO', (0, 0)),
    ]),
]
FIRST = 'r3'  # what the app opens today when no camera is plugged in

MODES_V = [
    ('V1', '보기 → 수정 단추', {
        'what': '레시피를 누르면 오른쪽 칸에 값과 사진만 보인다. 값을 바꾸려면 [수정]을 눌러야 하고, 같은 칸이 편집 화면으로 바뀐다. 수정 중에는 목록이 흐려지고 위에 취소·저장 막대가 붙는다',
        'good': '지금 틀(목록 + 오른쪽 칸)을 그대로 써서 바뀌는 것이 가장 적다. 휴대폰의 펼쳐 보기 → 수정과 같은 순서다',
        'bad': '편집 화면 크기는 지금과 같다(목록 폭만큼 좁음)'}),
    ('V2', '보기는 넓게, 목록은 좁게', {
        'what': '목록은 이름만 남긴 좁은 줄(220px)로 줄고, 보기 칸이 넓어져 큰 사진 + 값 판 두 줄로 놓인다. [수정]을 누르면 V1 처럼 같은 칸이 편집으로 바뀐다',
        'good': '사진과 값을 가장 크게 본다. 레시피를 둘러보는 데 알맞다',
        'bad': '목록의 썸네일·태그가 빠진다. 큰 사진 칸은 지금의 작은 썸네일로는 흐리므로 사진 해상도 고침이 먼저 필요하다'}),
    ('V3', '수정은 전체 화면', {
        'what': '보기는 V1 과 같다. [수정]을 누르면 목록이 비켜나고 편집 화면이 틀 전체를 쓴다. 왼쪽 위 뒤로 단추나 취소·저장으로 돌아온다',
        'good': '편집할 때 칸이 가장 넓어 WB 판·다이얼이 잘리지 않는다. 보기와 편집이 확실히 갈린다',
        'bad': '수정 중에는 다른 레시피를 볼 수 없다. 화면 전환이 하나 늘어난다'}),
]
MODES_H = [
    ('H1', '묶음 자동으로 열기', {
        'what': '보는 레시피가 닫힌 묶음 안에 있으면 그 묶음을 열고 그 줄까지 스크롤한 뒤 줄이 한 번 붉게 밝아진다. 사람이 그 묶음을 접으면 묶음 머리에 빨간 점과 이름이 남는다. 새 레시피·이름 없는 설정도 목록 맨 위에 강조 줄로 나온다',
        'good': '어디서 열든 강조 줄이 늘 보인다. 지금 강조 모양(붉은 바탕 + 왼쪽 빨간 선)을 그대로 쓴다',
        'bad': '열어 둔 묶음 상태가 사람 손 없이 바뀐다'}),
    ('H2', '묶음 머리에만 표시', {
        'what': '묶음은 사람이 연 대로 둔다. 보는 레시피가 닫힌 묶음 안에 있으면 그 묶음 머리에 빨간 점과 레시피 이름이 붙는다. 머리를 누르면 열리고 강조 줄이 보인다',
        'good': '목록이 저절로 움직이지 않는다',
        'bad': '한 번 더 눌러야 줄이 보인다. 머리 글자가 길어진다'}),
    ('H3', '목록 위 "보는 중" 띠', {
        'what': '검색 칸 위에 지금 보는 레시피 이름이 늘 붙어 있다. 띠를 누르면 그 묶음이 열리고 줄로 이동한다',
        'good': '목록을 어디까지 내려도 무엇을 보는지 보인다',
        'bad': '오른쪽 칸 제목과 같은 이름이 한 번 더 나온다. 목록 높이가 한 줄 준다'}),
]
SPEC_V = {k: dict(v, title=t) for k, t, v in MODES_V}
SPEC_H = {k: dict(v, title=t) for k, t, v in MODES_H}

ICON = {
    'pencil': '<path d="M92.7 216H48a8 8 0 0 1-8-8v-44.7a8 8 0 0 1 2.3-5.6L163.3 37.7a8 8 0 0 1 11.3 0l43.7 43.7a8 8 0 0 1 0 11.3L97.3 213.7a8 8 0 0 1-4.6 2.3ZM136 64l56 56"/>',
    'camera': '<path d="M208 208H48a16 16 0 0 1-16-16V80a16 16 0 0 1 16-16h32l16-24h64l16 24h32a16 16 0 0 1 16 16v112a16 16 0 0 1-16 16Z"/><circle cx="128" cy="132" r="36"/>',
    'trash': '<path d="M216 56H40M104 104v64M152 104v64M200 56v152a8 8 0 0 1-8 8H64a8 8 0 0 1-8-8V56M168 56V40a16 16 0 0 0-16-16h-48a16 16 0 0 0-16 16v16"/>',
    'search': '<circle cx="116" cy="116" r="76"/><path d="M169.7 169.7 224 224"/>',
    'plus': '<path d="M40 128h176M128 40v176"/>',
    'down': '<path d="M128 40v128M80 120l48 48 48-48M40 208h176"/>',
    'chev': '<path d="m96 48 80 80-80 80"/>',
    'back': '<path d="m160 208-80-80 80-80"/>',
    'target': '<circle cx="128" cy="128" r="80"/><circle cx="128" cy="128" r="24"/><path d="M128 16v32M128 208v32M16 128h32M208 128h32"/>',
    'images': '<rect x="32" y="48" width="160" height="128" rx="8"/><path d="M224 80v128H64M32 144l40-40 64 64 24-24 32 32"/>',
}


def icon(name, size=20):
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 256 256" aria-hidden="true" fill="none" '
            f'stroke="currentColor" stroke-width="16" stroke-linecap="round" stroke-linejoin="round">{ICON[name]}</svg>')


def sign(v):
    return f'+{v}' if v > 0 else ('0' if v == 0 else f'−{-v}')


def recipe_data():
    out = []
    for g, rows in GROUPS:
        for rid, name, film, color, tags, photos, tone, wb, (r, b) in rows:
            hi, sh, co, sp, nr, cl = tone
            film_rows = [('FILM SIMULATION', film), ('DYNAMIC RANGE', 'DR200'), ('GRAIN EFFECT', 'WEAK, SMALL'),
                         ('COLOR CHROME EFFECT', 'STRONG'), ('COLOR CHROME FX BLUE', 'WEAK'), ('SMOOTH SKIN EFFECT', 'OFF')]
            tone_rows = [('HIGHLIGHT', sign(hi)), ('SHADOW', sign(sh)), ('COLOR', sign(co) if film != 'ACROS' else '—'),
                         ('SHARPNESS', sign(sp)), ('HIGH ISO NR', sign(nr)), ('CLARITY', sign(cl))]
            wb_rows = [('MODE', wb), ('WB SHIFT', f'R {sign(r)}  B {sign(b)}')]
            if wb == 'COLOR TEMPERATURE':
                wb_rows.insert(1, ('KELVIN', '3200K'))
            plates = [
                {'t': 'FILM', 'rows': [{'k': k, 'v': v} for k, v in film_rows], 'wb': False},
                {'t': 'TONE', 'rows': [{'k': k, 'v': v} for k, v in tone_rows], 'wb': False},
                {'t': 'WHITE BALANCE', 'rows': [{'k': k, 'v': v} for k, v in wb_rows], 'wb': True},
            ]
            out.append({
                'id': rid, 'name': name, 'film': film, 'color': color, 'group': g,
                'tags': ' '.join('#' + t for t in tags), 'n': photos, 'ver': 2 if rid in ('r3', 'r1') else 1,
                'plates': plates,
                'wbx': 50 + r * 50 / 9, 'wby': 50 - b * 50 / 9,
                'films': [{'t': f, 'cls': 'on' if f == film else ''} for f in FILMS],
                'modes': [{'t': m, 'cls': 'on' if m == wb else ''} for m in WB_MODES],
                'tone': [{'k': k, 'v': v, 'cls': 'on' if i == 0 else ''} for i, (k, v) in enumerate(tone_rows)],
                'filmRows': [{'k': k, 'v': v, 'cls': 'on' if i == 0 else ''} for i, (k, v) in enumerate(film_rows)],
                'photos': [{'i': i, 'bg': color, 'o': 0.25 + 0.5 * ((i * 37) % 10) / 10, 'h': 30 + (i * 23) % 40}
                           for i in range(min(photos, 8))],
            })
    return out


def plates(cls=''):
    return f'''<div class="plates {cls}"><sc-for list="{{{{p.plates}}}}" as="pl" hint-placeholder-count="3"><section class="plate"><h4>{{{{pl.t}}}}</h4>
<div class="vrows"><sc-for list="{{{{pl.rows}}}}" as="r" hint-placeholder-count="6"><div class="vr"><span class="k">{{{{r.k}}}}</span><span class="v">{{{{r.v}}}}</span></div></sc-for></div>
<sc-if value="{{{{pl.wb}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="mini"><i class="ax x"></i><i class="ax y"></i><b class="pt" style="left:{{{{p.wbx}}}}%;top:{{{{p.wby}}}}%"></b></div></sc-if></section></sc-for></div>'''


def photos(cls=''):
    return f'''<sc-if value="{{{{p.hasPhotos}}}}" hint-placeholder-val="{{{{ true }}}}"><div class="photos {cls}"><sc-for list="{{{{p.photos}}}}" as="ph" hint-placeholder-count="5"><div class="ph"><span class="sky" style="background:{{{{ph.bg}}}};opacity:{{{{ph.o}}}}"></span><span class="land" style="height:{{{{ph.h}}}}%"></span></div></sc-for></div></sc-if>
<sc-if value="{{{{p.noPhotos}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="nophoto">찍은 사진 없음</div></sc-if>'''


def view_head():
    return f'''<div class="vhead"><span class="ver">v{{{{p.ver}}}}</span><span class="dot" style="background:{{{{p.color}}}}"></span>
<div class="vt"><b>{{{{p.name}}}}</b><span>{{{{p.film}}}} · {{{{p.tags}}}}</span></div>
<div class="acts"><span class="cnt">{icon('images', 18)}{{{{p.n}}}}</span><button type="button" class="ic" aria-label="카메라에 저장">{icon('camera')}</button><button type="button" class="ic" aria-label="지우기">{icon('trash')}</button>
<button type="button" class="edit" onClick="{{{{startEdit}}}}">{icon('pencil', 18)}수정</button></div></div>'''


def editor():
    return f'''<div class="ebar"><sc-if value="{{{{isV3}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="back" aria-label="뒤로" onClick="{{{{cancel}}}}">{icon('back', 18)}</button></sc-if>
<span class="state">수정 중</span><span class="dot" style="background:{{{{p.color}}}}"></span><b>{{{{p.name}}}}</b><span class="sp"></span>
<button type="button" class="ghost" onClick="{{{{cancel}}}}">취소</button><button type="button" class="save" onClick="{{{{cancel}}}}">저장</button></div>
<div class="editor {{{{edCls}}}}">
<section class="eplate film"><h4>FILM</h4><div class="eb"><div class="erows"><sc-for list="{{{{p.filmRows}}}}" as="r" hint-placeholder-count="6"><div class="er {{{{r.cls}}}}"><span>{{{{r.k}}}}</span><b>{{{{r.v}}}}</b></div></sc-for></div>
<div class="fgrid"><sc-for list="{{{{p.films}}}}" as="f" hint-placeholder-count="12"><span class="fc {{{{f.cls}}}}">{{{{f.t}}}}</span></sc-for></div></div></section>
<section class="eplate tone"><h4>TONE</h4><div class="eb"><div class="erows"><sc-for list="{{{{p.tone}}}}" as="r" hint-placeholder-count="6"><div class="er {{{{r.cls}}}}"><span>{{{{r.k}}}}</span><b>{{{{r.v}}}}</b></div></sc-for></div>
<div class="dialbox"><span class="dl">HIGHLIGHT</span><span class="dial"></span></div></div></section>
<section class="eplate wb"><h4>WHITE BALANCE</h4><div class="eb"><div class="modes"><sc-for list="{{{{p.modes}}}}" as="m" hint-placeholder-count="6"><span class="md {{{{m.cls}}}}">{{{{m.t}}}}</span></sc-for></div>
<div class="grid"><i class="ax x"></i><i class="ax y"></i><b class="pt" style="left:{{{{p.wbx}}}}%;top:{{{{p.wby}}}}%"></b></div></div></section></div>'''


def build():
    recipes = recipe_data()
    groups = [{'g': g, 'ids': [r[0] for r in rows]} for g, rows in GROUPS]
    data = json.dumps({'recipes': recipes, 'groups': groups, 'first': FIRST,
                       'modesV': [{'k': k, 't': t} for k, t, _ in MODES_V],
                       'modesH': [{'k': k, 't': t} for k, t, _ in MODES_H],
                       'specV': SPEC_V, 'specH': SPEC_H}, ensure_ascii=False)

    row = f'''<button type="button" class="row {{{{r.cls}}}}" aria-pressed="{{{{r.on}}}}" onClick="{{{{r.pick}}}}"><span class="th" style="background:{{{{r.color}}}}"></span>
<span class="rt"><b>{{{{r.name}}}}</b><span>v{{{{r.ver}}}}  {{{{r.tags}}}}</span></span><sc-if value="{{{{r.editing}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="ed">수정 중</span></sc-if></button>'''

    side = f'''<aside class="side {{{{sideCls}}}}">
<sc-if value="{{{{isH3}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="now" onClick="{{{{locate}}}}"><span class="lbl">보는 중</span><span class="dot" style="background:{{{{p.color}}}}"></span><b>{{{{p.name}}}}</b><span class="g">{{{{p.groupShort}}}}</span>{icon('target', 18)}</button></sc-if>
<div class="search">{icon('search', 18)}<span>이름, 필름, 태그</span></div>
<div class="list">
<sc-if value="{{{{draft}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="row on draftrow"><span class="th plus">{icon('plus', 16)}</span><span class="rt"><b>새 레시피</b><span>저장 전</span></span><span class="ed">수정 중</span></div></sc-if>
<sc-for list="{{{{groups}}}}" as="g" hint-placeholder-count="4"><div class="grp">
<button type="button" class="ghead {{{{g.cls}}}}" aria-expanded="{{{{g.exp}}}}" onClick="{{{{g.toggle}}}}"><span class="gn">{{{{g.g}}}}</span><span class="hint"><i></i>{{{{g.hint}}}}</span><span class="gc">{{{{g.count}}}}</span>{icon('chev', 14)}</button>
<sc-if value="{{{{g.open}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="rows"><sc-for list="{{{{g.rows}}}}" as="r" hint-placeholder-count="2">{row}</sc-for></div></sc-if></div></sc-for>
</div></aside>'''

    pane = f'''<main class="pane">
<sc-if value="{{{{showView}}}}" hint-placeholder-val="{{{{ true }}}}"><div class="view {{{{viewCls}}}}">{view_head()}
<sc-if value="{{{{isV2}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="v2"><div class="hero"><div class="big"><span class="sky" style="background:{{{{p.color}}}}"></span><span class="land"></span></div>{photos('thumbs')}</div>{plates('two')}</div></sc-if>
<sc-if value="{{{{notV2}}}}" hint-placeholder-val="{{{{ true }}}}">{photos()}{plates()}</sc-if></div></sc-if>
<sc-if value="{{{{editing}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="edit-wrap">{editor()}</div></sc-if>
</main>'''

    chips_v = '''<div class="chips"><sc-for list="{{modesV}}" as="o" hint-placeholder-count="3"><button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>'''
    chips_h = '''<div class="chips"><sc-for list="{{modesH}}" as="o" hint-placeholder-count="3"><button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>'''

    keyframes = ''
    for q in (0, 1):
        keyframes += f'''
@keyframes flash{q}{{0%{{background:#6A2A21}}100%{{background:#3B1E1A}}}}
@keyframes open{q}{{from{{clip-path:inset(0 0 100% 0)}}to{{clip-path:inset(0 0 0 0)}}}}
@keyframes swap{q}{{from{{opacity:0;transform:translateY(8px)}}to{{opacity:1;transform:none}}}}
.p{q} .row.on.flash{{animation:flash{q} 620ms {EASE} both}}
.p{q} .rows.auto{{animation:open{q} 300ms {EASE} both}}
.p{q} .view,.p{q} .edit-wrap{{animation:swap{q} 300ms {EASE} both}}
'''

    css = f'''
body{{margin:0;background:#0E0D0C;word-break:keep-all;overflow-wrap:break-word;-webkit-font-smoothing:antialiased}}
.page{{max-width:1920px;margin:0 auto;padding:40px 48px 56px;box-sizing:border-box;color:#EDEDEB;font-family:-apple-system,'Noto Sans KR',sans-serif}}
.top{{display:flex;align-items:flex-end;justify-content:space-between;gap:24px;flex-wrap:wrap;margin-bottom:24px}}
.eyebrow{{font-family:'Barlow Condensed',sans-serif;font-size:13px;letter-spacing:.24em;color:#E85A47;font-weight:600}}
.title{{font-family:'Barlow Condensed',sans-serif;font-size:56px;line-height:1;font-weight:700;margin:6px 0 0}}
.title small{{font-size:.42em;color:#9C9A96;font-weight:500;margin-left:14px}}
.lede{{max-width:640px;font-size:14px;line-height:22px;color:#9C9A96;margin:0}}
.lede b{{color:#EDEDEB;font-weight:600}}
.layout{{display:grid;grid-template-columns:minmax(0,1280px) minmax(320px,1fr);gap:32px;align-items:start}}
.win{{height:820px;border-radius:14px;border:1px solid #3B3936;background:#131210;overflow:hidden;display:flex;flex-direction:column;box-shadow:0 30px 80px rgba(0,0,0,.5)}}
.chrome{{height:32px;flex:none;display:flex;align-items:center;gap:8px;padding:0 14px;border-bottom:1px solid #262523;background:#0B0A09}}
.chrome i{{width:11px;height:11px;border-radius:50%;background:#2F2D2B}}
.appbar{{height:44px;flex:none;display:flex;align-items:center;gap:10px;padding:0 16px;border-bottom:1px solid #262523;font-size:14px;color:#9C9A96}}
.appbar .mk{{width:26px;height:26px;border-radius:50%;background:#CFCBC4}}
.appbar .st{{width:7px;height:7px;border-radius:50%;background:#5E5C59}}
.ttl{{height:56px;flex:none;display:flex;align-items:center;gap:8px;padding:0 16px}}
.ttl h2{{margin:0;font-size:20px;flex:1}}
.tb{{width:40px;height:40px;border-radius:8px;border:1px solid transparent;background:transparent;color:#EDEDEB;display:flex;align-items:center;justify-content:center;cursor:pointer;font:inherit}}
.tb.out{{border-color:#3B3936}}
.frame{{flex:1;min-height:0;margin:0 16px;border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;display:flex;overflow:hidden}}
.nav{{height:52px;flex:none;margin-top:12px;border-top:1px solid #262523;background:#0B0A09;display:flex;justify-content:center;gap:72px;align-items:center;font-size:12px;color:#8A8781}}
.nav .on{{color:#EDEDEB;font-weight:700}}
.side{{width:300px;flex:none;border-right:1px solid #262523;display:flex;flex-direction:column;gap:12px;padding:14px;box-sizing:border-box;transition:width 300ms {EASE},opacity 300ms {EASE}}}
.side.narrow{{width:220px}}
.side.narrow .th,.side.narrow .rt span{{display:none}}
.side.dim{{opacity:.45;pointer-events:none}}
.side.gone{{width:0;padding:0;opacity:0;border:0;overflow:hidden}}
.search{{height:44px;flex:none;border:1px solid #5E5C59;border-radius:10px;display:flex;align-items:center;gap:10px;padding:0 14px;color:#8A8781;font-size:14px;white-space:nowrap;overflow:hidden}}
.now{{appearance:none;flex:none;height:44px;border:1px solid #B8331F;border-radius:10px;background:#3B1E1A;color:#EDEDEB;display:flex;align-items:center;gap:8px;padding:0 12px;font:inherit;font-size:13px;cursor:pointer;text-align:left}}
.now .lbl{{font-size:11px;color:#E85A47;font-weight:700;white-space:nowrap}}
.now b{{flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.now .g{{font-family:'Barlow Condensed',sans-serif;font-size:12px;letter-spacing:.06em;color:#9C9A96;white-space:nowrap}}
.dot{{width:12px;height:12px;border-radius:50%;flex:none}}
.list{{flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:8px}}
.ghead{{appearance:none;width:100%;height:30px;border:0;border-radius:4px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;display:flex;align-items:center;gap:8px;padding:0 10px;cursor:pointer;font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.1em}}
.ghead .gn{{white-space:nowrap}}
.ghead .hint{{flex:1;min-width:0;display:flex;align-items:center;gap:6px;font:600 11px -apple-system,'Noto Sans KR',sans-serif;letter-spacing:0;color:#5C5954;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;opacity:0;transition:opacity 200ms {EASE}}}
.ghead .hint i{{width:7px;height:7px;border-radius:50%;background:#D7282F;flex:none}}
.ghead.has .hint{{opacity:1}}
.ghead .gc{{font-size:12px;color:#5C5954}}
.ghead svg{{transition:transform 200ms {EASE}}}
.ghead[aria-expanded="true"] svg{{transform:rotate(90deg)}}
.rows{{display:flex;flex-direction:column;padding-top:4px}}
.row{{appearance:none;width:100%;min-height:56px;border:0;border-left:4px solid transparent;background:transparent;color:#EDEDEB;display:flex;align-items:center;gap:12px;padding:6px 10px 6px 12px;text-align:left;font:inherit;cursor:pointer;box-sizing:border-box}}
.row:hover{{background:#201F1D}}
.row.on{{background:#3B1E1A;border-left-color:#E85A47}}
.row .th{{width:40px;height:28px;border-radius:3px;flex:none;opacity:.55}}
.row .th.plus{{opacity:1;background:#2F2D2B;display:flex;align-items:center;justify-content:center;color:#EDEDEB}}
.rt{{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}}
.rt b{{font-size:15px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.rt span{{font-size:12px;color:#8A8781}}
.ed{{font-size:11px;font-weight:700;color:#E85A47;white-space:nowrap}}
.pane{{flex:1;min-width:0;display:flex;flex-direction:column;overflow:hidden}}
.view{{flex:1;min-height:0;overflow:auto;padding:16px 20px 20px;display:flex;flex-direction:column;gap:16px}}
.vhead{{display:flex;align-items:center;gap:12px}}
.ver{{font-family:'Barlow Condensed',sans-serif;font-size:26px;font-weight:700;color:#E85A47}}
.vt{{flex:1;min-width:0;display:flex;flex-direction:column}}
.vt b{{font-size:22px}}
.vt span{{font-size:13px;color:#9C9A96}}
.acts{{display:flex;align-items:center;gap:4px}}
.cnt{{display:flex;align-items:center;gap:6px;color:#9C9A96;font-family:'Barlow Condensed',sans-serif;font-size:16px;font-weight:600;margin-right:6px}}
.ic{{width:40px;height:40px;border:0;border-radius:8px;background:transparent;color:#EDEDEB;display:flex;align-items:center;justify-content:center}}
.edit{{height:40px;margin-left:6px;padding:0 16px;border:1px solid #9C9A96;border-radius:10px;background:transparent;color:#EDEDEB;display:flex;align-items:center;gap:8px;font:700 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.edit:hover{{border-color:#EDEDEB}}
.photos{{display:flex;gap:8px;overflow-x:auto;flex:none;padding:6px 0;border-top:4px dotted #2F2D2B;border-bottom:4px dotted #2F2D2B}}
.ph{{position:relative;width:180px;height:120px;flex:none;border-radius:4px;overflow:hidden;background:#201F1D}}
.sky{{position:absolute;inset:0}}
.land{{position:absolute;left:0;right:0;bottom:0;height:38%;background:#0B0A09;opacity:.7}}
.nophoto{{font-size:12px;color:#8A8781}}
.plates{{display:grid;grid-template-columns:minmax(0,1.25fr) minmax(0,1fr) minmax(0,1.15fr);gap:12px}}
.plates.two{{grid-template-columns:1fr 1fr;align-content:start}}
.plates.two .plate:first-child{{grid-column:1/-1}}
.plate{{border:1px solid #2F2D2B;border-radius:10px;overflow:hidden;background:#131210;position:relative}}
.plate h4{{margin:0;height:28px;display:flex;align-items:center;padding:0 12px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.12em}}
.vr{{display:flex;align-items:center;justify-content:space-between;gap:10px;height:40px;padding:0 14px;border-top:1px solid #262523}}
.vr:first-child{{border-top:0}}
.vr .k{{flex:none;font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.1em;color:#9C9A96;white-space:nowrap}}
.vr .v{{min-width:0;font:700 18px 'Barlow Condensed',sans-serif;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.mini{{position:relative;height:96px;margin:4px 14px 14px;border:1px solid #2F2D2B;border-radius:6px}}
.mini .ax,.grid .ax{{position:absolute;background:#3B3936}}
.ax.x{{left:0;right:0;top:50%;height:1px}}
.ax.y{{top:0;bottom:0;left:50%;width:1px}}
.pt{{position:absolute;width:12px;height:12px;margin:-6px 0 0 -6px;border-radius:50%;background:#E85A47;box-shadow:0 0 0 3px #131210}}
.v2{{display:grid;grid-template-columns:minmax(0,1.1fr) minmax(0,1fr);gap:16px;align-items:start}}
.hero{{display:flex;flex-direction:column;gap:8px}}
.big{{position:relative;aspect-ratio:3/2;border-radius:6px;overflow:hidden;background:#201F1D}}
.big .sky{{opacity:.55}}
.photos.thumbs{{border:0;padding:0}}
.photos.thumbs .ph{{width:84px;height:56px}}
.edit-wrap{{flex:1;min-height:0;display:flex;flex-direction:column}}
.ebar{{height:56px;flex:none;display:flex;align-items:center;gap:10px;padding:0 16px;border-bottom:1px solid #262523;background:#201F1D}}
.ebar .state{{font-size:11px;font-weight:700;color:#fff;background:#B8331F;border-radius:6px;padding:4px 8px}}
.ebar b{{font-size:17px}}
.ebar .sp{{flex:1}}
.back{{width:40px;height:40px;border:1px solid #3B3936;border-radius:8px;background:transparent;color:#EDEDEB;display:flex;align-items:center;justify-content:center;cursor:pointer}}
.ghost{{height:40px;padding:0 16px;border:1px solid #3B3936;border-radius:10px;background:transparent;color:#EDEDEB;font:600 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.save{{height:40px;padding:0 18px;border:0;border-radius:10px;background:#E6E3DD;color:#131210;font:700 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.editor{{flex:1;min-height:0;overflow:auto;padding:14px;display:grid;grid-template-columns:1fr 1fr;grid-template-rows:auto auto;gap:12px;align-content:start}}
.editor .film{{grid-column:1/-1}}
.eplate{{border:1px solid #2F2D2B;border-radius:10px;overflow:hidden;background:#131210}}
.eplate h4{{margin:0;height:28px;display:flex;align-items:center;padding:0 12px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.12em}}
.eb{{display:flex;min-height:0}}
.erows{{width:280px;flex:none;border-right:1px solid #262523}}
.er{{height:38px;display:flex;align-items:center;justify-content:space-between;gap:8px;padding:0 12px;border-top:1px solid #262523;border-left:4px solid transparent}}
.er span{{flex:none;font:600 11px 'Barlow Condensed',sans-serif;letter-spacing:.1em;color:#9C9A96;white-space:nowrap}}
.er b{{min-width:0;font:700 15px 'Barlow Condensed',sans-serif;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.er.on{{background:#3B1E1A;border-left-color:#E85A47}}
.er.on span{{color:#EDEDEB}}
.fgrid{{flex:1;display:grid;grid-template-columns:repeat(auto-fill,minmax(130px,1fr));gap:4px;padding:10px;align-content:start}}
.fc{{height:34px;border-radius:8px;display:flex;align-items:center;justify-content:center;font-size:11px;font-weight:600;color:#C9C7C2;text-align:center;padding:0 6px}}
.fc.on{{background:#B8331F;color:#fff}}
.dialbox{{flex:1;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px;padding:12px}}
.dl{{font:700 14px 'Barlow Condensed',sans-serif;letter-spacing:.12em}}
.dial{{width:116px;height:116px;border-radius:50%;background:radial-gradient(circle closest-side,#F1EFEA 0 12%,#6E6B66 13% 16%,#DCD9D2 17% 80%,transparent 81%),repeating-conic-gradient(#131210 0 2deg,#CFCBC4 2deg 6deg)}}
.modes{{width:170px;flex:none;display:flex;flex-direction:column;gap:2px;padding:8px;border-right:1px solid #262523}}
.md{{height:30px;display:flex;align-items:center;padding:0 10px;border-radius:6px;font-size:11px;font-weight:600;color:#C9C7C2}}
.md.on{{background:#B8331F;color:#fff}}
.grid{{position:relative;flex:1;margin:12px;min-height:170px;border:1px solid #2F2D2B;border-radius:6px}}
.rail{{display:flex;flex-direction:column;gap:14px}}
.rplate{{border:1px solid #2F2D2B;border-radius:14px;background:#1A1917;overflow:hidden}}
.rplate .h{{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:13px;letter-spacing:.08em}}
.rplate .h span{{font-family:-apple-system,'Noto Sans KR',sans-serif;font-weight:600;font-size:11px;letter-spacing:0;color:#5C5954}}
.chips{{display:grid;grid-template-columns:1fr;gap:6px;padding:10px}}
.chip{{appearance:none;border:1px solid #2F2D2B;background:#131210;color:#C9C7C2;border-radius:9px;height:44px;font:600 13px -apple-system,'Noto Sans KR',sans-serif;display:flex;align-items:center;gap:10px;padding:0 12px;cursor:pointer}}
.chip i{{font-style:normal;font-family:'Barlow Condensed',sans-serif;font-weight:700;color:#9C9A96}}
.chip.on{{background:#B8331F;border-color:#B8331F;color:#fff}}
.chip.on i{{color:#FFD9D2}}
.chip.rec::after{{content:'권장';margin-left:auto;font-size:11px;color:#E85A47}}
.chip.on.rec::after{{color:#FFD9D2}}
.spec{{padding:4px 16px 16px;display:grid;grid-template-columns:64px 1fr;gap:8px 12px;font-size:13px;line-height:20px;color:#C9C7C2;margin:0}}
.spec dt{{color:#8A8781;font-family:'Barlow Condensed',sans-serif;letter-spacing:.06em}}
.spec dd{{margin:0}}
.spec .what{{grid-column:1/-1;color:#EDEDEB;font-size:14px;line-height:22px}}
.reset{{appearance:none;height:44px;border:1px solid #3B3936;border-radius:10px;background:transparent;color:#EDEDEB;font:600 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.same{{border:1px solid #2A2826;border-radius:14px;padding:14px 16px;font-size:13px;line-height:21px;color:#9C9A96;background:#141311}}
.same b{{color:#EDEDEB}}
.same p{{margin:0 0 8px}}
.same p:last-child{{margin:0}}
@media (max-width:1300px){{.layout{{grid-template-columns:1fr}}}}
@media (prefers-reduced-motion: reduce){{.win *{{animation:none!important;transition:none!important}}}}
{keyframes}'''

    html = f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>레시피 넓은 창 보기</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&amp;display=swap" rel="stylesheet">
<style>{css}</style>
</helmet>
<div class="page">
  <div class="top">
    <div><div class="eyebrow">RECIPE · WIDE WINDOW · VIEW FIRST</div><h1 class="title">레시피 보기 먼저<small>{{{{specV.title}}}} · {{{{specH.title}}}}</small></h1></div>
    <p class="lede">지금은 레시피 탭을 열면 바로 <b>편집 화면</b>이라 잘못 누르면 값이 바뀌고, 둘러보는 칸이 좁다. 또 카메라 없이 열면 필름 묶음이 모두 닫혀 있어 <b>왼쪽 목록에 강조 줄이 안 보인다</b>. 오른쪽에서 V·H 를 하나씩 고르고, 창 안에서 줄·묶음·[수정]·[+]를 눌러 본다.</p>
  </div>
  <div class="layout">
    <div class="win"><div class="chrome"><i></i><i></i><i></i></div>
      <div class="appbar"><span class="mk"></span><span class="st"></span>카메라 없음</div>
      <div class="ttl"><h2>레시피</h2><button type="button" class="tb" aria-label="가져오기">{icon('down')}</button><button type="button" class="tb out" aria-label="새 레시피" onClick="{{{{newDraft}}}}">{icon('plus')}</button></div>
      <div class="frame {{{{stageCls}}}}">{side}{pane}</div>
      <div class="nav"><span class="on">레시피</span><span>세트</span><span>카메라</span><span>사진</span></div>
    </div>
    <div class="rail">
      <div class="rplate"><div class="h">VIEW · EDIT<span>보기와 수정</span></div>{chips_v}
        <dl class="spec"><dd class="what">{{{{specV.what}}}}</dd><dt>좋은 점</dt><dd>{{{{specV.good}}}}</dd><dt>아쉬운 점</dt><dd>{{{{specV.bad}}}}</dd></dl></div>
      <div class="rplate"><div class="h">LIST MARK<span>목록에서 보는 레시피 표시</span></div>{chips_h}
        <dl class="spec"><dd class="what">{{{{specH.what}}}}</dd><dt>좋은 점</dt><dd>{{{{specH.good}}}}</dd><dt>아쉬운 점</dt><dd>{{{{specH.bad}}}}</dd></dl></div>
      <button type="button" class="reset" onClick="{{{{reset}}}}">처음 연 상태로 (도쿄 밤 · ETERNA 묶음 닫힘)</button>
      <div class="same"><p><b>세 안 모두 같은 것</b> · 탭을 열면 편집이 아니라 보기. 편집은 [수정]으로만 들어가고, 새 레시피([+])는 바로 수정으로 열린다. 수정 중인 레시피 줄에는 "수정 중"이 붙는다.</p><p><b>사진 칸</b> · 보기 칸 사진을 키우려면 사진 해상도·회전 고침이 같이 가야 한다(지금은 카메라가 사진 안에 넣은 작은 그림을 늘려 보여 줌).</p></div>
    </div>
  </div>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":1000}}}}'>
const DATA = {data};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const v = st.v || 'V1', h = st.h || 'H1', tick = st.tick || 0;
    const sel = st.sel || DATA.first, editing = !!st.editing, draft = !!st.draft;
    const opened = st.opened || [], closed = st.closed || [], flash = st.flash ?? true;
    const go = (patch) => this.setState({{ ...patch, tick: tick + 1 }});
    const byId = {{}};
    DATA.recipes.forEach((r) => {{ byId[r.id] = r; }});
    const cur = byId[sel];
    const groups = DATA.groups.map((g) => {{
      const has = g.ids.includes(sel) && !draft;
      const auto = h === 'H1' && has && !closed.includes(g.g);
      const open = opened.includes(g.g) || auto;
      const mark = has && !open && h !== 'H3';
      const toggle = () => {{
        if (open) go({{ opened: opened.filter((x) => x !== g.g), closed: [...closed, g.g], flash: false }});
        else go({{ opened: [...opened, g.g], closed: closed.filter((x) => x !== g.g), flash: false }});
      }};
      return {{
        g: g.g, count: g.ids.length, open, exp: open ? 'true' : 'false', toggle,
        cls: mark ? 'has' : '', hint: mark ? cur.name : '',
        rows: g.ids.map((id) => {{
          const r = byId[id], on = id === sel && !draft;
          return {{
            name: r.name, ver: r.ver, tags: r.tags, color: r.color, on: on ? 'true' : 'false',
            editing: on && editing,
            cls: [on ? 'on' : '', on && flash ? 'flash' : ''].join(' '),
            pick: () => go({{ sel: id, editing: false, draft: false, closed: [], flash: false }}),
          }};
        }}),
      }};
    }});
    const p = {{
      ...cur, hasPhotos: cur.n > 0, noPhotos: cur.n === 0,
      groupShort: cur.group,
    }};
    const editingNow = editing || draft;
    if (draft) {{ p.name = '새 레시피'; p.ver = 1; p.groupShort = '저장 전'; }}
    const sideCls = editingNow ? (v === 'V3' ? 'gone' : 'dim') : (v === 'V2' ? 'narrow' : '');
    return {{
      groups, p, draft, editing: editingNow, showView: !editingNow,
      isV2: v === 'V2', notV2: v !== 'V2', isV3: v === 'V3', isH3: h === 'H3',
      sideCls, viewCls: '', edCls: v === 'V3' ? 'full' : '',
      stageCls: 'p' + (tick % 2),
      specV: DATA.specV[v], specH: DATA.specH[h],
      startEdit: () => go({{ editing: true, flash: false }}),
      cancel: () => go({{ editing: false, draft: false, flash: false }}),
      newDraft: () => go({{ draft: true, editing: true, flash: false }}),
      locate: () => go({{ opened: [...opened, cur.group], closed: closed.filter((x) => x !== cur.group), flash: true }}),
      reset: () => go({{ sel: DATA.first, editing: false, draft: false, opened: [], closed: [], flash: true }}),
      modesV: DATA.modesV.map((o) => ({{ ...o, cls: [o.k === v ? 'on' : '', o.k === 'V1' ? 'rec' : ''].join(' '), pick: () => go({{ v: o.k, flash: false }}) }})),
      modesH: DATA.modesH.map((o) => ({{ ...o, cls: [o.k === h ? 'on' : '', o.k === 'H1' ? 'rec' : ''].join(' '), pick: () => go({{ h: o.k, opened: [], closed: [], flash: true }}) }})),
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
    with open(os.path.join(sys.argv[1], 'RecipeView.dc.html'), 'w') as f:
        f.write(html)
    print('ok', len(html))
