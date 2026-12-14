"""Builds the Bluetooth backup screen proposals T1-T4 (2026-12-14, phase 7a)
as two boards.

  BtEntry  T1 where the Bluetooth entry sits (and the last backup),
           T2 how the progress is shown (interactive: step through it)
  BtEnd    T3 the pairing moment, T4 how it ends (success, each failure)

"Now" is a real capture of the app on a 412x900 phone (test/capture,
`camera bluetooth*`, run with a fake camera), copied next to the boards
as bt/*.png. Proposals are drawn at the same size over parts of those
captures. App text uses only token colours and sizes.
Shares the drawing helpers of wide_choices.py and ux_next.py.

With --index, also adds the page "bluetooth", the two boards and the
title note to <canvas dir>/canvas.json, keeping every other key, and opens
the canvas on that page.

Usage:
    python3 tools/bluetooth_flow.py <canvas dir> <capture dir> [--index]
"""
import json
import os
import sys

from PIL import Image

from ux_next import MORE_CSS, fig, section
from wide_choices import C, CSS, ICON

ICON.update({
    'bt': '<path d="M72 80l112 96-56 48V32l56 48L72 176"/>',
    'check': '<path d="M40 136l56 56 120-120"/>',
    'warn': '<circle cx="128" cy="128" r="96"/><path d="M128 80v56"/><circle cx="128" cy="172" r="8" fill="currentColor"/>',
    'usb': '<path d="M128 24v176M128 200a20 20 0 1 0 0 1M128 64l-48 48v24M128 96l48 32v16M68 136h24v24H68zM168 144h16"/>',
    'chev': '<path d="M96 48l80 80-80 80"/>',
    'phone': '<rect x="72" y="24" width="112" height="208" rx="16"/><path d="M112 200h32"/>',
    'cam': '<path d="M208 208H48a16 16 0 0 1-16-16V80a16 16 0 0 1 16-16h32l16-24h64l16 24h32a16 16 0 0 1 16 16v112a16 16 0 0 1-16 16Z"/><circle cx="128" cy="132" r="36"/>',
})


def icon(name, size=20):
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 256 256" aria-hidden="true" fill="none" '
            f'stroke="currentColor" stroke-width="16" stroke-linecap="round" stroke-linejoin="round">{ICON[name]}</svg>')


# (file in bt/, capture, crop box or None)
SHOTS = {
    'entry': ('bt-412-entry.png', None),
    'searching': ('bt-412-searching.png', None),
    'failed': ('bt-412-failed.png', None),
    'receiving': ('bt-412-receiving.png', None),
    'top': ('bt-412-entry.png', (0, 0, 412, 216)),
    'slots': ('bt-412-entry.png', (0, 262, 412, 832)),
    'nav': ('bt-412-entry.png', (0, 832, 412, 900)),
}

