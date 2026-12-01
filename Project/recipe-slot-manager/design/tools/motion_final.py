"""Builds the motion picks page (2026-12-01): what was chosen from the second
round, with the user's changes, as interactive boards.

- FinalWait.dc.html    waiting: J1 light + one card at a time popping up, C1-C7
- FinalSignIn.dc.html  sign-in: H1 (mark ticks)
- FinalRest.dc.html    boot H (dial lands top-left), strip H, the rest Jakub
- FinalPopup.dc.html   popups: the app as it is (kept)
- FinalWb.dc.html      WHITE BALANCE B1: Mac clicks the grid, phone keeps arrows

Usage: python3 tools/motion_final.py canvas
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import motion_gaps  # noqa: E402
import motion_lens  # noqa: E402
from motion_gaps import EASE, SLOTS, page  # noqa: E402
from motion_lens import (  # noqa: E402
    INOUT, K, LENS_CSS, NONUNI, PHOTOS, PLUG, SPRING, common_kf, kf, lens_tag, rest_css, rest_mini)

SPEEDS = motion_lens.SPEEDS
SOFT = 'cubic-bezier(.32,.72,0,1)'  # Emil's drawer curve: long, soft deceleration
SPEED_JS = '''
const speedChips = (k, go) => [1, 4].map((v) => ({ t: v === 1 ? '보통 속도' : '4배 느리게', cls: v === k ? 'on' : '', pick: () => go({ k: v }) }));
'''

PICK_CSS = '''
.picked{border:1px solid #2F2D2B;border-radius:14px;background:#1A1917;padding:14px 16px;display:flex;flex-direction:column;gap:8px;font-size:13.5px;line-height:21px;color:#C9C7C2}
.picked .t{display:flex;align-items:center;gap:8px;font-size:16px;font-weight:700;color:#EDEDEB}
.picked dl{display:grid;grid-template-columns:70px 1fr;gap:6px 12px;margin:0}
.picked dt{color:#6E6C68;font-family:'Barlow Condensed',sans-serif;letter-spacing:.06em}
.picked dd{margin:0}
.chg{color:#F2C46B}
'''


def picked(lens, title, rows, change=None):
    dl = ''.join(f'<dt>{a}</dt><dd>{b}</dd>' for a, b in rows)
    c = f'<div class="chg">바꾼 점 · {change}</div>' if change else ''
    tag = lens_tag(lens) if lens else ''
    return f'<div class="picked"><div class="t">{tag}{title}</div><dl>{dl}</dl>{c}</div>'


# ================================================================ waiting

STEP = 450
LAP = STEP * 7 + 300


def final_wait_css():
    css = '''
.th{padding:28px 20px 6px}.th b{display:block;font-size:24px;font-weight:700}.th span{font-size:13px;color:#9C9A96}
.note{display:flex;align-items:center;gap:8px;padding:6px 20px 0;font-size:13px;color:#9C9A96}
.help{padding:6px 20px 10px;font-size:13px;color:#9C9A96}
.list{position:relative;margin:0 20px}
.card{position:relative;height:56px;margin-bottom:8px;border:1px solid #262523;border-radius:8px;display:flex;align-items:center;gap:12px;padding:0 12px;box-sizing:border-box;background:#131210}
.card .n{font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:22px;width:34px;color:#8A8781}
.card .body{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.card .bar{display:block;height:8px;border-radius:4px;background:#1A1917}
.card .bar.s{width:28%}
.card b{font-size:14px}
.card small{font-family:'Barlow Condensed',sans-serif;font-size:11px;letter-spacing:.04em;color:#9C9A96}
.wait .card .bar{background:linear-gradient(90deg,#1A1917 0%,#1A1917 35%,#2A2826 50%,#1A1917 65%,#1A1917 100%);background-size:300% 100%}
.filled .card{border-color:#2F2D2B;background:#1A1917}
.filled .card .n{color:#9C9A96}
.filled .card:first-of-type{border-color:#E85A47;background:#201F1D}
.filled .card:first-of-type .n{color:#E85A47}
.veil{position:absolute;inset:0;z-index:8;background:rgba(19,18,16,.86);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;font-weight:700}
.spin{width:96px;height:96px;border-radius:50%;border:2px solid #3B3936;position:relative}
.spin i{position:absolute;left:50%;top:50%;width:8px;height:8px;margin:-4px;border-radius:50%;background:#5E5C59}
'''
    for k in range(7):
        css += f'.spin i:nth-child({k + 1}){{transform:rotate({k * 360 / 7:.2f}deg) translateY(-40px)}}\n'
    pop, back = 260, 180
    for p in (0, 1):
        css += common_kf(p)
        css += kf(p, 'shim', 'from{background-position:100% 0}to{background-position:0 0}')
        css += f'.p{p}.wait .card .bar{{animation:shim{p} calc(1600ms * {K}) linear infinite}}\n'
        for i in range(7):
            a = i * STEP / LAP * 100
            up = (i * STEP + pop) / LAP * 100
            hold = ((i + 1) * STEP) / LAP * 100
            down = ((i + 1) * STEP + back) / LAP * 100
            off = 'transform:none;border-color:#262523;background-color:#131210'
            on = 'transform:translateY(-6px);border-color:#E85A47;background-color:#201F1D;box-shadow:0 10px 22px rgba(0,0,0,.45)'
            body = (f'0%,{a:.2f}%{{{off};animation-timing-function:{SPRING}}}'
                    f'{up:.2f}%,{hold:.2f}%{{{on};animation-timing-function:{EASE}}}'
                    f'{down:.2f}%,100%{{{off}}}')
            nbody = (f'0%,{a:.2f}%{{color:#8A8781}}{up:.2f}%,{hold:.2f}%{{color:#E85A47}}{down:.2f}%,100%{{color:#8A8781}}')
            css += kf(p, f'sel_{i}', body) + kf(p, f'seln_{i}', nbody)
            css += f'.p{p}.wait .card:nth-of-type({i + 1}){{animation:sel_{i}{p} calc({LAP}ms * {K}) linear infinite}}\n'
            css += f'.p{p}.wait .card:nth-of-type({i + 1}) .n{{animation:seln_{i}{p} calc({LAP}ms * {K}) linear infinite}}\n'
            css += f'.p{p}.filled .card:nth-of-type({i + 1}){{animation:mat{p} calc(300ms * {K}) {EASE} both;animation-delay:calc({NONUNI[i]}ms * {K})}}\n'
        for kk in range(7):
            css += f'.p{p} .spin i:nth-child({kk + 1}){{animation:chase{p} calc(1400ms * {K}) linear infinite;animation-delay:calc({kk * 200}ms * {K})}}\n'
        css += kf(p, 'chase', '0%,14%{background:#E85A47}28%,100%{background:#5E5C59}')
        css += f'.p{p} .veil{{animation:fadein{p} calc(200ms * {K}) {EASE} both}}\n'
    return css


def build_wait():
    slots = json.dumps([{'n': f'C{i + 1}', 'i': i, 'w': f'{w * 100:.0f}%', 'name': s[0], 'film': s[1], 'vals': s[2]}
                        for i, (s, w) in enumerate(zip(SLOTS, [.62, .48, .7, .4, .56, .52, .44]))], ensure_ascii=False)
    cards = '''<sc-for list="{{cards}}" as="c" hint-placeholder-count="7"><div class="card"><span class="n">{{c.n}}</span><div class="body">
<sc-if value="{{c.blank}}" hint-placeholder-val="{{ true }}"><i class="bar" style="width:{{c.w}}"></i><i class="bar s"></i></sc-if>
<sc-if value="{{c.full}}" hint-placeholder-val="{{ false }}"><b>{{c.name}}</b><small>{{c.film}} · {{c.vals}}</small></sc-if></div></div></sc-for>'''
    screen = f'''<div class="screen {{{{stageCls}}}}" style="--k:{{{{k}}}}">
<div class="th"><b>카메라</b><span>{{{{sub}}}}</span></div>
<div class="note">{PLUG}<span>{{{{noteText}}}}</span></div>
<div class="help">› 연결이 안 될 때</div>
<div class="list">{cards}</div>
<sc-if value="{{{{veil}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="veil"><div class="spin"><i></i><i></i><i></i><i></i><i></i><i></i><i></i></div><span>카메라 연결 중</span></div></sc-if>
<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    card = picked('J', 'J1 + J2 · 하나씩 골라 튀어 오름', [
        ('기다릴 때', f'빈 줄 위로 은은한 빛이 일곱 카드에 함께 흐른다(1.6초). 동시에 카드 하나만 고른 카드처럼 6px 튀어 오르며 빨간 테두리·번호로 켜지고, {STEP}ms 뒤 다음 카드로 넘어간다. C1→C7 을 돌고 0.3초 쉰 뒤 다시'),
        ('튀어 오름', '올라갈 때 260ms 되튀는 곡선(드문 순간이라 허용), 내려앉을 때 180ms 감속 곡선'),
        ('연결될 때', '연결 중 다이얼 뒤, 내용이 흐림에서 4px 떠오르며 또렷해진다. 간격은 앞에서부터 줄어든다(0·30·55·75·90·100·110ms)'),
        ('움직임 줄이기', '빛과 튀어 오름이 멈추고, 채움은 흐림만'),
    ], '차례로 모두 켜져 남는 대신, 고른 카드처럼 한 개씩 튀어 오르며 순회')
    body = f'''<div class="grid">
    <div class="stagewrap"><div class="phone">{screen}</div></div>
    <div class="rail">{card}
      <div class="acts"><button class="replay" type="button" onClick="{{{{connect}}}}">카메라 꽂아 보기</button><button class="ghost" type="button" onClick="{{{{unplug}}}}">카메라 빼기</button>{SPEEDS}</div>
    </div></div>'''
    script = f'''const SLOTS = {slots};{SPEED_JS}
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const tick = st.tick || 0, phase = st.phase || 'wait', k = st.k || 1;
    const go = (patch) => {{ clearTimeout(this._t); this.setState({{ phase: 'wait', ...patch, tick: (this.state && this.state.tick || 0) + 1 }}); }};
    const full = phase === 'filled';
    return {{
      k, stageCls: ['p' + (tick % 2), phase].join(' '),
      sub: full ? 'X-T5 · 연결됨' : '연결 안 됨',
      noteText: full ? '사용자 설정 7개를 불러왔습니다' : '카메라를 USB로 연결하면 사용자 설정을 바로 불러옵니다',
      veil: phase === 'connect',
      cards: SLOTS.map((s) => ({{ ...s, blank: !full, full }})),
      spec: {{ title: '확정 · J1 + J2' }},
      speeds: speedChips(k, (p) => go({{ ...p, phase }})),
      connect: () => {{
        go({{ phase: 'connect' }});
        this._t = setTimeout(() => this.setState({{ phase: 'filled', tick: (this.state.tick || 0) + 1 }}), 1100 * k);
      }},
      unplug: () => go({{ phase: 'wait' }}),
    }};
  }}
}}'''
    return page('연결 대기 확정', 'FINAL · CAMERA WAITING', '연결 대기',
                '확정안. 은은한 빛 위로 카드가 하나씩 튀어 오르며 C1–C7 을 돈다. <b>카메라 꽂아 보기</b>로 채워지는 순간까지.',
                body, script, LENS_CSS + PICK_CSS + final_wait_css(), 1040)


# ================================================================ sign in

def build_sign():
    keep = motion_lens.SIGN2
    motion_lens.SIGN2 = [o for o in keep if o[0] == 'H1']
    try:
        html = motion_lens.build_sign()
    finally:
        motion_lens.SIGN2 = keep
    html = html.replace("const mode = st.mode || 'J1'", "const mode = st.mode || 'H1'")
    html = html.replace('<title>로그인 팝업 2차</title>', '<title>로그인 확정</title>')
    html = html.replace('<div class="eyebrow">SIGN IN · LENSES</div><h1 class="title">로그인 팝업 2차',
                        '<div class="eyebrow">FINAL · SIGN IN</div><h1 class="title">로그인 팝업')
    html = re.sub(r'<p class="lede">.*?</p>',
                  '<p class="lede">확정안 H1 마크 눈금. 결과(성공·틀린 비밀번호)를 골라 휴대폰 안의 <b>로그인</b>을 누른다.</p>', html, count=1, flags=re.S)
    html = html.replace('<div class="h">SIGN IN · 2차<span>로그인 팝업</span></div>', '<div class="h">SIGN IN · 확정<span>H1 마크 눈금</span></div>')
    return html


# ================================================================ the rest

FINAL_REST = [
    ('boot', 'H', '앱 시작 → 첫 화면', '로고가 왼쪽 위로 (K1)',
     '돌아 들어와 점 일곱 개가 켜진 로고가 왼쪽 위 제목 앞으로 날아가며 작아지고, 32px 아래에서 점 하나 판으로 바뀐다. 제목과 화면이 그 뒤에 또렷해진다. 자세히는 BootLogo 보드',
     '아래 탭 자리 대신 왼쪽 위 제목 자리로 · 둥근 점 대신 실제 로고(일자 슬롯과 점 일곱 개)'),
    ('slots', 'J', '읽기 끝 → 슬롯 카드', '물결', '흐림에서 4px 떠오르며, 간격이 줄어드는 물결(0·30·55·75·90·100·110ms, 300ms)', None),
    ('thumb', 'J', '사진 칸', '첫 불러오기만 흐림', '처음 불러올 때만 흐림 6px→0 과 투명이 200ms. 다시 본 사진은 바로', None),
    ('empty', 'J', '빈 상태', '한 번 또렷하게', '처음 보일 때 아이콘·글·단추가 흐림에서 또렷해지며 30ms 씩 이어진다(300ms)', None),
    ('fail', 'J', '연결 실패 카드', '커지며 한 번 흔들림', '카드가 96% 에서 흐림과 함께 커지고(300ms), 바로 한 번 짧게 흔들린다(300ms)', None),
    ('strip', 'H', '레시피 사진 띠', '필름 감김 (부드럽게)', '필름이 흐리게 시작해 왼쪽에서 길게 미끄러져 들어오고(620ms, 끝으로 갈수록 천천히), 사진이 필름보다 살짝 늦게 칸에 내려앉는다(24ms 씩)',
     '빠르게 출발해 천천히 멈추는 한 번의 미끄러짐으로(ease-in-out 440ms → 서랍 곡선 620ms), 시작은 흐리게, 사진은 살짝 뒤따라옴'),
]


def final_rest_css():
    css = rest_css()
    css += '''
.tiles3{display:grid;grid-template-columns:repeat(3,1fr);gap:20px}
.ftile{border:1px solid #2F2D2B;border-radius:14px;background:#141311;overflow:hidden}
.ftile > .h{height:34px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-weight:700;font-size:13px}
.ftile .in{padding:12px;display:flex;flex-direction:column;gap:8px}
.ftile .in > b{font-size:14px;color:#EDEDEB;display:flex;align-items:center;gap:6px}
.ftile .mini{height:260px}
.ftile p{margin:0;font-size:12.5px;line-height:19px;color:#C9C7C2}
.fly{position:absolute;left:50%;top:50%;width:0;height:0;z-index:2}
.fly .m-dial{transform-origin:center;border-color:#6E6C68}
.fly .m-dial i:first-child{background:#E85A47}
.headrow{display:flex;align-items:center;gap:8px;margin:12px 10px 2px}
.headrow .slotmark{width:14px;height:14px;flex:none}
.headrow .m-head{margin:0;width:46%}
'''
    for p in (0, 1):
        css += kf(p, 'flyto', 'from{left:50%;top:50%}to{left:17px;top:19px}')
        css += kf(p, 'shrinkdial', 'from{transform:scale(1)}to{transform:scale(.24)}')
        css += kf(p, 'filmin', 'from{transform:translateX(-70%);opacity:0}30%{opacity:1}to{transform:none;opacity:1}')
        css += kf(p, 'framein', 'from{transform:translateX(-10px)}to{transform:none}')
        css += kf(p, 'headin', 'from{opacity:0;transform:translateX(-6px);filter:blur(4px)}to{opacity:1;transform:none;filter:none}')
        css += f'''
.p{p} .bootH .fly{{animation:flyto{p} calc(440ms * {K}) {INOUT} both;animation-delay:calc(500ms * {K})}}
.p{p} .bootH .fly .m-dial{{animation:shrinkdial{p} calc(440ms * {K}) {INOUT} both;animation-delay:calc(500ms * {K})}}
.p{p} .bootH .headrow .m-head{{animation:headin{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(880ms * {K})}}
.p{p} .bootH .rest{{animation:matscale{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(900ms * {K})}}
/* Strip, softer (2026-12-01): one long decelerating glide instead of an
   ease-in-out swing; the film fades in as it starts, and each frame trails a
   little behind the film so they settle into place one after another. */
.p{p} .ftile .strip.H .m-strip{{animation:filmin{p} calc(620ms * {K}) {SOFT} both;animation-delay:calc(400ms * {K})}}
.p{p} .ftile .strip.H .m-strip i{{animation:framein{p} calc(620ms * {K}) {SOFT} both;animation-delay:calc((420ms + var(--i) * 24ms) * {K})}}
'''
    return css


def boot_final():
    # The real mark (K1 on the BootLogo board), scaled into the tile.
    return ('<div style="position:absolute;left:50%;top:8px;width:380px;height:640px;'
            'transform:translateX(-50%) scale(.38);transform-origin:top center">' + boot_stage('K1') + '</div>')


def build_rest():
    tiles = ''
    for kind, lens, title, name, desc, change in FINAL_REST:
        if kind == 'boot':
            inner = boot_final()
        elif kind == 'strip':
            inner = f'<div class="{kind} {lens}" style="position:absolute;inset:0"><div class="m-strip">' + ''.join(f'<i style="--i:{i}"></i>' for i in range(7)) + '</div></div>'
        else:
            inner = f'<div class="{kind} {lens}" style="position:absolute;inset:0">{rest_mini(kind)}</div>'
        chg = f'<p class="chg">바꾼 점 · {change}</p>' if change else ''
        tiles += (f'<div class="ftile"><div class="h">{title}</div><div class="in"><b>{lens_tag(lens)}{name}</b>'
                  f'<div class="mini">{inner}</div><p>{desc}</p>{chg}</div></div>')
    body = f'''<div class="acts" style="margin-bottom:18px"><button class="replay" type="button" onClick="{{{{replay}}}}">모두 다시 재생</button>{SPEEDS}</div>
<div class="tiles3 {{{{stageCls}}}}" style="--k:{{{{k}}}}">{tiles}</div>
<div class="notes" style="margin-top:16px"><b>앱에 넣을 때</b> · 첫 화면의 왼쪽 위에는 지금 마크가 없다(탭 제목만 있음). 다이얼이 앉을 작은 마크를 제목 앞에 두거나, 앉은 뒤 200ms 에 흐려지게 할지 정해야 한다. 시안의 곡선 ease-in-out(0.77, 0, 0.175, 1)은 앱 디자인 값에 아직 없다.</div>'''
    script = SPEED_JS + '''
class Component extends DCLogic {
  renderVals() {
    const st = this.state || {};
    const tick = st.tick || 0, k = st.k || 1;
    const go = (patch) => this.setState({ ...patch, tick: tick + 1 });
    return { k, stageCls: 'p' + (tick % 2), spec: { title: '확정 여섯 곳' }, speeds: speedChips(k, go), replay: () => go({}) };
  }
}'''
    return page('나머지 빈 곳 확정', 'FINAL · MOTION GAPS', '나머지 빈 곳',
                '확정안. 앱 시작과 레시피 사진 띠는 JHEY, 나머지 넷은 JAKUB.',
                body, script, LENS_CSS + PICK_CSS + final_rest_css() + boot_css(), 1060)


# ================================================================ popups (kept)

def build_popup():
    html = motion_gaps.build_popup()
    html = html.replace("const MODES = [{ k: 'A', t: '지금 앱' }, { k: 'B', t: '새 안 (Emil 기준)' }];",
                        "const MODES = [{ k: 'A', t: '지금 앱 (유지)' }];")
    html = html.replace("const mode = st.mode || 'B'", "const mode = st.mode || 'A'")
    html = html.replace("o.k === 'B' ? 'rec' : ''", "''")
    html = html.replace('<title>팝업 움직임</title>', '<title>팝업 확정</title>')
    # Sign-in follows its own pick (H1), so it is not shown here.
    html = html.replace('kindChips: DATA.kinds.map(', "kindChips: DATA.kinds.filter((x) => x.k !== 'signin').map(")
    html = html.replace('<span>지금 앱 / 새 안</span>', '<span>지금 앱 유지</span>')
    html = html.replace('<div class="eyebrow">POPUP MOTION · EMIL KOWALSKI</div><h1 class="title">팝업 움직임',
                        '<div class="eyebrow">FINAL · POPUPS</div><h1 class="title">팝업 움직임')
    html = re.sub(r'<p class="lede">.*?</p>',
                  '<p class="lede">확정: <b>지금 앱 그대로</b>. 새 안보다 역동적이라 유지한다. 팝업마다 열어 지금 움직임을 확인한다.</p>', html, count=1, flags=re.S)
    # Drop the comparison and the rules: nothing changes.
    html = re.sub(r'<div class="plate"><div class="h">NOW · NEW.*?</div></div>\s*<div class="plate"><div class="h">RULES.*?</ol></div>',
                  '<div class="notes"><b>유지하는 것</b> · 확인 창은 90% 에서 되튀며 커짐, 메뉴는 Material 펼침, 아래 판 300/200, 저장 팝업 되튐, 슬롯 고르기 번호 튀어나옴. 로그인 팝업은 확정안 H1 에 따른다.</div>',
                  html, count=1, flags=re.S)
    return html


# ================================================================ WB

MODES_WB = motion_lens.__dict__.get('MODES_WB') or motion_gaps.MODES_WB
TONE_ROWS = motion_gaps.TONE_ROWS


def wb_css():
    return f'''
.wbwrap{{display:grid;grid-template-columns:minmax(0,1fr) 440px;gap:32px;align-items:start}}
.edit{{border:1px solid #2A2826;border-radius:20px;background:#141311;padding:22px;display:flex;flex-direction:column;gap:12px}}
.cap{{font-size:12px;color:#6E6C68}}
.row2{{display:flex;gap:8px;align-items:flex-start}}
.pl{{border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;overflow:hidden;box-sizing:border-box}}
.pl > .h{{height:32px;display:flex;align-items:center;padding:0 12px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 14px 'Barlow Condensed',sans-serif;letter-spacing:.12em}}
.tone{{width:442px;height:274px;flex:none}}
.tone .b{{display:flex;height:242px}}
.tone .rows{{width:260px;padding:12px;box-sizing:border-box;display:flex;flex-direction:column}}
.tone .rows div{{height:36px;display:flex;justify-content:space-between;align-items:center;padding:0 10px;border-radius:6px;font:600 13px 'Barlow Condensed',sans-serif;letter-spacing:.04em;color:#9C9A96}}
.tone .rows div:first-child{{background:#3B1E1A;color:#EDEDEB;box-shadow:inset 3px 0 #E85A47}}
.tone .rows b{{color:#EDEDEB}}
.tone .knob{{flex:1;border-left:1px solid #262523;display:flex;align-items:center;justify-content:center}}
.tone .knob i{{width:110px;height:110px;border-radius:50%;background:radial-gradient(circle at 40% 35%,#F1EFEA,#9C9A96);box-shadow:0 6px 18px rgba(0,0,0,.5)}}
.wb{{flex:1;min-width:0;height:274px;display:flex;flex-direction:column}}
.wb .b{{display:flex;flex:1;min-height:0}}
.modes{{width:184px;flex:none;padding:8px 12px 12px;box-sizing:border-box;display:flex;flex-direction:column;gap:8px;min-height:0}}
.scroll{{flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:2px;scrollbar-width:thin;scrollbar-color:#3B3936 transparent;-webkit-mask-image:linear-gradient(180deg,#000 calc(100% - 24px),transparent);mask-image:linear-gradient(180deg,#000 calc(100% - 24px),transparent)}}
.md{{appearance:none;border:0;flex:none;height:30px;border-radius:6px;background:transparent;color:#9C9A96;text-align:left;padding:0 10px;font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.04em;cursor:pointer;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;transition:background-color 200ms,color 200ms}}
.md.on{{background:#B8331F;color:#fff}}
.fl{{display:flex;gap:4px;flex:none}}
.fl span{{flex:1;height:30px;border:1px solid #2F2D2B;border-radius:6px;display:flex;align-items:center;justify-content:center;font:600 12px 'Barlow Condensed',sans-serif;color:#5E5C59}}
.shift{{flex:1;border-left:1px solid #2F2D2B;display:flex;justify-content:center;gap:14px;padding:8px 12px 16px;box-sizing:border-box}}
.val{{display:flex;flex-direction:column;gap:4px;width:84px;padding-top:4px}}
.val small{{font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.04em;color:#9C9A96}}
.val b{{font:700 20px 'Barlow Condensed',sans-serif;line-height:24px}}
.val span{{font-size:11px;color:#6E6C68;line-height:16px;margin-top:6px}}
.gridbox{{position:relative;border:1px solid #3B3936;background:#131210;cursor:crosshair;box-sizing:border-box;flex:none;
  background-image:radial-gradient(circle,#3B3936 1px,transparent 1.2px);background-size:var(--c) var(--c);background-position:calc(var(--c) / -2 + 1px) calc(var(--c) / -2 + 1px)}}
.gridbox::before,.gridbox::after{{content:'';position:absolute;background:#2F2D2B;pointer-events:none}}
.gridbox::before{{left:50%;top:0;bottom:0;width:1px}}
.gridbox::after{{top:50%;left:0;right:0;height:1px}}
.gridbox:hover{{border-color:#6E6C68}}
.mk{{position:absolute;width:var(--c);height:var(--c);margin:calc(var(--c) / -2);border-radius:50%;background:#E85A47;box-shadow:0 0 0 2px #131210;transition:left 300ms {EASE},top 300ms {EASE};pointer-events:none}}
.phonewrap{{border-radius:20px;background:radial-gradient(ellipse 80% 60% at 50% 30%,#26241F,#141311 70%);border:1px solid #2A2826;padding:24px 0;display:flex;justify-content:center}}
.mphone{{width:390px;height:900px;border-radius:44px;border:1px solid #3B3936;background:#131210;overflow:hidden;position:relative}}
.mphone .sc{{position:absolute;inset:0;overflow:auto;padding:24px 14px}}
.mphone .pl{{margin-top:10px}}
.mphone .mlist{{padding:6px 12px 10px;display:flex;flex-direction:column;gap:1px}}
.mphone .md{{height:30px;font-size:12.5px}}
.pshift{{border-top:1px solid #2F2D2B;padding:10px 12px 14px;display:flex;flex-direction:column;align-items:center;gap:8px}}
.pshift .top{{width:100%;display:flex;justify-content:space-between;font:600 12px 'Barlow Condensed',sans-serif;color:#9C9A96}}
.pshift .top b{{font-size:18px;color:#EDEDEB}}
.pmid{{display:flex;gap:8px}}
.bcol{{display:flex;flex-direction:column;gap:8px;align-items:center;justify-content:center;font:700 16px 'Barlow Condensed',sans-serif;color:#9C9A96;width:44px}}
.rrow{{display:flex;gap:8px;align-items:center;font:700 16px 'Barlow Condensed',sans-serif;color:#9C9A96;padding-left:52px}}
.arw{{appearance:none;width:44px;height:44px;border:1px solid #3B3936;border-radius:8px;background:transparent;color:#C9C7C2;font-size:13px;cursor:pointer}}
.arw:active{{transform:scale(.97)}}
'''


def build_wb():
    tone_rows = ''.join(f'<div>{n}<b>{v}</b></div>' for n, v in TONE_ROWS)
    mac = f'''<div class="edit"><div class="cap">맥 · 레시피 편집 넓은 창 · WB 판 높이 = TONE 판 높이(274)</div>
<div class="row2">
 <div class="pl tone"><div class="h">TONE</div><div class="b"><div class="rows">{tone_rows}</div><div class="knob"><i></i></div></div></div>
 <div class="pl wb"><div class="h">WHITE BALANCE</div><div class="b">
  <div class="modes"><div class="scroll"><sc-for list="{{{{wbModes}}}}" as="m" hint-placeholder-count="11"><button type="button" class="md {{{{m.cls}}}}" onClick="{{{{m.pick}}}}">{{{{m.t}}}}</button></sc-for></div>
   <div class="fl"><span>FL 1</span><span>FL 2</span><span>FL 3</span></div></div>
  <div class="shift"><div class="val"><small>WB SHIFT</small><b>{{{{shownR}}}}</b><b>{{{{shownB}}}}</b><span>격자를 눌러 고름<br>끌면 따라감</span></div>
   <div class="gridbox" style="width:211px;height:211px;--c:11px" onClick="{{{{pointMac}}}}"><span class="mk" style="left:{{{{mxMac}}}};top:{{{{myMac}}}}"></span></div></div>
 </div></div>
</div></div>'''
    phone = f'''<div class="phonewrap"><div class="mphone"><div class="sc">
<div class="pl"><div class="h">WHITE BALANCE</div>
 <div class="mlist"><sc-for list="{{{{wbModes}}}}" as="m" hint-placeholder-count="11"><button type="button" class="md {{{{m.cls}}}}" onClick="{{{{m.pick}}}}">{{{{m.t}}}}</button></sc-for></div>
 <div class="pshift"><div class="top">WB SHIFT<b>{{{{shown}}}}</b></div>
  <div class="pmid"><div class="bcol"><button type="button" class="arw" aria-label="B 높이기" onClick="{{{{bUp}}}}">▲</button>B<button type="button" class="arw" aria-label="B 낮추기" onClick="{{{{bDown}}}}">▼</button></div>
   <div class="gridbox" style="width:268px;height:268px;--c:14px" onClick="{{{{pointPhone}}}}"><span class="mk" style="left:{{{{mxPh}}}};top:{{{{myPh}}}}"></span></div></div>
  <div class="rrow"><button type="button" class="arw" aria-label="R 낮추기" onClick="{{{{rDown}}}}">◀</button><span style="width:24px;text-align:center">R</span><button type="button" class="arw" aria-label="R 높이기" onClick="{{{{rUp}}}}">▶</button></div>
 </div></div>
</div></div></div>'''
    card = picked('', 'WB B1 · 맥은 격자 직접, 휴대폰은 축 단추', [
        ('맥', 'WB 판 높이를 TONE 에 맞춘다. 모드 목록은 판 안에서 굴러가고(아래 끝 흐림), FL 1–3 은 목록 아래 고정. 상하좌우 단추를 없애고 격자가 남은 높이를 다 쓴다(칸 11px, 격자 211px). 왼쪽에 값만'),
        ('휴대폰', '위아래로 쌓는 지금 배치. 모드 목록 줄 높이를 30px 로 낮춤(목록 전체 약 340px). 격자 왼쪽 B ▲▼, 아래 R ◀▶ 단추(44px), 칸 14px'),
        ('둘 다', '격자를 누르거나 끌면 점이 300ms 에 미끄러져 간다(지금과 같음)'),
    ], '맥에서 상하좌우 단추를 뺌 · 휴대폰 모드 목록 줄 높이 44 → 30px(사용자 지시)')
    body = f'''<div class="wbwrap"><div style="display:flex;flex-direction:column;gap:16px">{mac}{card}
<div class="notes"><b>정할 것</b> · 색온도(K)를 고르면 K 칸을 판 아래에 둘지(판이 92px 길어짐) 목록 칸 아래에 둘지. 맥에서 단추가 없어지므로 키보드 화살표로 격자를 한 칸씩 옮기게 한다(접근성).</div></div>{phone}</div>'''
    script = f'''const MODES = {json.dumps(MODES_WB)};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const sel = st.sel ?? 0, r = st.r ?? 2, b = st.b ?? -3;
    const fmt = (v) => (v > 0 ? '+' : v < 0 ? '−' : '') + Math.abs(v);
    const clamp = (v) => Math.max(-9, Math.min(9, v));
    const at = (cell) => [(1 + (r + 9) * cell + cell / 2) + 'px', (1 + (9 - b) * cell + cell / 2) + 'px'];
    const point = (cell) => (e) => {{
      const box = e.currentTarget.getBoundingClientRect();
      const c = (d) => clamp(Math.round((d - box.width / 2) / cell));
      this.setState({{ r: c(e.clientX - box.left), b: -c(e.clientY - box.top) }});
    }};
    const [mxMac, myMac] = at(11), [mxPh, myPh] = at(14);
    return {{
      spec: {{ title: '확정 · B1' }},
      wbModes: MODES.map((t, i) => ({{ t, cls: i === sel ? 'on' : '', pick: () => this.setState({{ sel: i }}) }})),
      shown: 'R ' + fmt(r) + '  B ' + fmt(b), shownR: 'R ' + fmt(r), shownB: 'B ' + fmt(b),
      mxMac, myMac, mxPh, myPh,
      pointMac: point(11), pointPhone: point(14),
      bUp: () => this.setState({{ b: clamp(b + 1) }}), bDown: () => this.setState({{ b: clamp(b - 1) }}),
      rUp: () => this.setState({{ r: clamp(r + 1) }}), rDown: () => this.setState({{ r: clamp(r - 1) }}),
    }};
  }}
}}'''
    return page('WB 판 확정', 'FINAL · WHITE BALANCE', 'WB 판',
                '확정안 B1. 맥(왼쪽)은 격자를 직접 눌러 고르고 상하좌우 단추가 없다. 휴대폰(오른쪽)은 지금처럼 축에 단추가 있다. 둘 다 눌러 볼 수 있다.',
                body, script, LENS_CSS + PICK_CSS + wb_css(), 1120)


# ================================================================ boot logo

SILVER, BODY, RED = '#ECE9E4', '#34373C', '#EA4A35'
SPIN = 'cubic-bezier(.2,.85,.25,1.12)'  # DialSpinLoader._spinCurve
DOTS_X = [40, 56, 72, 88, 104, 120, 136]


def mark_full():
    dots = ''.join(f'<circle class="d d{i}" cx="{x}" cy="112" r="4.5"/>' for i, x in enumerate(DOTS_X))
    return (f'<svg class="mk full" viewBox="24 24 208 208" aria-hidden="true">'
            f'<path fill="{SILVER}" d="M27.3 102A104 104 0 0 1 230.76 112L148 112A10 10 0 0 0 138 102Z"/>'
            f'<path fill="{BODY}" d="M230.76 112L148 112A10 10 0 0 1 138 122L24.17 122A104 104 0 1 0 230.76 112Z"/>{dots}</svg>')


def mark_small():
    return (f'<svg class="mk small" viewBox="24 24 208 208" aria-hidden="true">'
            f'<path fill="{SILVER}" d="M29.71 94A104 104 0 0 1 230.76 112L150 112A18 18 0 0 0 132 94Z"/>'
            f'<path fill="{BODY}" d="M230.76 112L150 112A18 18 0 0 1 132 130L24.02 130A104 104 0 1 0 230.76 112Z"/>'
            f'<circle cx="50" cy="112" r="12" fill="{RED}"/></svg>')


def boot_stage(kind):
    cards = ''.join(f'<div class="bc" style="--i:{i}"><b>C{i + 1}</b><span></span></div>' for i in range(6))
    return f'''<div class="bstage {kind}"><div class="bhead"><span class="spot"></span><span class="ttl">카메라</span><span class="line"></span></div>
<div class="bbody">{cards}</div>
<div class="fly"><div class="spin">{mark_full()}{mark_small()}</div></div><div class="model">X-T5</div></div>'''


BOOT_KINDS = [
    ('K1', 'J', '마크가 그대로 날아가 작아짐', '다이얼이 다 돌고 점 일곱 개가 켜진 그 마크가 왼쪽 위 제목 앞으로 날아가며 작아진다. 32px 아래로 작아지는 순간 점 일곱 개 줄이 빨간 점 하나로 바뀐다. 로고의 작은 크기 규칙(점 하나 판)을 그대로 쓴다'),
    ('K2', 'H', '슬롯이 제목을 끌어냄', 'K1 처럼 날아가 앉은 뒤, 마크의 가로 슬롯에서 선이 오른쪽으로 뻗으며 그 뒤로 제목 글자가 슬롯에서 빠져나오듯 드러난다. 로고의 일자 슬롯을 화면 제목과 잇는다'),
    ('K3', 'E', '제자리에서 흐려짐', '마크는 움직이지 않고, 점이 다 켜지면 200ms 에 흐려지며 같은 시간에 첫 화면이 나타난다. 왼쪽 위에 마크를 새로 두지 않아도 된다'),
]


def boot_css(scale=1.0, tag='bb'):
    # Stage is 380x640; the mark starts 120px in the middle and lands 22px at
    # the title's left (24, 38).
    css = f'''
.bstage{{position:relative;width:380px;height:640px;border-radius:28px;border:1px solid #3B3936;background:#131210;overflow:hidden;flex:none}}
.bhead{{position:absolute;left:24px;top:27px;right:24px;height:22px;display:flex;align-items:center;gap:8px}}
.bhead .spot{{width:22px;height:22px;flex:none}}
.bhead .ttl{{font-size:22px;font-weight:700;color:#EDEDEB;opacity:0}}
.bhead .line{{position:absolute;left:22px;top:10px;height:2px;width:120px;background:{SILVER};transform-origin:left;transform:scaleX(0);opacity:0}}
.bbody{{position:absolute;left:20px;right:20px;top:78px;display:flex;flex-direction:column;gap:8px;opacity:0}}
.bc{{height:56px;border:1px solid #2F2D2B;border-radius:8px;background:#1A1917;display:flex;align-items:center;gap:12px;padding:0 12px}}
.bc b{{font:700 22px 'Barlow Condensed',sans-serif;color:#9C9A96;width:34px}}
.bc span{{height:8px;width:50%;border-radius:4px;background:#2A2826}}
.bc:first-child{{border-color:#E85A47}}.bc:first-child b{{color:#E85A47}}
.fly{{position:absolute;left:190px;top:300px;width:0;height:0}}
.spin{{position:absolute;left:-60px;top:-60px;width:120px;height:120px}}
.mk{{position:absolute;inset:0;width:100%;height:100%}}
.mk.small{{opacity:0}}
.mk .d{{fill:#4A4844}}
.model{{position:absolute;left:0;right:0;top:384px;text-align:center;font:600 18px 'Barlow Condensed',sans-serif;letter-spacing:1px;color:#9C9A96;opacity:0}}
'''
    for p in (0, 1):
        s = f'.p{p}'
        css += common_kf(p)
        css += kf(p, 'spinin', 'from{transform:rotate(-150deg);opacity:0}25%{opacity:1}to{transform:none;opacity:1}')
        css += kf(p, 'litw', f'from{{fill:#4A4844;transform:scale(.6)}}to{{fill:{SILVER};transform:none}}')
        css += kf(p, 'litr', f'from{{fill:#4A4844;transform:scale(.6)}}to{{fill:{RED};transform:none}}')
        css += kf(p, 'land', 'from{left:190px;top:300px}to{left:35px;top:38px}')
        css += kf(p, 'shrink', 'from{left:-60px;top:-60px;width:120px;height:120px}to{left:-11px;top:-11px;width:22px;height:22px}')
        css += kf(p, 'swapout', 'from{opacity:1}to{opacity:0}')
        css += kf(p, 'swapin', 'from{opacity:0}to{opacity:1}')
        css += kf(p, 'ttlin', 'from{opacity:0;transform:translateX(-6px);filter:blur(4px)}to{opacity:1;transform:none;filter:none}')
        css += kf(p, 'pull', 'from{clip-path:inset(0 100% 0 0);opacity:1}to{clip-path:inset(0 0 0 0);opacity:1}')
        css += kf(p, 'lineout', '0%{transform:scaleX(0);opacity:1}60%{transform:scaleX(1);opacity:1}100%{transform:scaleX(1);opacity:0}')
        css += kf(p, 'markaway', 'from{opacity:1;transform:none}to{opacity:0;transform:scale(.96)}')
        css += f'''
{s} .bstage .spin{{transform-origin:center;animation:spinin{p} calc(860ms * {K}) {SPIN} both}}
{s} .bstage .model{{animation:swapin{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(1620ms * {K})}}
{s} .bstage .mk .d{{transform-box:fill-box;transform-origin:center}}
{s} .K1 .fly,{s} .K2 .fly{{animation:land{p} calc(440ms * {K}) {INOUT} both;animation-delay:calc(1900ms * {K})}}
{s} .K1 .spin,{s} .K2 .spin{{animation:spinin{p} calc(860ms * {K}) {SPIN} both,shrink{p} calc(440ms * {K}) {INOUT} forwards;animation-delay:0s,calc(1900ms * {K})}}
{s} .K1 .model,{s} .K2 .model,{s} .K3 .model{{animation:swapin{p} calc(300ms * {K}) {EASE} both,swapout{p} calc(150ms * {K}) {EASE} forwards;animation-delay:calc(1620ms * {K}),calc(1900ms * {K})}}
{s} .K1 .mk.full,{s} .K2 .mk.full{{animation:swapout{p} calc(120ms * {K}) linear forwards;animation-delay:calc(2200ms * {K})}}
{s} .K1 .mk.small,{s} .K2 .mk.small{{animation:swapin{p} calc(120ms * {K}) linear both;animation-delay:calc(2200ms * {K})}}
{s} .K1 .ttl{{animation:ttlin{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(2280ms * {K})}}
{s} .K1 .bbody{{animation:matscale{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(2320ms * {K})}}
{s} .K2 .line{{animation:lineout{p} calc(420ms * {K}) {EASE} both;animation-delay:calc(2340ms * {K})}}
{s} .K2 .ttl{{animation:pull{p} calc(260ms * {K}) {EASE} both;animation-delay:calc(2360ms * {K})}}
{s} .K2 .bbody{{animation:matscale{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(2560ms * {K})}}
{s} .K3 .fly{{animation:markaway{p} calc(200ms * {K}) {EASE} forwards;animation-delay:calc(1900ms * {K})}}
{s} .K3 .ttl{{animation:swapin{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(1900ms * {K})}}
{s} .K3 .bbody{{animation:swapin{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(1900ms * {K})}}
'''
        for i in range(7):
            css += f'{s} .bstage .mk .d{i}{{animation:{"litr" if i == 0 else "litw"}{p} calc(260ms * {K}) {EASE} both;animation-delay:calc({900 + 120 * i}ms * {K})}}\n'
    return css


BOOT_LOGO_CSS = '''
.bwrap{display:grid;grid-template-columns:repeat(3,1fr);gap:24px}
.bcol{display:flex;flex-direction:column;gap:12px;align-items:center}
.bcol .picked{align-self:stretch}
.stagebg{align-self:stretch;border-radius:20px;background:radial-gradient(ellipse 80% 60% at 50% 30%,#26241F,#141311 70%);border:1px solid #2A2826;padding:22px 0;display:flex;justify-content:center}
.rec2{font-size:11px;color:#E85A47;font-weight:700}
.logoref{display:flex;align-items:center;gap:22px;border:1px solid #2F2D2B;border-radius:14px;padding:14px 18px;background:#1A1917;margin-bottom:20px;font-size:13px;line-height:20px;color:#C9C7C2}
.logoref svg{width:72px;height:72px;flex:none}
.logoref .sm{width:28px;height:28px}
'''


def build_boot_logo():
    cols = ''
    for k, lens, title, desc in BOOT_KINDS:
        rec = '<span class="rec2">권장</span>' if k == 'K1' else ''
        cols += (f'<div class="bcol"><div class="stagebg">{boot_stage(k)}</div>'
                 f'<div class="picked"><div class="t">{lens_tag(lens)}{k} {title} {rec}</div><div>{desc}</div></div></div>')
    ref = (f'<div class="logoref">{mark_full().replace("class=\"mk full\"", "")}{mark_small().replace("class=\"mk small\"", "class=\"sm\"")}'
           '<div><b style="color:#EDEDEB">우리 로고</b> · 실버 위판과 검은 몸체로 나뉜 다이얼, 그 경계를 가로지르는 <b>일자 슬롯</b>과 슬롯 위 <b>점 일곱 개(C1–C7, 첫 점 빨강)</b>. '
           '32px 이하에서는 점이 뭉개져 <b>빨간 점 하나 판</b>으로 바뀐다(`brand_mark.dart`). 시작 화면(`DialSpinLoader.intro`)은 이 마크가 −150° 에서 살짝 지나쳤다 멈추며 돌아 들어오고(860ms), 점이 C1 부터 120ms 간격으로 켜진다. '
           '앞 시안의 "둥글게 놓인 점"은 이 로고와 달라 버렸다.</div></div>')
    body = f'''{ref}<div class="acts" style="margin-bottom:16px"><button class="replay" type="button" onClick="{{{{replay}}}}">다시 재생</button>{SPEEDS}</div>
<div class="bwrap {{{{stageCls}}}}" style="--k:{{{{k}}}}">{cols}</div>
<div class="notes" style="margin-top:16px"><b>시간</b> · 0–860ms 마크가 돌아 들어옴(지금 앱), 900–1620ms 점 일곱 개가 켜짐(지금 앱), 1620ms 기종 이름. 1900ms 부터 첫 화면으로 넘어감(K1·K2 날아감 440ms ease-in-out). 
앱에서는 저장소를 다 읽은 뒤에만 넘어가므로, 읽기가 늦으면 점이 다 켜진 채 기다린다(지금과 같음). <b>K1·K2 를 고르면</b> 첫 화면 제목 앞에 작은 마크(빨간 점 하나 판, 22px)가 늘 남는다.</div>'''
    script = SPEED_JS + '''
class Component extends DCLogic {
  renderVals() {
    const st = this.state || {};
    const tick = st.tick || 0, k = st.k || 1;
    const go = (patch) => this.setState({ ...patch, tick: tick + 1 });
    return { k, stageCls: 'p' + (tick % 2), spec: { title: 'K1 · K2 · K3' }, speeds: speedChips(k, go), replay: () => go({}) };
  }
}'''
    return page('시작 로고 연결', 'FINAL · BOOT → LOGO', '시작 화면 → 로고',
                '시작 다이얼은 우리 로고 그 자체다. 다 돈 로고가 첫 화면으로 어떻게 넘어갈지 세 안. K1 을 권한다.',
                body, script, LENS_CSS + PICK_CSS + BOOT_LOGO_CSS + boot_css(), 1180)


BOARDS = {
    'FinalWait.dc.html': build_wait,
    'FinalSignIn.dc.html': build_sign,
    'FinalRest.dc.html': build_rest,
    'FinalPopup.dc.html': build_popup,
    'FinalWb.dc.html': build_wb,
    'BootLogo.dc.html': build_boot_logo,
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
