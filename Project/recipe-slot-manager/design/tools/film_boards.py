"""Builds the three S1 film-canister boards: lettering, colour, selection."""
import sys, os

BAR = 'Barlow Condensed'
SILVER = '#DCD9D2'; CELL_EDGE = '#8F8B85'; BODY = '#2F2D2B'; RED = '#E85A47'
P = '#3F6FA8'; V = '#C8553D'; A = '#B85C7A'; E = '#3E8A8A'
SETS = [('도쿄 밤 산책', [P, V, A, E, None, None, None]),
        ('카페 투어', [E, V, None, None, None, None, None]),
        ('여행 기본', ['#D9B44A', '#D98A3A', V, A, '#7C5A9E', P, E]),
        ('흑백 거리', ['#D6D6D6', '#8A8A8A', '#4A4A4A', None, None, None, None])]
LONG = ('여름 휴가 제주 기본 세트', [V, '#D98A3A', None, None, None, None, None])


# --- colour maths (OKLab tones, WCAG contrast) ---
def lin(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def unlin(c):
    c = 12.92 * c if c <= 0.0031308 else 1.055 * (max(c, 0) ** (1 / 2.4)) - 0.055
    return max(0, min(255, round(c * 255)))


def rgb(h):
    return [int(h[i:i + 2], 16) for i in (1, 3, 5)]


def cbrt(x):
    return x ** (1 / 3) if x >= 0 else -((-x) ** (1 / 3))


def to_lab(h):
    r, g, b = [lin(v) for v in rgb(h)]
    l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


def to_hex(L, a, b):
    l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
    g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
    bb = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    return '#%02X%02X%02X' % (unlin(r), unlin(g), unlin(bb))


def tone(h, L, chroma=1.0):
    _, a, b = to_lab(h)
    return to_hex(L, a * chroma, b * chroma)


def lum(h):
    r, g, b = [lin(v) for v in rgb(h)]
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(x, y):
    a, b = sorted([lum(x), lum(y)], reverse=True)
    return (a + 0.05) / (b + 0.05)


assert to_hex(*to_lab('#3E8A8A')) == '#3E8A8A'
assert abs(contrast('#FFFFFF', '#000000') - 21) < 0.01


def filled(cols):
    return sum(1 for c in cols if c)


def first(cols):
    return next((c for c in cols if c), '#8A8A8A')


def short(name, n):
    return name if len(name) <= n else name[:n - 1] + '…'


# --- the S1 flat canister ---
def body_fill(cols, color):
    if color == 'C2':
        return tone(first(cols), 0.32, 0.55)
    return BODY


def cap_fill(cols, color):
    return tone(first(cols), 0.72, 0.9) if color == 'C3' else SILVER


def cells(cols, color, cls=''):
    sw = (60 - 1.2 * 6) / 7
    out = ''
    for i, c in enumerate(cols):
        x = 20 + i * (sw + 1.2)
        if c:
            out += f'<rect class="cell{cls}" style="--i:{i}" x="{x:.2f}" y="90" width="{sw:.2f}" height="12" rx="1" fill="{c}" stroke="{CELL_EDGE}" stroke-width=".8"/>'
        else:
            out += f'<rect x="{x + .5:.2f}" y="90.5" width="{sw - 1:.2f}" height="11" rx="1" fill="none" stroke="#5E5C59" stroke-width="1"/>'
    return out


def stripes(cols):
    w = 72 / 7
    return ''.join(
        f'<rect x="{14 + i * w:.2f}" y="21" width="{w + .3:.2f}" height="102" fill="{tone(c, 0.34, 0.6) if c else BODY}"/>'
        for i, c in enumerate(cols))


def lettering(name, cols, letter, color):
    n = filled(cols)
    num = 'font-variant-numeric:tabular-nums'
    dark = body_fill(cols, color)
    if letter == 'T1':
        return (f'<text x="22" y="74" style="{num}" font-family="{BAR}" font-weight="700" font-size="34" fill="#EDEDEB">'
                f'{n}<tspan font-size="11" fill="#9C9A96">/7</tspan></text>')
    if letter == 'T2':
        chars = list(short(name.replace(' ', ''), 6))
        col = ''.join(f'<text x="27" y="{36 + i * 11}" text-anchor="middle" font-family="Noto Sans KR,sans-serif" font-weight="700" font-size="10" fill="#EDEDEB">{ch}</text>' for i, ch in enumerate(chars))
        return col + (f'<text x="80" y="84" text-anchor="end" style="{num}" font-family="{BAR}" font-weight="700" font-size="22" fill="#EDEDEB">'
                      f'{n}<tspan font-size="9" fill="#9C9A96">/7</tspan></text>')
    if letter == 'T3':
        return (f'<rect x="14" y="30" width="72" height="22" fill="{SILVER}"/>'
                f'<text x="20" y="44.5" font-family="Noto Sans KR,sans-serif" font-weight="700" font-size="9.5" fill="#131210">{short(name, 7)}</text>'
                f'<text x="22" y="80" style="{num}" font-family="{BAR}" font-weight="700" font-size="28" fill="#EDEDEB">{n}<tspan font-size="10" fill="#9C9A96">/7</tspan></text>')
    # T4: engraved. Darker than the body with a faint lower highlight, so it reads as cut in.
    deep = tone(dark, max(to_lab(dark)[0] - 0.08, 0.12)) if dark != BODY else '#1C1B19'
    hi = 'rgba(255,255,255,.16)'
    def cut(x, y, txt, size, fam, weight, anchor='start', extra=''):
        return (f'<text x="{x}" y="{y + .9}" text-anchor="{anchor}" style="{extra}" font-family="{fam}" font-weight="{weight}" font-size="{size}" fill="{hi}">{txt}</text>'
                f'<text x="{x}" y="{y}" text-anchor="{anchor}" style="{extra}" font-family="{fam}" font-weight="{weight}" font-size="{size}" fill="{deep}">{txt}</text>')
    return (cut(20, 36, 'SET 01', 6.5, BAR, 600, extra='letter-spacing:.05em')
            + cut(20, 50, short(name, 7), 9.5, 'Noto Sans KR,sans-serif', 800)
            + cut(20, 82, f'{n}/7', 30, BAR, 700, extra=num))


def can(name, cols, w, letter='T1', color='C1', sel=False, small=False, cls='', led_cls=''):
    body = stripes(cols) if color == 'C4' else f'<rect x="14" y="21" width="72" height="102" fill="{body_fill(cols, color)}"/>'
    cap = cap_fill(cols, color)
    nub = tone(cap, to_lab(cap)[0] - 0.22) if color == 'C3' else '#9C9A96'
    text = '' if small else lettering(name, cols, letter, color)
    edge = f'<rect class="edge" x="14" y="21" width="72" height="102" fill="none" stroke="{RED}" stroke-width="2"/>' if sel else ''
    led = f'<circle class="led{led_cls}" cx="78" cy="15.5" r="2.4" fill="{RED}"/>' if sel else ''
    return (f'<svg class="can{cls}" width="{w}" height="{w * 1.4:.0f}" viewBox="0 0 100 140" role="img" aria-label="{name} {filled(cols)}/7">'
            f'<ellipse class="floor" cx="50" cy="137" rx="38" ry="2.5" fill="#000" opacity=".45"/>'
            f'<g class="lift"><rect x="40" y="2" width="20" height="9" rx="2" fill="{nub}"/>'
            f'<rect x="10" y="10" width="80" height="11" rx="3.5" fill="{cap}"/>{led}'
            f'{body}{edge}{text}{cells(cols, color)}'
            f'<rect x="86" y="44" width="4" height="56" fill="#131210"/>'
            f'<rect class="tongue" x="90" y="52" width="7" height="20" rx="2" fill="#5E5C59"/>'
            f'<rect x="10" y="123" width="80" height="11" rx="3.5" fill="{cap}"/></g></svg>')


# --- page shell ---
BASE_CSS = '''
body{margin:0;background:#131210;word-break:keep-all;overflow-wrap:break-word}
.page{max-width:1920px;margin:0 auto;padding:32px 40px 56px;box-sizing:border-box;color:#EDEDEB;font-family:-apple-system,'Noto Sans KR',sans-serif}
.h1{display:flex;align-items:baseline;gap:16px;flex-wrap:wrap;margin-bottom:6px}
.h1 b{font-family:'Barlow Condensed',sans-serif;font-size:34px;font-weight:700;letter-spacing:2px}
.h1 span{font-size:15px;color:#9C9A96}
.h1 .st{color:#E85A47;font-weight:700}
.why{font-size:14px;color:#C9C7C2;margin:10px 0 18px;line-height:22px;max-width:1500px}
.why b{color:#EDEDEB}
.why code{font-size:13px}
.rules{align-items:start;display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:10px;margin:0 0 24px}
.rules div{border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;padding:10px 14px;font-size:13px;line-height:20px;color:#C9C7C2}
.rules b{display:block;color:#EDEDEB}
.opts{display:grid;grid-template-columns:repeat(auto-fill,minmax(860px,1fr));gap:28px}
.opt{display:flex;flex-direction:column;gap:12px}
.tag{display:flex;align-items:center;gap:10px;font-size:17px;font-weight:700}
.tag i{font-style:normal;font-family:'Barlow Condensed',sans-serif;font-size:18px;min-width:30px;padding:0 8px;box-sizing:border-box;height:28px;border-radius:8px;background:#2F2D2B;display:flex;align-items:center;justify-content:center}
.tag.rec i{background:#E85A47;color:#fff}
.tag em{font-style:normal;font-size:12px;font-weight:600;border-radius:999px;padding:2px 10px;color:#E85A47;border:1px solid #E85A47}
.stage{border:1px solid #3B3936;border-radius:14px;background:#131210;padding:24px;box-sizing:border-box}
.trio{display:flex;gap:36px;align-items:flex-end;flex-wrap:wrap}
.fig{display:flex;flex-direction:column;align-items:center;gap:6px;margin:0}
.fig span{font-size:11px;color:#9C9A96}
.can{display:block;overflow:visible}
.note{font-size:13px;line-height:20px;color:#9C9A96}
.note b{color:#C9C7C2;font-weight:600}
.spec{display:grid;grid-template-columns:auto 1fr;gap:4px 14px;font-size:12.5px;line-height:19px;color:#C9C7C2;border-top:1px solid #262523;padding-top:10px}
.spec dt{color:#9C9A96;font-family:'Barlow Condensed',sans-serif;letter-spacing:.05em}
.spec dd{margin:0}
.ok{color:#3FB27F}.bad{color:#E85A47}
.src{font-size:12px;color:#6E6C68;margin-top:18px}
'''


def page(title, sub, why, rules, cards, extra_css='', height=1500):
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
<style>{BASE_CSS}{extra_css}</style>
</helmet>
<div class="page">
  <div class="h1"><b>{title}</b><span class="st">검토 중 · 고를 것</span><span>{sub}</span></div>
  <div class="why">{why}</div>
  <div class="rules">{rules}</div>
  <div class="opts">{cards}</div>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":{height}}}}}'>
class Component extends DCLogic {{
  renderVals() {{
    return {{}};
  }}
}}
</script>
</body>
</html>
'''


def card(code, title, rec, body, note, spec):
    badge = '<em>권장</em>' if rec else ''
    rows = ''.join(f'<dt>{k}</dt><dd>{v}</dd>' for k, v in spec)
    return (f'<div class="opt"><div class="tag{" rec" if rec else ""}"><i>{code}</i>{title}{badge}</div>'
            f'<div class="stage">{body}</div><div class="note">{note}</div><dl class="spec">{rows}</dl></div>')


def fig(svg, label):
    return f'<figure class="fig">{svg}<span>{label}</span></figure>'


# ===== page 1: lettering =====
LETTERS = [
    ('T1', '숫자만', True, '찬 슬롯 수만 크게. 이름은 통 밖(선반 아래·줄 안)에 둔다.',
     [('위계', '숫자 34 · 굵기 700 하나'), ('숫자', 'tabular-nums 로 4→5 가 바뀌어도 폭 그대로'), ('긴 이름', '통에 이름이 없어 문제 없음')]),
    ('T2', '세로쓰기 이름', False, '필름 통에 세로로 찍힌 이름처럼 한 글자씩 위에서 아래로. 숫자는 오른쪽 아래 작게.',
     [('위계', '이름 10/700 → 숫자 22/700'), ('긴 이름', '6자 넘으면 5자 + …'), ('주의', '한글 세로쓰기는 띄어쓰기가 없어져 이름이 길면 읽기 어렵다')]),
    ('T3', '실버 라벨 띠', False, '몸체 위쪽에 실버 띠를 한 줄 두르고 이름을 검게. 앱의 실버 판 머리와 같은 말투.',
     [('위계', '이름 9.5/700 → 숫자 28/700'), ('긴 이름', '7자 넘으면 6자 + …'), ('대비', f'검은 글씨 / 실버 띠 {contrast("#131210", SILVER):.1f}:1')]),
    ('T4', '음각', False, '글자를 몸체보다 어둡게 파고 아래쪽에 옅은 빛 한 줄. 색 없이 "새긴" 느낌만.',
     [('위계', 'SET 6.5(대문자, 자간 .05em) → 이름 9.5 → 숫자 30'), ('긴 이름', '7자 넘으면 6자 + …'), ('주의', f'대비가 낮아({contrast("#1C1B19", BODY):.1f}:1) 정보가 아닌 장식으로만 쓸 수 있다. 숫자는 통 밖에도 같이 써야 한다')]),
]


def letters_page():
    cards_html = ''
    for code, title, rec, note, spec in LETTERS:
        name, cols = SETS[0]
        body = ('<div class="trio">'
                + fig(can(name, cols, 150, code, sel=True), '150 · 고른 통')
                + fig(can(SETS[2][0], SETS[2][1], 96, code), '96 · ' + SETS[2][0])
                + fig(can(LONG[0], LONG[1], 96, code), '96 · 긴 이름')
                + fig(can(name, cols, 30, code, small=True), '30 · 글자 없음')
                + '</div>')
        cards_html += card(code, title, rec, body, note, spec)
    rules = ('<div><b>글꼴은 둘만</b>숫자·영문 Barlow Condensed, 한글 Noto Sans KR. 새 글꼴을 들이지 않는다</div>'
             '<div><b>숫자는 고정폭</b>찬 수가 바뀌어도 자리가 흔들리지 않게 tabular-nums</div>'
             '<div><b>작은 대문자는 자간</b>14px 이하 대문자 라벨은 .05em, 18px 아래는 굵기 400 이상</div>'
             '<div><b>잘리면 돌아갈 길</b>긴 이름은 … 로 자르고, 통 아래·줄 안에는 전체 이름을 둔다</div>')
    why = ('S1 평면 실루엣 위에 무엇을 어떻게 새길지 네 가지. 기준은 <code>better-typography</code> 스킬(jakubkrehel/skills, 설치 47K)의 '
           '<b>글꼴 수 줄이기 · 굵기와 크기로 위계 · 바뀌는 숫자는 고정폭 · 잘린 글자는 돌아갈 길</b>을 따랐다. 30 크기(휴대폰 줄)에서는 모두 글자를 뺀다.')
    return page('필름 통 · 글자 각인', 'S1 평면 실루엣 확정(2026-11-27) · 통에 새길 글자 네 가지', why, rules, cards_html, height=1700)


# ===== page 2: colour =====
COLORS = [
    ('C1', '몸체는 판 색, 색은 일곱 칸에만', True, '지금 S1 그대로. 레시피 색은 일곱 칸에만, 빈 칸은 테두리만.'),
    ('C2', '몸체를 첫 레시피 색의 어두운 톤으로', False, '세트마다 몸체 색이 달라 선반에서 구별이 쉽다. 첫 번째 찬 슬롯의 색을 어둡고 탁하게(밝기 32) 깐다.'),
    ('C3', '뚜껑만 색', False, '몸체는 그대로, 위아래 뚜껑을 첫 레시피 색의 밝은 톤으로. 뚜껑 색을 맞춘 실제 필름 통에서 가져왔다.'),
    ('C4', '몸체를 일곱 줄 세로 띠로', False, '몸체 전체를 C1–C7 레시피 색의 어두운 톤 일곱 줄로 나눈다. 가장 화려하다.'),
]


def color_spec(code):
    rows = []
    worst_text, worst_cell = 99, 99
    for _, cols in SETS:
        b = body_fill(cols, code) if code != 'C4' else min((tone(c, 0.34, 0.6) if c else BODY for c in cols), key=lum, default=BODY)
        bodies = [tone(c, 0.34, 0.6) if c else BODY for c in cols] if code == 'C4' else [b]
        worst_text = min(worst_text, min(contrast('#EDEDEB', x) for x in bodies))
        for i, c in enumerate(cols):
            if c:
                behind = bodies[i] if code == 'C4' else b
                worst_cell = min(worst_cell, contrast(c, behind))
    edge = min(contrast(CELL_EDGE, x) for _, cols in SETS for x in ([tone(c, 0.34, 0.6) if c else BODY for c in cols] if code == 'C4' else [body_fill(cols, code)]))
    t = 'ok' if worst_text >= 4.5 else 'bad'
    c = 'ok' if edge >= 3 else 'bad'
    rows.append(('숫자 대비', f'<span class="{t}">가장 낮은 세트 {worst_text:.1f}:1</span> (글자 기준 4.5:1)'))
    rows.append(('칸 대비', f'색 자체는 가장 낮은 칸 {worst_cell:.1f}:1 → <span class="{c}">칸 테두리 {edge:.1f}:1</span> (부품 기준 3:1)'))
    rows.append(('색만으로?', '아님. 빈 칸은 테두리 모양으로도 다르다'))
    return rows, worst_cell


def scale_strip(h):
    Ls = [0.92, 0.82, 0.72, 0.62, 0.52, 0.42, 0.32, 0.24]
    return '<div class="scale">' + ''.join(f'<i style="background:{tone(h, L)}" title="{L}"></i>' for L in Ls) + '</div>'


def colors_page():
    cards_html = ''
    for code, title, rec, note in COLORS:
        shelf = ''.join(fig(can(n, c, 96, 'T1', code, sel=(i == 0)), n) for i, (n, c) in enumerate(SETS))
        body = '<div class="trio">' + shelf + fig(can(SETS[0][0], SETS[0][1], 30, 'T1', code, small=True), '30') + '</div>'
        spec, worst_cell = color_spec(code)
        extra = ' 몸체와 밝기가 비슷한 색(흑백 세트의 진한 회색 등)도 보이도록 찬 칸에 얇은 밝은 테두리를 둘렀다.' if worst_cell < 3 else ''
        cards_html += card(code, title, rec, body, note + extra, spec)
    scales = ''.join(f'<div class="sc"><span>{n}</span>{scale_strip(h)}</div>' for n, h in (('PROVIA', P), ('Velvia', V), ('ASTIA', A), ('ETERNA', E)))
    rules = ('<div><b>톤 단계</b>레시피 색 하나로 밝기 여덟 단계를 만들고(OKLab), 몸체는 32, 뚜껑은 72 단계만 쓴다' + scales + '</div>'
             '<div><b>대비</b>흰 숫자는 몸체와 4.5:1, 색 칸은 바로 뒤 색과 3:1 이상. 각 안 아래에 계산값</div>'
             '<div><b>색만으로 말하지 않기</b>빈 슬롯은 색이 없을 뿐 아니라 테두리 모양으로도 보인다</div>'
             '<div><b>앱 색과의 관계</b>빨강(#E85A47)은 고름 표시에만. 레시피 색이 빨강이어도 고름 표시와 겹치지 않게 테두리로 표시</div>')
    why = ('같은 S1 통에 색을 어디까지 칠할지 네 가지. 기준은 <code>color-system</code> 스킬(owl-listener/designer-skills, 설치 3.1K)의 '
           '<b>톤 단계로 색 쓰기 · 글자 4.5:1, 부품 3:1 대비 · 색만으로 뜻을 전하지 않기</b>. 대비 값은 보드를 만들 때 계산했다.')
    css = '.scale{display:flex;gap:2px;margin-top:6px}.scale i{flex:1;height:12px;border-radius:2px}.sc{display:flex;align-items:center;gap:8px;margin-top:4px}.sc span{width:54px;font-family:"Barlow Condensed",sans-serif;font-size:11px;color:#9C9A96}.sc .scale{flex:1;margin:0}'
    return page('필름 통 · 색', 'S1 평면 실루엣 · 색을 칠하는 곳 네 가지', why, rules, cards_html, css, height=1650)


# ===== page 3: selection =====
SELECT_CSS = '''
.can .lift,.can .edge,.can .led,.can .floor,.can .tongue,.can .cell{transform-box:fill-box}
@keyframes a1-lift{0%,8%{transform:translateY(0)}16%,78%{transform:translateY(-7px)}88%,100%{transform:translateY(0)}}
@keyframes a1-floor{0%,8%{transform:scaleX(1);opacity:.45}16%,78%{transform:scaleX(.8);opacity:.25}88%,100%{transform:scaleX(1);opacity:.45}}
@keyframes edge-in{0%,8%{opacity:0}13%,80%{opacity:1}86%,100%{opacity:0}}
@keyframes a2-led{0%,8%{opacity:0;transform:scale(1)}11%{opacity:1;transform:scale(1.7)}16%,80%{opacity:1;transform:scale(1)}86%,100%{opacity:0}}
@keyframes a2-glow{0%,8%{opacity:0;transform:scale(.6)}12%{opacity:.6;transform:scale(1.6)}22%,100%{opacity:0;transform:scale(2)}}
@keyframes a3-tongue{0%,8%{transform:translateX(0)}18%,78%{transform:translateX(8px)}88%,100%{transform:translateX(0)}}
@keyframes a3-cell{0%,8%{opacity:.25}14%,80%{opacity:1}88%,100%{opacity:.25}}
@keyframes a4-open{0%,10%{clip-path:inset(0 0 100% 0)}28%,78%{clip-path:inset(0 0 0 0)}92%,100%{clip-path:inset(0 0 100% 0)}}
@keyframes a4-row{0%,10%{border-color:#2F2D2B}14%,80%{border-color:#E85A47}88%,100%{border-color:#2F2D2B}}
.a1 .sel .lift{animation:a1-lift 2.4s cubic-bezier(.22,1,.36,1) infinite}
.a1 .sel .floor{transform-origin:center;animation:a1-floor 2.4s cubic-bezier(.22,1,.36,1) infinite}
.a1 .edge,.a2 .edge,.a3 .edge{animation:edge-in 2.4s linear infinite;opacity:0}
.a2 .led{transform-origin:center;animation:a2-led 2.4s cubic-bezier(.34,1.56,.64,1) infinite;opacity:0}
.a2 .glow{transform-origin:center;animation:a2-glow 2.4s ease-out infinite;opacity:0}
.a3 .sel .tongue{animation:a3-tongue 2.4s cubic-bezier(.22,1,.36,1) infinite}
.a3 .sel .cell{animation:a3-cell 2.4s linear infinite;animation-delay:calc(var(--i) * 40ms);opacity:.25}
.phone{width:360px;border:1px solid #3B3936;border-radius:26px;padding:14px;box-sizing:border-box;display:flex;flex-direction:column;gap:6px;background:#131210}
.row{display:flex;align-items:center;gap:12px;border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;padding:6px 14px;position:relative;z-index:1}
.row .mid{flex:1;display:flex;flex-direction:column}
.row .mid b{font-size:14px}
.row .mid span{font-family:'Barlow Condensed',sans-serif;font-size:11px;letter-spacing:.05em;color:#6E6C68}
.row .cnt{font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:22px;font-variant-numeric:tabular-nums}
.row .cnt small{font-size:12px;color:#9C9A96}
.a4 .row.go{animation:a4-row 2.4s linear infinite}
.open{border:1px solid #2F2D2B;border-top:0;border-radius:0 0 12px 12px;margin-top:-14px;padding-top:8px;background:#1A1917;overflow:hidden}
.a4 .open{animation:a4-open 2.4s cubic-bezier(.22,1,.36,1) infinite}
.sr{height:30px;display:flex;align-items:center;gap:10px;padding:0 12px 0 0;font-size:12.5px;border-top:1px solid #262523}
.sr .c{width:4px;align-self:stretch;background:var(--c,transparent)}
.sr .n{font-family:'Barlow Condensed',sans-serif;font-weight:700;color:#9C9A96;width:20px}
.sr.e{color:#5E5C59}
@media (prefers-reduced-motion: reduce){
  .loop *,.loop .lift{animation:none!important}
  .loop .edge,.loop .led,.loop .cell{opacity:1!important}
  .a4 .open{clip-path:none}
}
.legend{font-size:12px;color:#6E6C68;margin-top:10px}
'''

SELECTS = [
    ('A1', '들어 올림', False, 'a1', '누른 통이 7px 위로 떠오르고 바닥 그림자가 줄어든다. 빨간 테두리는 함께 켜진다.',
     [('트리거', '통을 누름(선반·목록 공통)'), ('시간', '오름 180ms · 내림 200ms(AppMotion.press·release 단계)'), ('곡선', 'AppMotion.ease'),
      ('빈도', '세트 고르기는 하루 여러 번 → 짧고 조용하게. 통과'), ('줄인 움직임', '떠오름 없이 테두리만 켜짐')]),
    ('A2', '뚜껑 점등', True, 'a2', '움직임 없이 뚜껑의 빨간 점이 한 번 튀며 켜지고, 테두리가 함께 켜진다. 지금 앱의 켜짐 표시(슬롯 점·연결 점)와 같은 말.',
     [('트리거', '통을 누름'), ('시간', '점 120ms(AppMotion.press) · 빛 퍼짐 200ms'), ('곡선', '점은 AppMotion.spring, 빛은 감속'),
      ('빈도', '자주 눌러도 거슬리지 않는 가장 작은 피드백. 통과'), ('줄인 움직임', '튀는 것 없이 점·테두리만 켜짐')]),
    ('A3', '필름 당김', False, 'a3', '필름 끝이 8px 밖으로 나오고, 일곱 칸이 C1 부터 차례로 켜진다(칸 사이 40ms, 연결 대기 화면의 점등 순서와 같은 말).',
     [('트리거', '통을 누름'), ('시간', '끝 나옴 240ms + 칸 일곱 개 40ms 간격 = 약 520ms'), ('곡선', 'AppMotion.ease, 간격은 AppMotion.stagger'),
      ('빈도', '자주 쓰기엔 길다. 세트 편집을 처음 열 때만 쓰는 것을 권함'), ('줄인 움직임', '모든 칸이 한 번에 켜짐')]),
    ('A4', '휴대폰: 줄이 펼쳐짐 (M1)', False, 'a4', '휴대폰에서는 고른 줄 아래로 슬롯 일곱 줄이 위에서부터 드러난다(이미 정한 M1 의 펼침). 줄 테두리가 먼저 켜지고 이어서 펼쳐진다.',
     [('트리거', '줄을 누름'), ('시간', '테두리 120ms → 펼침 440ms(AppMotion.open)'), ('곡선', 'AppMotion.ease, 잘라 보이기(clip)라 아래 줄이 튀지 않음'),
      ('빈도', '펼침은 내용이 바뀌는 큰 일이라 길어도 됨. 통과'), ('줄인 움직임', '바로 펼친 상태로')]),
]


def select_page():
    cards_html = ''
    for code, title, rec, cls, note, spec in SELECTS:
        if cls == 'a4':
            name, cols = SETS[0]
            rows = ''.join(
                f'<div class="sr{"" if c else " e"}" style="--c:{c or "transparent"}"><span class="c"></span><span class="n">C{i + 1}</span>{["Recipe 1", "Recipe 2", "Recipe 3", "CAFE-ETERNA"][i] if c else "비워 둠"}</div>'
                for i, c in enumerate(cols))
            body = (f'<div class="loop {cls}"><div class="phone">'
                    f'<div class="row go">{can(name, cols, 30, small=True)}<div class="mid"><b>{name}</b><span>SET 01</span></div><span class="cnt">4<small>/7</small></span></div>'
                    f'<div class="open">{rows}</div>'
                    f'<div class="row">{can(SETS[1][0], SETS[1][1], 30, small=True)}<div class="mid"><b>{SETS[1][0]}</b><span>SET 02</span></div><span class="cnt">2<small>/7</small></span></div>'
                    f'</div></div>')
        else:
            items = ''
            for i, (n, c) in enumerate(SETS[:3]):
                svg = can(n, c, 120, sel=(i == 1), cls=' sel' if i == 1 else '')
                if cls == 'a2' and i == 1:
                    svg = svg.replace('<circle class="led"', '<circle class="glow" cx="78" cy="15.5" r="4" fill="#E85A47"/><circle class="led"')
                items += fig(svg, n + (' · 누름' if i == 1 else ''))
            body = f'<div class="loop {cls}"><div class="trio">{items}</div></div>'
        cards_html += card(code, title, rec, body, note, spec)
    rules = ('<div><b>빈도 먼저</b>세트 고르기는 하루 여러 번 → 짧고 조용하게(300ms 안). 큰 움직임은 드문 일에만</div>'
             '<div><b>100ms 안에 반응</b>누르자마자 무언가 켜져야 한다. 그다음 움직임이 따라온다</div>'
             '<div><b>있는 것을 움직이기</b>새 요소(토스트·배지)를 띄우지 않고 통·뚜껑 점·테두리를 움직인다</div>'
             '<div><b>앱 움직임 값만</b>press 120 · release 200 · move 300 · open 440, 곡선 ease · spring, 줄인 움직임 설정이면 모두 끈다</div>')
    why = ('통을 눌렀을 때의 효과 네 가지. 보드에서는 2.4초마다 다시 재생된다. 기준은 <code>design-motion-principles</code> 스킬(kylezantos, 설치 15K)의 '
           '<b>빈도로 움직임 크기 정하기</b>와 <code>microinteractions</code> 스킬(wondelai, 설치 7.8K)의 <b>100ms 안 반응 · 있는 요소를 움직이기 · 일의 크기에 맞춘 피드백</b>.')
    return page('필름 통 · 고를 때', 'S1 평면 실루엣 · 선택 효과와 움직임 네 가지', why, rules, cards_html, SELECT_CSS, height=1500)


if __name__ == '__main__':
    OUT = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    for fname, fn in (('FilmLetters.dc.html', letters_page), ('FilmColors.dc.html', colors_page), ('FilmSelect.dc.html', select_page)):
        with open(os.path.join(OUT, fname), 'w') as f:
            f.write(fn())
    print('ok')