BT_CSS = f"""
.fig{{max-width:420px}}
.ph{{width:412px;height:900px;position:relative;overflow:hidden;border:1px solid {C['line']};border-radius:12px;background:{C['bg']};flex:none}}
.ph>img{{position:absolute;left:0;top:0;width:412px;height:900px;display:block}}
.ph .stack{{position:absolute;inset:0;display:flex;flex-direction:column}}
.ph .stack img{{display:block;width:412px;flex:none}}
.ph>img.navbar{{top:auto;bottom:0;height:68px}}
.scrim{{position:absolute;inset:0;background:rgba(11,10,9,.62)}}
.sheet{{position:absolute;left:0;right:0;bottom:0;background:{C['surface']};border-radius:16px 16px 0 0;border-top:1px solid {C['line']};padding:8px 16px 24px}}
.grab{{width:40px;height:4px;border-radius:2px;background:{C['strong']};margin:0 auto 16px}}
.sheet h3{{margin:0 0 4px;font-size:20px;font-weight:700}}
.sheet .sub{{margin:0 0 12px;font-size:14px;color:{C['muted']}}}
.st{{height:48px;display:flex;align-items:center;gap:12px;border-top:1px solid {C['divider']};font-size:16px;color:{C['faint']}}}
.st .ic{{width:24px;height:24px;display:grid;place-items:center;flex:none}}
.st .ic>*{{display:none}}
.st .r{{margin-left:auto;font-size:14px;color:{C['muted']};font-weight:400}}
.st .r b{{font:600 16px 'Barlow Condensed',sans-serif;color:{C['text']};letter-spacing:.02em}}
.st .o{{width:10px;height:10px;border-radius:50%;border:2px solid {C['strong']}}}
.st.todo .o{{display:block}}
.st.done{{color:{C['muted']}}}
.st.done .ic svg.ck{{display:block;color:{C['success']}}}
.st.now{{color:{C['text']};font-weight:600}}
.st.now .ic i.bd{{display:block}}
.st.fail{{color:{C['text']};font-weight:600}}
.st.fail .ic svg.wn{{display:block;color:{C['accent']}}}
i.bd{{width:8px;height:8px;border-radius:50%;background:{C['accent']};animation:breathe 1600ms cubic-bezier(.22,1,.36,1) infinite}}
@keyframes breathe{{45%{{transform:scale(1.35);opacity:.8}}}}
@media (prefers-reduced-motion:reduce){{i.bd{{animation:none}}}}
.help{{margin:0 0 12px 36px;padding:12px;border-radius:8px;background:{C['raised']};font-size:14px;line-height:20px;color:{C['muted']}}}
.help b{{color:{C['text']};font-weight:600}}
.acts{{display:flex;gap:8px;justify-content:flex-end;margin-top:16px}}
.acts .btn{{height:44px}}
.acts .btn.g{{color:{C['muted']}}}
.newc{{outline:1px dashed {C['accent']};outline-offset:3px;border-radius:999px}}
.res{{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:8px 0 4px}}
.res .big{{width:56px;height:56px;border-radius:50%;display:grid;place-items:center;background:{C['raised']}}}
.res .big.ok{{color:{C['success']}}}
.res .big.no{{color:{C['accent']}}}
.res b{{font-size:20px}}
.res .fn{{font:600 16px 'Barlow Condensed',sans-serif;letter-spacing:.02em;color:{C['text']};word-break:break-all}}
.res small{{font-size:14px;color:{C['muted']};line-height:20px}}
.ecard{{margin:0 16px 12px;height:64px;display:flex;align-items:center;gap:12px;padding:0 8px 0 14px;border:1px solid {C['line']};border-radius:8px;background:{C['surface']}}}
.ecard .ic{{color:{C['muted']};display:grid}}
.ecard .tx{{flex:1;display:flex;flex-direction:column;gap:2px}}
.ecard .tx b{{font-size:16px;font-weight:600}}
.ecard .tx small{{font-size:12px;color:{C['muted']}}}
.ecard .btn{{height:40px}}
.opt{{height:64px;display:flex;align-items:center;gap:14px;border-top:1px solid {C['divider']}}}
.opt .tx{{flex:1;display:flex;flex-direction:column;gap:2px}}
.opt .tx b{{font-size:16px;font-weight:600}}
.opt .tx small{{font-size:12px;color:{C['muted']}}}
.opt .ic{{color:{C['muted']};display:grid}}
.opt .on{{font-size:12px;color:{C['success']}}}
.ctl{{display:flex;gap:8px;flex-wrap:wrap}}
.ctl button{{height:36px;padding:0 14px;border-radius:999px;border:1px solid {C['strong']};background:none;color:{C['text']};font:inherit;font-size:13px;cursor:pointer}}
.ctl button.p{{background:{C['plate']};color:{C['plateText']};border-color:{C['plate']};font-weight:600}}
.big2{{position:absolute;left:0;right:0;top:120px;display:flex;flex-direction:column;align-items:center;gap:24px}}
.link{{display:flex;align-items:center;gap:20px;color:{C['text']}}}
.link .wire{{width:96px;height:2px;background:repeating-linear-gradient(90deg,{C['accent']} 0 6px,transparent 6px 12px)}}
.big2 b{{font-size:24px}}
.big2 small{{font-size:16px;color:{C['muted']}}}
.sys{{position:absolute;left:28px;right:28px;top:250px;background:#2B2A28;border-radius:24px;padding:24px;box-shadow:0 8px 24px rgba(0,0,0,.5)}}
.sys h4{{margin:0 0 12px;font-size:20px;font-weight:600}}
.sys p{{margin:0 0 8px;font-size:14px;line-height:20px;color:{C['muted']}}}
.sys .code{{font:600 30px 'Barlow Condensed',sans-serif;letter-spacing:.16em;margin:8px 0 12px}}
.sys .sa{{display:flex;justify-content:flex-end;gap:24px;font-size:14px;font-weight:600;color:#9FC1FF}}
.cambody{{width:420px;height:250px;border-radius:24px;background:linear-gradient(#3A3B3F,#2A2B2E);position:relative;border:1px solid #4A4B50}}
.cambody .lcd{{position:absolute;left:24px;top:24px;width:300px;height:200px;border-radius:4px;background:#050505;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px;color:#F2F2F2}}
.cambody .lcd small{{font-size:13px;color:#BDBDBD}}
.cambody .lcd b{{font:600 30px 'Barlow Condensed',sans-serif;letter-spacing:.16em}}
.cambody .lcd span{{font-size:13px;padding:4px 14px;border:1px solid #777;border-radius:4px}}
.cambody .keys{{position:absolute;right:26px;top:60px;display:flex;flex-direction:column;gap:14px;align-items:center}}
.cambody .keys i{{width:22px;height:22px;border-radius:50%;background:#1C1D20;border:1px solid #55575C}}
.cambody .keys i.dp{{width:56px;height:56px}}
.etbl{{border-collapse:collapse;font-size:14px;line-height:20px;width:960px}}
.etbl th{{text-align:left;font-weight:600;color:{C['dim']};font-size:13px;padding:8px 12px;border-bottom:1px solid {C['line']}}}
.etbl td{{padding:10px 12px;border-bottom:1px solid {C['divider']};vertical-align:top;color:{C['muted']}}}
.etbl td:first-child{{font:600 14px 'Barlow Condensed',sans-serif;letter-spacing:.04em;color:{C['dim']};white-space:nowrap}}
.etbl td b{{color:{C['text']};font-weight:600}}
.etbl .pill{{display:inline-flex;height:28px;align-items:center;padding:0 12px;border-radius:999px;border:1px solid {C['strong']};color:{C['text']};white-space:nowrap}}
.etbl .pill.f{{background:{C['plate']};color:{C['plateText']};border-color:{C['plate']}}}
.etbl .nw{{color:{C['accent']};font-size:12px;margin-left:6px;white-space:nowrap}}
.legend{{display:flex;gap:18px;font-size:13px;color:{C['muted']};align-items:center}}
.legend .newc{{display:inline-block;width:40px;height:16px}}
"""


def img(key):
    return f'<img src="bt/{key}.png" alt="">'


def now(key):
    return f'<div class="ph">{img(key)}</div>'


def over(key, inner, scrim=True):
    return f'<div class="ph">{img(key)}{"<div class=scrim></div>" if scrim else ""}{inner}</div>'


def step_row(label, cls, right=''):
    r = f'<span class="r">{right}</span>' if right else ''
    return (f'<div class="st {cls}"><span class="ic"><i class="o"></i><i class="bd"></i>'
            f'<svg class="ck" width="20" height="20" viewBox="0 0 256 256" fill="none" stroke="currentColor" '
            f'stroke-width="20" stroke-linecap="round" stroke-linejoin="round">{ICON["check"]}</svg>'
            f'<svg class="wn" width="20" height="20" viewBox="0 0 256 256" fill="none" stroke="currentColor" '
            f'stroke-width="16" stroke-linecap="round">{ICON["warn"]}</svg></span>{label}{r}</div>')


STEPS = ['카메라 찾기', '연결', '페어링', '카메라에 등록', '받기']


def steps(at, help_html='', right=None):
    right = right or {}
    rows = ''
    for k, t in enumerate(STEPS):
        cls = 'done' if k < at else ('now' if k == at else 'todo')
        rows += step_row(t, cls, right.get(k, '처음 한 번만' if k == 2 and k > at else ''))
        if k == at and help_html:
            rows += f'<div class="help">{help_html}</div>'
    return rows


def sheet(inner):
    return f'<div class="sheet"><div class="grab"></div>{inner}</div>'


# ---- T1: entry ----

def entry_card(sub, label='받기'):
    return (f'<div class="ecard"><span class="ic">{icon("bt", 22)}</span><span class="tx"><b>블루투스로 백업 받기</b>'
            f'<small>{sub}</small></span><span class="btn o">{label}</span></div>')


def t1_card(sub):
    return (f'<div class="ph"><div class="stack">{img("top")}<div style="height:4px"></div>{entry_card(sub)}{img("slots")}</div>'
            f'<img class="navbar" src="bt/nav.png" alt=""></div>')


def t1_sheet():
    opts = (f'<div class="opt"><span class="ic">{icon("usb", 22)}</span><span class="tx"><b>USB 케이블</b>'
            f'<small>슬롯 읽기·쓰기 · 꽂으면 바로 연결</small></span><span class="on">기본</span></div>'
            f'<div class="opt"><span class="ic">{icon("bt", 22)}</span><span class="tx"><b>블루투스</b>'
            f'<small>설정 백업 받기만</small></span><span class="ic">{icon("chev", 18)}</span></div>')
    return over('entry', sheet(f'<h3>카메라 연결</h3><p class="sub">연결 안 됨</p>{opts}'))


# ---- T2: progress ----

def t2_live():
    row = ('<sc-for list="{{steps}}" as="s" hint-placeholder-count="5"><div class="st {{s.cls}}"><span class="ic">'
           '<i class="o"></i><i class="bd"></i>'
           f'<svg class="ck" width="20" height="20" viewBox="0 0 256 256" fill="none" stroke="currentColor" stroke-width="20" '
           f'stroke-linecap="round" stroke-linejoin="round">{ICON["check"]}</svg>'
           f'<svg class="wn" width="20" height="20" viewBox="0 0 256 256" fill="none" stroke="currentColor" stroke-width="16" '
           f'stroke-linecap="round">{ICON["warn"]}</svg></span>{{{{s.t}}}}<span class="r">{{{{s.r}}}}</span></div>'
           '<sc-if value="{{s.help}}" hint-placeholder-val="{{ false }}"><div class="help">{{s.helpText}}</div></sc-if>'
           '</sc-for>')
    running = (f'<sc-if value="{{{{running}}}}" hint-placeholder-val="{{{{ true }}}}"><h3>블루투스로 백업 받기</h3>'
               f'<p class="sub">X-T5 · 설정 백업</p>{row}'
               f'<div class="acts"><span class="btn o newc">그만두기</span></div></sc-if>')
    done = (f'<sc-if value="{{{{done}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="res">'
            f'<span class="big ok">{icon("check", 28)}</span><b>백업을 받았습니다</b>'
            f'<span class="fn">camera-X-T5-20261214-003012.dat</span><small>X-T5 · 61.2 KB · 12초 (예시)</small></div>'
            f'<div class="acts"><span class="btn f">닫기</span></div></sc-if>')
    fail = (f'<sc-if value="{{{{fail}}}}" hint-placeholder-val="{{{{ false }}}}"><h3>블루투스로 백업 받기</h3>'
            f'<p class="sub">X-T5 · 설정 백업</p>{row}'
            f'<div class="acts"><span class="btn g">닫기</span><span class="btn f newc">다시 찾기</span></div></sc-if>')
    ph = over('entry', sheet(running + done + fail))
    ctl = ('<div class="ctl"><button class="p" type="button" onClick="{{next}}">다음 단계</button>'
           '<button type="button" onClick="{{failIt}}">못 찾음으로 끝내기</button>'
           '<button type="button" onClick="{{reset}}">처음부터</button></div>')
    return f'<div style="display:flex;flex-direction:column;gap:12px">{ph}{ctl}</div>'


def t2_full():
    inner = (f'<div class="big2"><div class="link">{icon("cam", 72)}<span class="wire"></span>{icon("phone", 72)}</div>'
             f'<b>카메라에 등록 중</b><small>4 / 5 단계</small></div>'
             f'<div style="position:absolute;left:16px;right:16px;bottom:24px" class="acts"><span class="btn o">그만두기</span></div>')
    return f'<div class="ph" style="background:{C["bg"]}">{inner}</div>'


# ---- T3: pairing ----

PAIR_HELP = '카메라와 휴대폰에 <b>같은 6자리 숫자</b>가 뜹니다. 같으면 두 곳 모두 확인을 누르세요.'


def t3_sheet():
    return over('entry', sheet(f'<h3>블루투스로 백업 받기</h3><p class="sub">X-T5 · 설정 백업</p>'
                               f'{steps(2, PAIR_HELP)}<div class="acts"><span class="btn o newc">그만두기</span></div>'))


def t3_system():
    dialog = ('<div class="sys"><h4>X-T5 과(와) 페어링할까요?</h4><p>블루투스 페어링 코드</p>'
              '<div class="code">482 913</div>'
              '<div class="sa"><span>취소</span><span>페어링</span></div></div>')
    return over('entry', sheet(f'<h3>블루투스로 백업 받기</h3><p class="sub">X-T5 · 설정 백업</p>'
                               f'{steps(2, PAIR_HELP)}<div class="acts"><span class="btn o">그만두기</span></div>')
                + '<div class="scrim"></div>' + dialog)


def t3_camera():
    return ('<div class="cambody"><div class="lcd"><small>페어링</small><b>482 913</b>'
            '<small>스마트폰에 같은 숫자가 보이면 OK</small><span>OK</span></div>'
            '<div class="keys"><i></i><i class="dp"></i><i></i></div></div>')


# ---- T4: end ----

def t4_ok():
    return over('entry', sheet(
        f'<div class="res"><span class="big ok">{icon("check", 28)}</span><b>백업을 받았습니다</b>'
        f'<span class="fn">camera-X-T5-20261214-003012.dat</span><small>X-T5 · 61.2 KB · 12초 (예시)</small></div>'
        f'<div class="acts"><span class="btn f">닫기</span></div>'))


def t4_busy():
    help_html = '카메라가 바쁩니다. <b>USB 케이블을 빼고</b> 카메라 메뉴를 닫은 뒤 다시 하세요.'
    rows = ''
    for k, t in enumerate(STEPS):
        cls = 'done' if k < 4 else 'fail'
        rows += step_row(t, cls)
        if k == 4:
            rows += f'<div class="help">{help_html}</div>'
    return over('entry', sheet(f'<h3>블루투스로 백업 받기</h3><p class="sub">X-T5 · 설정 백업</p>{rows}'
                               f'<div class="acts"><span class="btn g">닫기</span><span class="btn f newc">다시</span></div>'))


ERRORS = [
    ('denied', '블루투스 권한이 없습니다', '블루투스 권한이 필요합니다', '권한 허용', True, '거절을 두 번 하면 안드로이드가 더 묻지 않아 [설정 열기]로 바뀝니다'),
    ('disabled', '블루투스가 꺼져 있습니다', '휴대폰 블루투스가 꺼져 있습니다', '블루투스 켜기', True, '안드로이드의 켜기 요청 창을 띄웁니다'),
    ('unsupported', '이 휴대폰은 블루투스 LE 를 쓸 수 없습니다', '(같음)', '닫기', False, ''),
    ('notFound', '카메라를 찾지 못했습니다. 카메라 블루투스를 켜고, 처음이면 카메라에서 페어링을 시작하세요',
     '카메라를 찾지 못했습니다 + 도움말 한 칸', '다시 찾기', True, '카메라 메뉴 이름은 실기기에서 확인 전이라 쓰지 않습니다'),
    ('notSecure', '예전 블루투스 방식의 카메라입니다. 카메라 펌웨어를 최신으로 올려 주세요', '(같음)', '닫기', False, ''),
    ('notPaired', '페어링하지 못했습니다. 카메라에서 페어링을 시작하고 두 기기의 번호를 확인해 주세요',
     '페어링하지 못했습니다 + 도움말', '다시 페어링', True, ''),
    ('busy', '카메라가 바쁩니다. USB 케이블을 빼고 카메라 메뉴를 닫은 뒤 다시 해 주세요', '카메라가 바쁩니다 + 도움말', '다시', True, ''),
    ('noAnswer', '카메라와 연결이 끊겼거나 답이 없습니다 …', '카메라가 답하지 않습니다 + 도움말', '다시', True, ''),
    ('protocol', '받은 파일을 풀지 못했습니다 … 등 기술 글', '이 카메라에서 받지 못했습니다 (자세한 글은 기록에)', '닫기', False, ''),
    ('exists', '같은 이름의 백업이 있습니다 …', '(같음)', '닫기', False, '같은 초에 두 번 받을 때만'),
]


def t4_table():
    rows = ''
    for code, now_t, new_t, act, is_new, note in ERRORS:
        cls = 'pill' if act == '닫기' else 'pill f'
        nw = '<span class="nw">새로 만들 것</span>' if is_new else ''
        note_html = f'<br><small>{note}</small>' if note else ''
        rows += (f'<tr><td>{code}</td><td>{now_t}</td><td><b>{new_t}</b>{note_html}</td>'
                 f'<td><span class="{cls}">{act}</span>{nw}</td></tr>')
    return (f'<table class="etbl"><thead><tr><th>경우</th><th>지금 글 (단추는 모두 닫기)</th><th>안 · 글</th>'
            f'<th>안 · 단추</th></tr></thead><tbody>{rows}</tbody></table>')


# ---- boards ----

LEDE = ('7a 에서 만든 "블루투스로 백업 읽기"(안드로이드)의 화면 제안입니다. <b>지금</b>은 앱을 가짜 카메라로 돌려 412×900 으로 찍은 것이고, '
        '안은 같은 크기로 그렸습니다. 항목마다 따로 고르시면 되고 "지금 그대로"도 됩니다. '
        '<b>빨간 점선</b>은 지금 코드에 없는 기능(새로 만들 것)입니다. 실제 X-T5 와 휴대폰으로는 아직 확인하지 않았습니다.')


def page(eyebrow, title, sections):
    legend = '<div class="legend"><span class="newc"></span>새로 만들 것</div>'
    return (f'<div class="page"><div class="eyebrow">{eyebrow}</div><h1>{title}</h1>'
            f'<p class="lede">{LEDE}</p>{legend}<div style="height:32px"></div>{"".join(sections)}</div>')


def wrap(title, body, height, logic='renderVals() { return {}; }', head=''):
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
<style>{CSS}{MORE_CSS}{BT_CSS}</style>
</helmet>
{body}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":{height}}}}}'>
{head}
class Component extends DCLogic {{
  {logic}
}}
</script>
</body>
</html>
'''


LIVE_HEAD = '''const STEPS = ['카메라 찾기', '연결', '페어링', '카메라에 등록', '받기'];
const PAIR = '카메라와 휴대폰에 같은 6자리 숫자가 뜹니다. 같으면 두 곳 모두 확인을 누르세요.';
const NOTFOUND = '카메라를 찾지 못했습니다. 카메라 블루투스를 켜고, 처음이면 카메라에서 페어링을 시작하세요.';'''

LIVE_LOGIC = '''renderVals() {
    const st = this.state || {};
    const i = st.i || 0;
    const set = (n) => this.setState({ i: n });
    const fail = i === 6, done = i === 5;
    const steps = STEPS.map((t, k) => {
      let cls = k < i ? 'done' : (k === i ? 'now' : 'todo');
      if (fail) cls = k === 0 ? 'fail' : 'todo';
      let r = k === 2 && k > i && !fail ? '처음 한 번만' : '';
      if (k === 4 && i === 4) r = '18.2 KB 받음';
      const help = (k === 2 && i === 2) || (fail && k === 0);
      return { t, r, cls, help, helpText: fail ? NOTFOUND : PAIR };
    });
    return {
      steps, done, fail, running: i < 5,
      next: () => set(i >= 5 ? 0 : i + 1),
      failIt: () => set(6),
      reset: () => set(0),
    };
  }'''


def bt_entry():
    t1 = section('T1', '입구 · 어디서 블루투스를 여는가',
                 '지금은 연결 안 됨 화면의 "연결이 안 될 때" 아래 <b>작은 회색 글 단추</b> 하나입니다. USB 가 꽂히면 카메라가 블루투스에 "바쁨"으로 답하므로, '
                 '어느 안이든 <b>연결 안 됨 화면에만</b> 둡니다. 받은 백업은 지금 기록 줄에만 남고 다시 볼 곳이 없습니다.', [
                     fig('지금', '작은 글 단추', now('entry'),
                         ['도움말 접기 아래, 12px 회색이라 잘 보이지 않습니다.', '무엇을 받는지(설정 백업) 화면에 없습니다.']),
                     fig('안 A', '슬롯 카드 위 한 줄 카드', t1_card('설정 백업만 · 슬롯 바꾸기는 USB 로'),
                         ['슬롯 카드와 같은 테두리·반경 8, 높이 64. 오른쪽 [받기].', '아래 줄 글로 할 수 있는 일과 없는 일을 한 번에 알립니다.'], rec=True),
                     fig('안 A · 받은 뒤', '아래 줄이 마지막 백업으로 바뀜', t1_card('마지막 12월 14일 00:30 · 61.2 KB (예시)'),
                         ['받은 적이 있으면 아래 줄에 마지막 때·크기.', '목록(지우기 없음)은 7b 에서 백업을 쓸 곳이 생기면 정합니다.']),
                     fig('안 B', '카메라 막대 연결 점을 누르면 고르는 판', t1_sheet(),
                         ['화면에 새 칸이 늘지 않습니다.', '연결 점을 누를 수 있다는 것을 알기 어렵습니다.']),
                 ])
    t2 = section('T2', '진행 · 지금 무엇을 하고 있는가',
                 '지금은 가운데 작은 창에 <b>돌아가는 표시 + 글 한 줄</b>("카메라 찾는 중", "받는 중 · 310 B")입니다. 몇 단계 중 어디인지, 처음 한 번만 하는 페어링이 '
                 '언제 오는지 알 수 없습니다. 파일 전체 크기는 받기가 끝나야 알 수 있어 <b>% 막대는 만들 수 없습니다</b>(받은 크기만).', [
                     fig('지금', '찾는 중', now('searching'), ['창 밖을 눌러도 닫히지 않고, 그만둘 단추가 없습니다.']),
                     fig('지금', '받는 중', now('receiving'), ['받은 바이트만 바뀝니다.']),
                     fig('안 A', '아래 판 + 다섯 단계 줄 (눌러 보기)', t2_live(),
                         ['끝난 단계는 초록 체크, 지금 단계는 빨간 점이 1.6초에 한 번 숨쉽니다(작업 중 표시와 같음).',
                          '페어링 줄에는 "처음 한 번만". 페어링 단계에서는 줄 아래에 숫자 확인 도움말이 펼쳐집니다(T3).',
                          '받기 줄 오른쪽에 받은 크기. [그만두기]는 지금 코드에 없어 새로 만듭니다.'], rec=True),
                     fig('안 B', '화면 전체 · 카메라 ↔ 휴대폰 그림', t2_full(),
                         ['단계 이름과 "4 / 5" 만. 큼직하지만 앞뒤 단계가 보이지 않습니다.']),
                 ])
    body = page('BLUETOOTH · 7A · ENTRY · PROGRESS', '블루투스 백업 화면 제안 ① 입구와 진행 (2026-12-14)', [t1, t2])
    return wrap('블루투스 백업 · 입구와 진행', body, 2880, LIVE_LOGIC, LIVE_HEAD)


def bt_end():
    t3 = section('T3', '페어링 · 처음 한 번, 숫자 맞추기',
                 '처음 연결하면 안드로이드가 <b>시스템 창</b>으로 6자리 숫자를 보이고, 카메라 화면에도 같은 숫자가 뜹니다. 이 숫자는 앱이 알 수 없고 창 모양도 앱이 바꿀 수 없습니다. '
                 '앱이 할 수 있는 것은 그 창이 뜨기 전·뒤에 <b>무엇을 확인할지</b> 알려 주는 것뿐입니다.', [
                     fig('지금', '작은 창에 글 한 줄', now('searching'),
                         ['페어링 중에는 이 창의 글만 "페어링 중 · 카메라와 휴대폰의 번호를 확인하세요" 로 바뀝니다(찍은 것은 찾는 중).']),
                     fig('안', '페어링 줄 아래 도움말', t3_sheet(),
                         ['T2 안 A 를 고르면 같이 들어갑니다. 안 B 라면 큰 그림 아래 같은 글.'], rec=True),
                     fig('안 · 시스템 창이 뜬 때', '안드로이드 창이 판 위에 뜸', t3_system(),
                         ['창의 글과 모양은 기종·안드로이드 판마다 다릅니다(그림은 예). 숫자도 예.',
                          '시스템 창 뒤로 도움말이 비쳐 보이도록 판을 낮게 둡니다.']),
                     fig('카메라 쪽', 'X-T5 화면 (그림)', t3_camera(),
                         ['카메라 메뉴 글은 실기기에서 확인하지 않아 그림은 예입니다.', '앱 문구에 카메라 메뉴 이름은 넣지 않습니다.']),
                 ])
    t4 = section('T4', '끝남 · 받은 뒤, 그리고 실패마다 다음 할 일',
                 '지금은 성공이면 체크 + 파일 이름 + 기종·크기, 실패면 <b>긴 글 + [닫기]</b>뿐입니다. 실패한 뒤 다시 하려면 닫고 단추를 다시 눌러야 합니다. '
                 '안은 실패마다 <b>짧은 글 한 줄 + 도움말 + 할 수 있는 단추 하나</b>로 나눕니다.', [
                     fig('지금', '실패 · 못 찾음', now('failed'), ['글이 세 줄로 접히고 단추는 닫기뿐입니다.']),
                     fig('안', '성공', t4_ok(), ['파일 이름은 숫자 글꼴로. 걸린 시간은 새로 셉니다.'], rec=True),
                     fig('안', '실패 · 바쁨 (받기 단계에서)', t4_busy(),
                         ['실패한 단계 줄에 빨간 느낌표, 그 아래 도움말.', '[다시]는 판을 닫지 않고 처음 단계부터 다시 합니다.']),
                 ])
    tbl = (f'<section class="sec"><h2><small>T4</small>실패별 글과 단추</h2>'
           f'<p class="say">코드의 실패 종류(<code>BleBackupError.code</code>)마다 지금 글과 안을 나란히 놓았습니다.</p>{t4_table()}</section>')
    body = page('BLUETOOTH · 7A · PAIRING · END', '블루투스 백업 화면 제안 ② 페어링과 끝남 (2026-12-14)', [t3, t4, tbl])
    return wrap('블루투스 백업 · 페어링과 끝남', body, 3640)


BOARDS = {
    'BtEntry.dc.html': (bt_entry, 'T1–T2 블루투스 입구 · 진행 (눌러 보기)'),
    'BtEnd.dc.html': (bt_end, 'T3–T4 페어링 · 끝남과 실패별 단추'),
}


def add_index(path, heights):
    c = json.load(open(path))
    pages = c.setdefault('pages', [])
    if not any(p['id'] == 'bluetooth' for p in pages):
        pages.insert(0, {'id': 'bluetooth', 'name': '⓪ 블루투스 백업 화면 제안 T1–T4 (2026-12-14)'})
    x = 0
    for name, (_, title) in BOARDS.items():
        key = f'project/{name}' if any(k.startswith('project/') for k in c['boards']) else name
        c['boards'][key] = {'x': x, 'y': 260, 'w': 1920, 'h': heights[name], 'title': title,
                            'page': 'bluetooth', 'expand': 'fill', 'is_interactive': True}
        if key not in c['order']:
            c['order'].append(key)
        x += 2000
    c.setdefault('notes', {})['bluetooth-1'] = {
        'x': 0, 'y': 20, 'kind': 'title1', 'maxW': 3920, 'page': 'bluetooth',
        'text': '블루투스 백업 화면 제안 · T1 입구 · T2 진행 · T3 페어링 · T4 끝남과 실패별 단추'}
    order = c.setdefault('noteOrder', [])
    if 'bluetooth-1' not in order:
        order.insert(0, 'bluetooth-1')
    c['launch'] = {'view': 'canvas', 'page': 'bluetooth'}
    with open(path, 'w') as f:
        json.dump(c, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    canvas, captures = sys.argv[1:3]
    os.makedirs(os.path.join(canvas, 'bt'), exist_ok=True)
    for key, (name, box) in SHOTS.items():
        im = Image.open(os.path.join(captures, name))
        (im.crop(box) if box else im).save(os.path.join(canvas, 'bt', f'{key}.png'), optimize=True)
    heights = {}
    for name, (make, _) in BOARDS.items():
        html = make()
        heights[name] = int(html.split('"height":')[1].split('}')[0])
        with open(os.path.join(canvas, name), 'w') as f:
            f.write(html)
    if '--index' in sys.argv[3:]:
        add_index(os.path.join(canvas, 'canvas.json'), heights)
    print('ok', heights)
