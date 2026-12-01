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
     '돌아 들어와 점 일곱 개가 켜진 로고가 왼쪽 위 카메라 막대의 마크 자리로 날아가며 작아지고, 32px 아래에서 점 하나 판으로 바뀐다. 막대와 화면이 그 뒤에 또렷해진다. 자세히는 BootLogo 보드',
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
<div class="notes" style="margin-top:16px"><b>앱에 넣을 때</b> · 앱 시작 로고는 위 카메라 막대에 이미 있는 28px 마크 자리로 앉는다(새 마크 없음). 시안의 곡선 ease-in-out(0.77, 0, 0.175, 1)과 서랍 곡선(0.32, 0.72, 0, 1)은 앱 디자인 값에 아직 없다.</div>'''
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
    return f'''<div class="bstage {kind}"><div class="bhead"><span class="spot"></span><span class="ttl"><i></i>카메라 없음</span><span class="line"></span></div>
<div class="bbody"><div class="tabt">카메라</div>{cards}</div>
<div class="fly"><div class="spin">{mark_full()}{mark_small()}</div></div><div class="model">X-T5</div></div>'''


BOOT_KINDS = [
    ('K1', 'J', '마크가 그대로 날아가 작아짐', '다이얼이 다 돌고 점 일곱 개가 켜진 그 마크가 왼쪽 위 카메라 막대의 28px 마크 자리(앱에 이미 있음)로 날아가며 작아진다. 32px 아래로 작아지는 순간 점 일곱 개 줄이 빨간 점 하나로 바뀐다. 로고의 작은 크기 규칙(점 하나 판)을 그대로 쓴다'),
    ('K2', 'H', '슬롯이 제목을 끌어냄', 'K1 처럼 날아가 앉은 뒤, 마크의 가로 슬롯에서 선이 오른쪽으로 뻗으며 그 뒤로 제목 글자가 슬롯에서 빠져나오듯 드러난다. 로고의 일자 슬롯을 화면 제목과 잇는다'),
    ('K3', 'E', '제자리에서 흐려짐', '마크는 움직이지 않고, 점이 다 켜지면 200ms 에 흐려지며 같은 시간에 첫 화면이 나타난다. 왼쪽 위에 마크를 새로 두지 않아도 된다'),
]


def boot_css(scale=1.0, tag='bb'):
    # Stage is 380x640; the mark starts 120px in the middle and lands as the
    # camera bar's 28px mark (centre 30, 26), which the app already has.
    css = f'''
.bstage{{position:relative;width:380px;height:640px;border-radius:28px;border:1px solid #3B3936;background:#131210;overflow:hidden;flex:none}}
.bhead{{position:absolute;left:16px;top:12px;right:16px;height:28px;display:flex;align-items:center;gap:10px}}
.bhead::after{{content:'';position:absolute;left:-16px;right:-16px;top:40px;border-top:1px solid #262523}}
.bhead .spot{{width:28px;height:28px;flex:none}}
.bhead .ttl{{font-size:12px;color:#9C9A96;opacity:0;display:flex;align-items:center;gap:8px}}
.bhead .ttl i{{width:8px;height:8px;border-radius:50%;background:#5E5C59}}
.bhead .line{{position:absolute;left:28px;top:13px;height:2px;width:90px;background:{SILVER};transform-origin:left;transform:scaleX(0);opacity:0}}
.bbody{{position:absolute;left:20px;right:20px;top:66px;display:flex;flex-direction:column;gap:8px;opacity:0}}
.tabt{{font-size:24px;font-weight:700;color:#EDEDEB;margin-bottom:6px}}
.bc{{height:56px;border:1px solid #2F2D2B;border-radius:8px;background:#1A1917;display:flex;align-items:center;gap:12px;padding:0 12px}}
.bc b{{font:700 22px 'Barlow Condensed',sans-serif;color:#9C9A96;width:34px}}
.bc span{{height:8px;width:50%;border-radius:4px;background:#2A2826}}
.tabt + .bc{{border-color:#E85A47}}.tabt + .bc b{{color:#E85A47}}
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
        css += kf(p, 'land', 'from{left:190px;top:300px}to{left:30px;top:26px}')
        css += kf(p, 'shrink', 'from{left:-60px;top:-60px;width:120px;height:120px}to{left:-14px;top:-14px;width:28px;height:28px}')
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
앱에서는 저장소를 다 읽은 뒤에만 넘어가므로, 읽기가 늦으면 점이 다 켜진 채 기다린다(지금과 같음). <b>앉는 곳</b>은 앱 위 카메라 막대 왼쪽의 28px 마크(`CameraBar`, 휴대폰·맥 모두 있음)라 새로 둘 것이 없다.</div>'''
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

# ================================================================ logo motion

def logo_css():
    css = f'''
.lwrap{{display:grid;grid-template-columns:440px minmax(0,1fr);gap:40px;align-items:start}}
.lp .bg{{position:absolute;inset:0}}
.cbar{{position:absolute;left:0;right:0;top:0;height:52px;border-bottom:1px solid #262523;display:flex;align-items:center;gap:10px;padding:0 16px;font-size:12px;color:#9C9A96}}
.cbar .m28{{width:28px;height:28px}}
.cbar i{{width:8px;height:8px;border-radius:50%;background:#5E5C59}}
.lp .tt{{position:absolute;left:20px;top:70px;font-size:24px;font-weight:700}}
.lp .rw{{position:absolute;left:16px;right:16px;height:56px;border:1px solid #2F2D2B;border-radius:8px;background:#1A1917}}
.sbar{{position:absolute;left:0;right:0;bottom:64px;height:48px;border-top:1px solid #262523;display:flex;align-items:center;gap:10px;padding:0 16px;font-size:13px;color:#9C9A96;background:#131210}}
.sbar .in{{appearance:none;margin-left:auto;border:1px solid #3B3936;background:transparent;color:#EDEDEB;height:32px;padding:0 14px;border-radius:8px;font:600 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.sbar .ok{{margin-left:auto;color:#3FB27F;font-weight:600}}
.scrim{{position:absolute;inset:0;background:rgba(0,0,0,.5);z-index:5;border:0;padding:0;cursor:pointer}}
.dlg{{position:absolute;z-index:6;left:20px;right:20px;top:150px;border-radius:14px;border:1px solid #3B3936;background:#1A1917;overflow:hidden;box-shadow:0 24px 60px rgba(0,0,0,.5)}}
.ph{{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 6px 0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 14px 'Barlow Condensed',sans-serif;letter-spacing:.08em}}
.ph button{{appearance:none;border:0;background:transparent;width:28px;height:28px;font-size:18px;color:#5C5954;cursor:pointer}}
.db{{padding:16px;display:flex;flex-direction:column;gap:12px}}
.lmark{{align-self:center;width:64px;height:64px;position:relative}}
.lmark .mk{{position:absolute;inset:0;width:100%;height:100%}}
.fld{{display:flex;flex-direction:column;gap:4px;font-size:12px;color:#9C9A96}}
.fld i{{font-style:normal;height:40px;border:1px solid #3B3936;border-radius:8px;background:#131210;display:flex;align-items:center;padding:0 12px;font-size:14px;color:#EDEDEB;transition:opacity 200ms}}
.busy .fld i{{opacity:.5}}
.fail .pw i{{border-color:#E85A47}}
.msg{{margin:0;font-size:12px;color:#E85A47}}
.btns{{display:flex;justify-content:flex-end;gap:8px}}
.ob{{height:40px;padding:0 14px;border:1px solid #3B3936;border-radius:8px;display:flex;align-items:center;font-size:13px;color:#C9C7C2}}
.fb{{appearance:none;border:0;height:40px;padding:0 16px;border-radius:8px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.flow2{{border:1px solid #2F2D2B;border-radius:14px;background:#1A1917;overflow:hidden}}
.flow2 .h{{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 13px 'Barlow Condensed',sans-serif;letter-spacing:.08em}}
.flow2 .h span{{font:600 11px -apple-system,'Noto Sans KR',sans-serif;letter-spacing:0;color:#5C5954}}
.steps{{display:grid;grid-template-columns:repeat(4,1fr);gap:10px;padding:12px}}
.steps div{{border:1px solid #2F2D2B;border-radius:10px;padding:10px 12px;font-size:12.5px;line-height:19px;color:#C9C7C2;background:#141311}}
.steps b{{display:block;color:#EDEDEB;font-size:13px;margin-bottom:4px}}
.tbl{{padding:4px 0 8px}}
.tr{{display:grid;grid-template-columns:190px 160px 1fr 1fr;gap:12px;padding:9px 14px;border-top:1px solid #262523;font-size:12.5px;line-height:19px;color:#C9C7C2;align-items:center}}
.tr.h2{{color:#6E6C68;font-size:11.5px;font-weight:600;border-top:0}}
.tr > span:first-child{{color:#EDEDEB;font-weight:600}}
.tr code{{font-size:11.5px;color:#9C9A96}}
.cmp2{{display:flex;gap:18px;padding:12px;align-items:center}}
.cmp2 .box{{flex:1;display:flex;align-items:center;gap:14px;border:1px solid #2F2D2B;border-radius:10px;padding:12px 14px;background:#141311;font-size:12.5px;line-height:19px;color:#C9C7C2}}
.cmp2 .box em{{font-style:normal;font:600 11px 'Barlow Condensed',sans-serif;letter-spacing:.1em;color:#9C9A96;display:block}}
.cmp2 .box.b em{{color:#E85A47}}
.sp{{width:56px;height:56px;flex:none;position:relative}}
.sp .mk{{position:absolute;inset:0;width:100%;height:100%}}
'''
    for p in (0, 1):
        s = f'.p{p}'
        css += common_kf(p)
        css += kf(p, 'grow9', 'from{opacity:0;transform:scale(.9)}to{opacity:1;transform:none}')
        css += kf(p, 'spinin', 'from{transform:rotate(-150deg);opacity:0}25%{opacity:1}to{transform:none;opacity:1}')
        css += kf(p, 'sweep', f'0%{{fill:{SILVER};transform:none}}40%{{fill:{RED};transform:scale(1.8)}}100%{{fill:{SILVER};transform:none}}')
        css += kf(p, 'sweepr', f'0%{{transform:none}}40%{{transform:scale(1.8)}}100%{{transform:none}}')
        css += kf(p, 'wait', f'0%{{fill:{SILVER};transform:none}}10%{{fill:{RED};transform:scale(1.8)}}26%{{transform:none}}100%{{fill:{SILVER};transform:none}}')
        css += kf(p, 'waitr', '0%{transform:none}10%{transform:scale(1.8)}26%,100%{transform:none}')
        css += kf(p, 'dim', '0%,100%{opacity:1}15%,70%{opacity:.25}')
        css += kf(p, 'turn', 'from{transform:rotate(0)}to{transform:rotate(360deg)}')
        css += kf(p, 'breathe', '0%,100%{transform:none;opacity:1}45%{transform:scale(1.35);opacity:.8}')
        css += f'''
{s}.opened .dlg{{animation:grow9{p} calc(300ms * {K}) {SPRING} both}}
{s} .scrim{{animation:fadein{p} calc(300ms * {K}) linear both}}
{s}.closing .dlg,{s}.closing .scrim{{animation:fadeout{p} calc(200ms * {K}) linear both}}
{s}.closing .lmark .d,{s}.closing .lmark .mk,{s}.closing .cmark .d,{s}.closing .cmark .mk,{s}.closing .cmark .needle,{s}.closing .shut,{s}.closing .br,{s}.closing .br i{{animation:none!important}}
{s}.opened .lmark .mk{{animation:spinin{p} calc(440ms * {K}) {SPIN} both;animation-delay:calc(120ms * {K})}}
{s} .lmark .d{{transform-box:fill-box;transform-origin:center}}
{s}.fail .pw{{animation:shake{p} calc(300ms * {K}) {EASE} both}}
{s}.fail .lmark .d:not(.d0){{animation:dim{p} calc(700ms * {K}) {EASE} both}}
{s} .now .sp .mk{{animation:turn{p} calc(1600ms * {K}) linear infinite}}
{s} .new .sp .mk circle{{transform-box:fill-box;transform-origin:center;animation:breathe{p} calc(1600ms * {K}) {EASE} infinite}}
{s}.synced .sbar .ok{{animation:mat{p} calc(300ms * {K}) {EASE} both}}
'''
        for i in range(7):
            sw = 'sweepr' if i == 0 else 'sweep'
            wt = 'waitr' if i == 0 else 'wait'
            css += f'{s}.opened .lmark .d{i}{{animation:{sw}{p} calc(300ms * {K}) {EASE} both;animation-delay:calc({460 + 40 * i}ms * {K})}}\n'
            css += f'{s}.busy .lmark .d{i}{{animation:{wt}{p} calc(1600ms * {K}) linear infinite;animation-delay:calc({200 * i}ms * {K})}}\n'
            css += f'{s}.done .lmark .d{i}{{animation:{sw}{p} calc(360ms * {K}) {EASE} both}}\n'
    return css


def build_logo_motion():
    rows = ''.join(f'<div class="rw" style="top:{112 + 64 * i}px"></div>' for i in range(4))
    small = mark_small().replace('class="mk small"', 'class="m28"')
    dlg = f'''<sc-if value="{{{{open}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="scrim" aria-label="닫기" onClick="{{{{close}}}}"></button>
<div class="dlg" role="dialog" aria-label="로그인"><div class="ph">SIGN IN<button type="button" aria-label="닫기" onClick="{{{{close}}}}">×</button></div>
<div class="db"><div class="lmark">{mark_full().replace('class="mk full"', 'class="mk"')}</div>
<div class="fld"><span>이메일</span><i>photo@example.com</i></div><div class="fld pw"><span>비밀번호</span><i>••••••••</i></div>
<sc-if value="{{{{failed}}}}" hint-placeholder-val="{{{{ false }}}}"><p class="msg">이메일이나 비밀번호가 맞지 않습니다</p></sc-if>
<div class="btns"><span class="ob">계정 만들기</span><button type="button" class="fb" onClick="{{{{submit}}}}">{{{{fbText}}}}</button></div></div></div></sc-if>'''
    screen = f'''<div class="screen lp {{{{stageCls}}}}" style="--k:{{{{k}}}}"><div class="bg"><div class="cbar">{small}<i></i>카메라 없음</div><div class="tt">카메라</div>{rows}</div>
<div class="sbar"><span>{{{{syncText}}}}</span>
<sc-if value="{{{{signedOut}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="in" onClick="{{{{show}}}}">로그인</button></sc-if>
<sc-if value="{{{{signedIn}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="ok">로그인됨</span></sc-if></div>
{dlg}<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    card = picked('H', 'H1 로그인 · 실제 로고로', [
        ('열 때', '팝업은 지금 앱 그대로(90% 에서 되튀며 커짐). 안의 로고만 시작 화면처럼 −150° 에서 돌아 들어오고(440ms), 이어서 점이 C1→C7 로 한 번 빨갛게 커졌다 돌아온다(40ms 간격)'),
        ('로그인 중', '로고는 돌지 않는다. 슬롯 위 점이 C1 부터 차례로 빨갛게 커졌다 돌아오기를 되풀이한다(연결 대기 다이얼과 같은 1.6초 주기)'),
        ('되면', '점 일곱 개가 함께 한 번 빨갛게 커졌다 돌아오고, 0.44초 뒤 팝업이 닫힌다(지금처럼 흐려짐). 아래 막대가 "로그인됨" 으로 바뀌고 동기화가 시작된다'),
        ('틀리면', '빨간 첫 점만 남고 나머지 점이 잠깐 꺼졌다 돌아온다. 비밀번호 칸이 흔들리고 빨간 테두리'),
        ('크기', '점이 보이도록 팝업 로고를 44 → 64px. 44px 에서는 점 반지름이 1px 아래라 움직임이 안 보인다'),
    ], '둥근 눈금 점 대신 로고의 일자 슬롯 점이 움직인다')
    flow = '''<div class="flow2"><div class="h">SIGN-IN FLOW<span>로그인이 일어나는 곳 (코드 확인)</span></div><div class="steps">
<div><b>1 · 들어가는 곳은 하나</b>아래 동기화 막대의 로그인 아이콘(`sync_bar.dart`). 맥·휴대폰 모두 같은 팝업(`showSignIn`)</div>
<div><b>2 · 팝업</b>왼쪽 휴대폰의 H1. 화면은 바뀌지 않고 그 위에 뜬다</div>
<div><b>3 · 된 뒤</b>팝업이 닫히면 바로 동기화. 막대 아이콘이 일하는 동안 돈다(지금 앱 StateIcon)</div>
<div><b>4 · 이미 로그인돼 있을 때</b>앱을 열면 저장된 로그인으로 팝업 없이 시작. 시작 로고(K1)가 위 막대 마크로 앉은 뒤 동기화 아이콘만 바뀐다</div></div></div>'''
    logo_rows = [
        ('앱 시작', 'dial_spin_loader · main', '로고가 돌아 들어오고 점 일곱 개가 켜진 뒤 화면이 통째로 바뀜', 'K1: 그 로고가 위 카메라 막대의 28px 마크 자리로 날아가 앉음(그 자리에 마크가 이미 있어 새로 둘 것 없음)'),
        ('위 카메라 막대 마크', 'app_shell CameraBar', '28px 작은 로고(점 하나), 멈춤', '그대로. 앱 시작이 여기서 끝난다'),
        ('로그인 팝업 마크', 'sign_in_page', '44px 로고, 멈춤', 'H1(왼쪽): 64px, 돌아 들어옴 · 점이 슬롯을 따라 움직임'),
        ('카메라 기다림·읽기 다이얼', 'DialSpinLoader.waiting · (model)', '점이 슬롯을 따라 차례로 빨갛게 커짐', '그대로(로고 움직임의 기준)'),
        ('작업 중 표시 BrandSpinner', 'brand_spinner · 3곳', '작은 로고가 통째로 계속 돎', '아래 비교: 돌지 않고 빨간 점만 숨쉬듯(정할 것)'),
    ]
    tbl = '<div class="tbl"><div class="tr h2"><span>로고가 쓰이는 곳</span><span>코드</span><span>지금</span><span>확정·제안</span></div>' + ''.join(
        f'<div class="tr"><span>{a}</span><code>{b}</code><span>{c}</span><span>{d}</span></div>' for a, b, c, d in logo_rows) + '</div>'
    cmp = (f'<div class="cmp2 {{{{stageCls}}}}" style="--k:{{{{k}}}}"><div class="box now"><div class="sp">{mark_small()}</div><div><em>지금 · 통째로 돎</em>사진 상세·복원·카메라 막대에서 일하는 동안. 로그인 단추에서 어색하다고 했던 "도는 마크"와 같은 움직임</div></div>'
           f'<div class="box new b"><div class="sp">{mark_small()}</div><div><em>제안 · 빨간 점만 숨쉼</em>로고는 서 있고, 작은 로고의 빨간 점 하나가 1.6초에 한 번 커졌다 돌아온다. 큰 로고의 점 움직임과 같은 말</div></div></div>')
    cmp = cmp.replace('class="mk small"', 'class="mk"')
    body = f'''<div class="lwrap">
  <div class="stagewrap"><div class="phone">{screen}</div></div>
  <div class="rail">{card}
    <div class="acts"><button class="replay" type="button" onClick="{{{{reopen}}}}">팝업 다시 열기</button><sc-for list="{{{{results}}}}" as="r" hint-placeholder-count="2"><button type="button" class="ghost {{{{r.cls}}}}" onClick="{{{{r.pick}}}}">{{{{r.t}}}}</button></sc-for>{SPEEDS}</div>
    {flow}
    <div class="flow2"><div class="h">LOGO IN THE APP<span>로고 움직임 한 가지 말로</span></div>{tbl}{cmp}</div>
  </div></div>'''
    script = SPEED_JS + '''
class Component extends DCLogic {
  renderVals() {
    const st = this.state || {};
    const tick = st.tick || 0, k = st.k || 1;
    const open = st.open ?? true, phase = st.phase || 'idle', wrong = !!st.wrong;
    const go = (patch) => { clearTimeout(this._t); this.setState({ open: true, phase: 'idle', closing: false, synced: false, ...patch, tick: (this.state && this.state.tick || 0) + 1, openTick: (this.state && this.state.tick || 0) + 1 }); };
    const later = (ms, fn) => { clearTimeout(this._t); this._t = setTimeout(fn, ms * (this.state.k || 1)); };
    const closeNow = (patch) => {
      this.setState({ closing: true, tick: (this.state.tick || 0) + 1 });
      later(220, () => this.setState({ open: false, closing: false, phase: 'idle', ...patch, tick: (this.state.tick || 0) + 1 }));
    };
    return {
      k, stageCls: ['p' + (tick % 2), phase, open && tick === (st.openTick ?? 0) ? 'opened' : '', st.closing ? 'closing' : '', st.synced ? 'synced' : ''].join(' '),
      open, failed: phase === 'fail',
      fbText: phase === 'busy' ? '로그인 중' : '로그인',
      signedOut: !st.synced, signedIn: !!st.synced,
      syncText: st.synced ? '방금 동기화' : '동기화 안 함',
      spec: { title: 'H1 · 실제 로고' },
      speeds: speedChips(k, go),
      results: [
        { t: '결과: 성공', cls: wrong ? '' : 'on', pick: () => this.setState({ wrong: false }) },
        { t: '결과: 틀린 비밀번호', cls: wrong ? 'on' : '', pick: () => this.setState({ wrong: true }) },
      ],
      show: () => go({}), reopen: () => go({}), close: () => closeNow({}),
      submit: () => {
        if (phase === 'busy' || phase === 'done') return;
        this.setState({ phase: 'busy', tick: tick + 1 });
        later(1800, () => {
          if (this.state.wrong) return this.setState({ phase: 'fail', tick: (this.state.tick || 0) + 1 });
          this.setState({ phase: 'done', tick: (this.state.tick || 0) + 1 });
          later(440, () => closeNow({ synced: true }));
        });
      },
    };
  }
}'''
    return page('로고 움직임과 로그인', 'FINAL · LOGO & SIGN IN', '로그인 · 로고 움직임',
                '로그인 H1 을 실제 로고(일자 슬롯과 점 일곱 개)로 다시 그렸다. 로그인이 일어나는 길과, 로고가 쓰이는 다른 곳의 움직임을 한 가지 말로 맞춘다.',
                body, script, LENS_CSS + PICK_CSS + logo_css(), 1300)

# ================================================================ camera sign-in

CAM_OPTS = [
    ('A1', '노출계', {
        'what': '로고의 일자 슬롯이 뷰파인더의 노출 막대가 된다. 빨간 첫 점(로고의 상징)은 제자리에 두고, 슬롯 위에 눈금과 작은 빨간 삼각 바늘이 비친다. 열면 바늘이 왼쪽 끝에서 가운데(0)로 한 번 쓸려 가고, 로그인 중엔 가운데를 두고 좌우로 흔들리며 빛을 잰다. 되면 0 에 딱 멈추며 점 일곱 개가 함께 밝아지고, 틀리면 바늘이 왼쪽 끝(어두움)으로 떨어져 두 번 깜빡인다',
        'time': '쓸림 440 · 흔들림 900(ease-in-out, 왕복) · 멈춤 300', 'feel': '로고 모양 그대로 카메라 계기가 됨. 가장 로고다움',
        'why': '로고의 슬롯을 노출계 막대로, 빨간 첫 점은 그대로 · 돌지 않음'}),
    ('A2', 'AF 초점', {
        'what': '열면 로고가 흐린 채로 나타나고 네 귀퉁이 초점 괄호가 바깥에서 조여 들어오며 또렷해진다. 로그인 중엔 초점을 찾듯 로고가 살짝 흐려졌다 맑아지기를 되풀이하고 괄호가 숨쉰다. 되면 괄호가 딱 붙으며 초록으로 두 번 깜빡이고(초점 맞음), 틀리면 빨간 괄호가 깜빡인다',
        'time': '조임 300 · 찾기 1200(왕복) · 맞음 2×120', 'feel': '셔터 반누름 그대로. 성공·실패가 카메라 표시와 같은 색',
        'why': '카메라의 초점 확인(초록)·실패(빨강) 말을 그대로'}),
    ('A3', '조리개', {
        'what': '로고가 육각 조리개 뒤에 있다. 열면 조리개가 열리며 로고가 드러나고, 로그인 중엔 조리개가 조금 조였다 풀리기를 되풀이한다. 되면 활짝 열리고, 틀리면 거의 닫혔다가 다시 열린다',
        'time': '열림 440 · 조임 1000(왕복) · 활짝 300', 'feel': '렌즈 느낌이 가장 강함. 화려한 편',
        'why': 'clip-path 육각형만 움직임 · 드문 순간이라 맛을 냄'}),
    ('A4', '기록등과 셔터', {
        'what': '로그인 중엔 로고의 첫 빨간 점이 카드 기록등처럼 깜빡인다. 되면 셔터를 누른 듯 로고 위아래로 검은 막이 80ms 에 닫혔다 열리며(뷰파인더 블랙아웃) 점 일곱 개가 켜진다. 틀리면 기록등이 빨갛게 켜진 채 멈추고 칸이 흔들린다',
        'time': '깜빡임 600 · 닫힘 80 + 열림 160', 'feel': '찍었다는 손맛. 가장 짧고 또렷함',
        'why': '셔터 블랙아웃은 결과(성공)에만 한 번'}),
]


def cam_css():
    css = f'''
.cmark{{align-self:center;width:116px;height:116px;position:relative}}
.cmark .mk{{position:absolute;left:10px;top:10px;width:96px;height:96px}}
.cmark .d{{fill:{SILVER}}}.cmark .d0{{fill:{RED}}}
.cmark .needle{{fill:{RED}}}
.cmark .ticks{{opacity:0}}
.cmark .needle{{display:none}}.A1 .cmark .needle{{display:block}}
.br{{position:absolute;inset:0;display:none}}.A2 .br{{display:block}}
.br i{{position:absolute;width:14px;height:14px;border-color:#EDEDEB;border-style:solid;border-width:0}}
.br i:nth-child(1){{left:0;top:0;border-left-width:2px;border-top-width:2px}}
.br i:nth-child(2){{right:0;top:0;border-right-width:2px;border-top-width:2px}}
.br i:nth-child(3){{left:0;bottom:0;border-left-width:2px;border-bottom-width:2px}}
.br i:nth-child(4){{right:0;bottom:0;border-right-width:2px;border-bottom-width:2px}}
.iris{{position:absolute;left:10px;top:10px;width:96px;height:96px;border-radius:50%;display:none;background:repeating-conic-gradient(from 15deg,#1E1D1B 0 30deg,#141311 30deg 60deg)}}
.A3 .iris{{display:block}}
.A3 .cmark .mk{{z-index:1}}
.shut{{position:absolute;left:6px;right:6px;height:50%;background:#0B0A09;display:none;z-index:2;transform:scaleY(0)}}
.shut.t{{top:0;transform-origin:top}}.shut.b{{bottom:0;transform-origin:bottom}}
.A4 .shut{{display:block}}
'''
    hexo = lambda r, a=0: 'polygon(' + ','.join(
        f'{50 + r * __import__("math").cos(__import__("math").radians(a + 60 * i)):.1f}% {50 + r * __import__("math").sin(__import__("math").radians(a + 60 * i)):.1f}%' for i in range(6)) + ')'
    for p in (0, 1):
        s = f'.p{p}'
        css += kf(p, 'meteropen', 'from{transform:translateX(-48px)}to{transform:none}')
        css += kf(p, 'meterhunt', '0%{transform:translateX(-22px)}100%{transform:translateX(18px)}')
        css += kf(p, 'meterset', 'from{transform:translateX(10px)}to{transform:none}')
        css += kf(p, 'meterfail', '0%{transform:none}35%{transform:translateX(-48px)}100%{transform:translateX(-48px)}')
        css += kf(p, 'blink2', '0%,100%{opacity:1}20%,60%{opacity:.15}40%,80%{opacity:1}')
        css += kf(p, 'tickin', 'from{opacity:0}to{opacity:1}')
        css += kf(p, 'allon', f'0%{{fill:{SILVER}}}40%{{fill:#FFFFFF;transform:scale(1.5)}}100%{{fill:{SILVER};transform:none}}')
        css += kf(p, 'allonr', f'0%{{fill:{RED}}}40%{{fill:{RED};transform:scale(1.5)}}100%{{fill:{RED};transform:none}}')
        css += kf(p, 'afopen', 'from{transform:scale(1.35);opacity:0}to{transform:none;opacity:1}')
        css += kf(p, 'afblur', 'from{filter:blur(5px)}to{filter:none}')
        css += kf(p, 'afhunt', '0%,100%{filter:blur(0)}50%{filter:blur(2.5px)}')
        css += kf(p, 'afbreath', '0%,100%{transform:none}50%{transform:scale(1.08)}')
        css += kf(p, 'afok', '0%{transform:scale(1.08)}30%{transform:scale(.94)}100%{transform:none}')
        css += kf(p, 'green2', '0%,100%{border-color:#3FB27F}25%,75%{border-color:transparent}50%{border-color:#3FB27F}')
        css += kf(p, 'red2', '0%,100%{border-color:#E85A47}25%,75%{border-color:transparent}50%{border-color:#E85A47}')
        css += kf(p, 'irisopen', f'from{{clip-path:{hexo(6, 0)}}}to{{clip-path:{hexo(72, 30)}}}')
        css += kf(p, 'irisbusy', f'0%,100%{{clip-path:{hexo(72, 30)}}}50%{{clip-path:{hexo(36, 10)}}}')
        css += kf(p, 'irisok', f'from{{clip-path:{hexo(36, 10)}}}to{{clip-path:{hexo(80, 30)}}}')
        css += kf(p, 'irisfail', f'0%{{clip-path:{hexo(72, 30)}}}40%{{clip-path:{hexo(8, -10)}}}100%{{clip-path:{hexo(72, 30)}}}')
        css += kf(p, 'lamp', '0%,100%{opacity:1}50%{opacity:.2}')
        css += kf(p, 'shutter', '0%{transform:scaleY(0)}33%{transform:scaleY(1)}100%{transform:scaleY(0)}')
        css += f'''
{s}.A1.opened .cmark .needle{{animation:meteropen{p} calc(440ms * {K}) {EASE} both;animation-delay:calc(200ms * {K})}}
{s}.A1.opened .cmark .ticks{{animation:tickin{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(200ms * {K})}}
{s}.A1 .cmark .ticks{{opacity:1}}
{s}.A1.busy .cmark .needle{{animation:meterhunt{p} calc(450ms * {K}) {INOUT} infinite alternate}}
{s}.A1.done .cmark .needle{{animation:meterset{p} calc(300ms * {K}) {EASE} both}}
{s}.A1.fail .cmark .needle{{animation:meterfail{p} calc(300ms * {K}) {EASE} both,blink2{p} calc(600ms * {K}) linear both;animation-delay:0s,calc(300ms * {K})}}
{s}.A2.opened .br{{animation:afopen{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(120ms * {K})}}
{s}.A2.opened .cmark .mk{{animation:afblur{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(240ms * {K})}}
{s}.A2.busy .cmark .mk{{animation:afhunt{p} calc(1200ms * {K}) {INOUT} infinite}}
{s}.A2.busy .br{{animation:afbreath{p} calc(1200ms * {K}) {INOUT} infinite}}
{s}.A2.done .br{{animation:afok{p} calc(240ms * {K}) {EASE} both}}
{s}.A2.done .br i{{animation:green2{p} calc(480ms * {K}) linear both}}
{s}.A2.fail .br i{{animation:red2{p} calc(480ms * {K}) linear both}}
{s}.A2.fail .cmark .mk{{filter:blur(2px)}}
{s}.A3.opened .cmark .mk{{animation:irisopen{p} calc(440ms * {K}) {EASE} both;animation-delay:calc(150ms * {K})}}
{s}.A3.busy .cmark .mk{{animation:irisbusy{p} calc(1000ms * {K}) {INOUT} infinite}}
{s}.A3.done .cmark .mk{{animation:irisok{p} calc(300ms * {K}) {EASE} both}}
{s}.A3.fail .cmark .mk{{animation:irisfail{p} calc(600ms * {K}) {INOUT} both}}
{s}.A4.busy .cmark .d0{{animation:lamp{p} calc(600ms * {K}) {INOUT} infinite}}
{s}.A4.done .shut{{animation:shutter{p} calc(240ms * {K}) {EASE} both}}
{s}.A4.fail .pw,{s}.A1.fail .pw,{s}.A2.fail .pw,{s}.A3.fail .pw{{animation:shake{p} calc(300ms * {K}) {EASE} both}}
'''
        for i in range(7):
            # The red first dot keeps its colour (the logo's mark); it only grows.
            name = 'allonr' if i == 0 else 'allon'
            css += f'{s}.A1.done .cmark .d{i},{s}.A4.done .cmark .d{i}{{transform-box:fill-box;transform-origin:center;animation:{name}{p} calc(360ms * {K}) {EASE} both;animation-delay:calc({120 + 20 * i}ms * {K})}}\n'
    return css


def cam_mark():
    ticks = ''.join(f'<rect x="{x - .6}" y="{96 if i % 3 == 0 else 99}" width="1.2" height="{6 if i % 3 == 0 else 3}" fill="#9C9A96"/>'
                    for i, x in enumerate(range(40, 137, 8)))
    m = mark_full().replace('class="mk full"', 'class="mk"')
    m = m.replace('</svg>', f'<g class="ticks">{ticks}</g><path class="needle" d="M82.5 84H93.5L88 93Z"/></svg>')
    return (f'<div class="cmark"><div class="iris"></div>{m}<span class="shut t"></span><span class="shut b"></span>'
            '<div class="br"><i></i><i></i><i></i><i></i></div></div>')


def build_cam_signin():
    rows = ''.join(f'<div class="rw" style="top:{112 + 64 * i}px"></div>' for i in range(4))
    small = mark_small().replace('class="mk small"', 'class="m28"')
    dlg = f'''<sc-if value="{{{{open}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="scrim" aria-label="닫기" onClick="{{{{close}}}}"></button>
<div class="dlg" role="dialog" aria-label="로그인"><div class="ph">SIGN IN<button type="button" aria-label="닫기" onClick="{{{{close}}}}">×</button></div>
<div class="db">{cam_mark()}
<div class="fld"><span>이메일</span><i>photo@example.com</i></div><div class="fld pw"><span>비밀번호</span><i>••••••••</i></div>
<sc-if value="{{{{failed}}}}" hint-placeholder-val="{{{{ false }}}}"><p class="msg">이메일이나 비밀번호가 맞지 않습니다</p></sc-if>
<div class="btns"><span class="ob">계정 만들기</span><button type="button" class="fb" onClick="{{{{submit}}}}">{{{{fbText}}}}</button></div></div></div></sc-if>'''
    screen = f'''<div class="screen lp {{{{stageCls}}}}" style="--k:{{{{k}}}}"><div class="bg"><div class="cbar">{small}<i></i>카메라 없음</div><div class="tt">카메라</div>{rows}</div>
<div class="sbar"><span>{{{{syncText}}}}</span>
<sc-if value="{{{{signedOut}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="in" onClick="{{{{show}}}}">로그인</button></sc-if>
<sc-if value="{{{{signedIn}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="ok">로그인됨</span></sc-if></div>
{dlg}<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    acts = ('<button class="replay" type="button" onClick="{{reopen}}">팝업 다시 열기</button>'
            '<sc-for list="{{results}}" as="r" hint-placeholder-count="2"><button type="button" class="ghost {{r.cls}}" onClick="{{r.pick}}">{{r.t}}</button></sc-for>' + SPEEDS)
    chips_html = ('<div class="chips" style="grid-template-columns:repeat(4,minmax(0,1fr))"><sc-for list="{{modes}}" as="o" hint-placeholder-count="4">'
                  '<button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>')
    spec = ('<dl class="spec"><dd class="what">{{spec.what}}</dd><dt>시간</dt><dd>{{spec.time}}</dd>'
            '<dt>느낌</dt><dd>{{spec.feel}}</dd><dd class="why">{{spec.why}}</dd></dl>')
    body = f'''<div class="lwrap">
  <div class="stagewrap"><div class="phone">{screen}</div></div>
  <div class="rail"><div class="plate"><div class="h">CAMERA SIGN IN<span>돌지 않는 로고 · 카메라 동작으로</span></div>{chips_html}{spec}</div>
    <div class="acts">{acts}</div>
    <div class="notes"><b>공통</b> · 팝업 자체 움직임은 지금 앱 그대로. 로고는 돌지 않고 96px(지금 44px. 바늘·눈금·괄호가 보이게). 로그인 버튼 안에는 아무것도 돌지 않으며 글자만 "로그인 중". 움직임 줄이기면 로고는 멈춘 채 결과 색만 바뀐다. 
    <b>로고 다른 곳</b>(시작 K1, 카메라 막대, 기다림 다이얼)은 그대로이고, 로그인만 카메라 동작을 빌린다.</div>
  </div></div>'''
    data = json.dumps({'modes': [{'k': k, 't': t} for k, t, _ in CAM_OPTS],
                       'specs': {k: dict(v, title=f'{k} {t}') for k, t, v in CAM_OPTS}}, ensure_ascii=False)
    script = f'''const DATA = {data};{SPEED_JS}
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'A1', tick = st.tick || 0, k = st.k || 1;
    const open = st.open ?? true, phase = st.phase || 'idle', wrong = !!st.wrong;
    const go = (patch) => {{ clearTimeout(this._t); this.setState({{ open: true, phase: 'idle', closing: false, synced: false, ...patch, tick: (this.state && this.state.tick || 0) + 1, openTick: (this.state && this.state.tick || 0) + 1 }}); }};
    const later = (ms, fn) => {{ clearTimeout(this._t); this._t = setTimeout(fn, ms * (this.state.k || 1)); }};
    const closeNow = (patch) => {{
      this.setState({{ closing: true, tick: (this.state.tick || 0) + 1 }});
      later(220, () => this.setState({{ open: false, closing: false, phase: 'idle', ...patch, tick: (this.state.tick || 0) + 1 }}));
    }};
    return {{
      k, stageCls: ['p' + (tick % 2), mode, phase, open && tick === (st.openTick ?? 0) ? 'opened' : '', st.closing ? 'closing' : '', st.synced ? 'synced' : ''].join(' '),
      open, failed: phase === 'fail',
      fbText: phase === 'busy' ? '로그인 중' : '로그인',
      signedOut: !st.synced, signedIn: !!st.synced,
      syncText: st.synced ? '방금 동기화' : '동기화 안 함',
      spec: DATA.specs[mode],
      modes: DATA.modes.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === 'A1' ? 'rec' : ''].join(' '), pick: () => go({{ mode: o.k }}) }})),
      speeds: speedChips(k, go),
      results: [
        {{ t: '결과: 성공', cls: wrong ? '' : 'on', pick: () => this.setState({{ wrong: false }}) }},
        {{ t: '결과: 틀린 비밀번호', cls: wrong ? 'on' : '', pick: () => this.setState({{ wrong: true }}) }},
      ],
      show: () => go({{}}), reopen: () => go({{}}), close: () => closeNow({{}}),
      submit: () => {{
        if (phase === 'busy' || phase === 'done') return;
        this.setState({{ phase: 'busy', tick: tick + 1 }});
        later(1800, () => {{
          if (this.state.wrong) return this.setState({{ phase: 'fail', tick: (this.state.tick || 0) + 1 }});
          this.setState({{ phase: 'done', tick: (this.state.tick || 0) + 1 }});
          later(600, () => closeNow({{ synced: true }}));
        }});
      }},
    }};
  }}
}}'''
    return page('카메라 로그인', 'SIGN IN · CAMERA', '로그인 · 카메라 동작',
                '돌아 들어오는 로고 대신, 카메라를 다룰 때의 동작(노출계·초점·조리개·셔터)으로 로고를 움직이는 네 안. 결과를 골라 휴대폰 안의 <b>로그인</b>을 누른다.',
                body, script, LENS_CSS + PICK_CSS + logo_css() + cam_css(), 1080)

# ================================================================ the popup as a camera

WIN_OPTS = [
    ('W1', '뷰파인더와 셔터', {
        'what': 'A4 를 창 전체로 넓힌 안. 팝업이 뜨면 안쪽 네 귀퉁이에 뷰파인더 테두리가 조여 들어온다. 로그인 중엔 머리의 기록등이 빨갛게 깜빡이고, 되면 창 전체가 셔터처럼 위아래 검은 막으로 80ms 닫혔다 열린 뒤 기록등이 초록이 되고 닫힌다. 틀리면 기록등이 빨갛게 켜진 채 멈추고 칸이 흔들린다',
        'time': '테두리 200 · 깜빡임 600 · 블랙아웃 80+160 · 닫힘 지금 앱', 'feel': 'A4 의 손맛을 창 크기로. 팝업 열림은 지금 그대로라 앱과 어긋나지 않음',
        'why': '로고 없음 · 셔터는 결과(성공)에만 한 번'}),
    ('W2', '셔터막', {
        'what': '팝업이 닫힌 셔터막으로 뜬다. 위는 실버, 아래는 검정(로고의 두 색) 막이 가운데서 만나 있다가 위아래로 갈라지며 입력 칸이 드러난다. 되면 막이 찰칵 닫히고(120ms) 그대로 사라진다. 틀리면 막이 반쯤 닫혔다 다시 열린다(헛셔터)',
        'time': '열림 440(ease-in-out) · 닫힘 120 · 사라짐 200', 'feel': '로고를 그리지 않고 로고의 색 나눔만 씀. 가장 카메라 같음',
        'why': '열고 닫는 길이 같음(셔터막이 갈라진 길로 닫힘)'}),
    ('W3', '뷰파인더 켜짐과 촬영', {
        'what': '팝업이 꺼진 화면에서 켜지듯 어둡게 시작해 밝아지고 가는 선이 위에서 아래로 한 번 지나간다. 되면 흰 빛이 한 번 번쩍이고(찍힘), 창이 작은 사진처럼 줄어들며 아래 동기화 막대 쪽으로 날아가 들어간다. 틀리면 테두리가 빨갛게 한 번 번쩍인다',
        'time': '켜짐 300 · 번쩍 300 · 날아감 440(ease-in-out)', 'feel': '찍은 사진이 보관되는 이야기. 끝이 가장 분명함',
        'why': '어디로 갔는지(동기화 막대) 보여 주는 공간 연결'}),
    ('W4', '필름 한 칸', {
        'what': '팝업 위아래 가장자리에 필름 구멍 줄이 생기고, 창이 오른쪽에서 한 칸 감겨 들어와 멈춘다. 되면 다음 칸으로 감기듯 왼쪽으로 빠져나간다. 틀리면 반 칸쯤 갔다가 되돌아온다',
        'time': '감겨 들어옴 440 · 빠져나감 440(ease-in-out)', 'feel': '필름 통·사진 띠와 같은 말. 앱 전체 비유와 이어짐',
        'why': '들어온 반대쪽으로 나감(다음 칸)'}),
]


def win_css():
    css = f'''
.dlg{{top:170px}}
.ph .lamp{{width:8px;height:8px;border-radius:50%;background:#5E5C59;margin-left:auto;margin-right:8px}}
.busy .ph .lamp{{background:#E85A47}}
.done .ph .lamp{{background:#3FB27F}}
.fail .ph .lamp{{background:#E85A47}}
.vf{{position:absolute;inset:40px 8px 8px;pointer-events:none;display:none}}
.W1 .vf{{display:block}}
.vf i{{position:absolute;width:16px;height:16px;border-color:rgba(237,237,235,.55);border-style:solid;border-width:0}}
.vf i:nth-child(1){{left:0;top:0;border-left-width:1.5px;border-top-width:1.5px}}
.vf i:nth-child(2){{right:0;top:0;border-right-width:1.5px;border-top-width:1.5px}}
.vf i:nth-child(3){{left:0;bottom:0;border-left-width:1.5px;border-bottom-width:1.5px}}
.vf i:nth-child(4){{right:0;bottom:0;border-right-width:1.5px;border-bottom-width:1.5px}}
.cur{{position:absolute;left:0;right:0;height:50%;z-index:4;pointer-events:none;transform:scaleY(0)}}
.cur.t{{top:0;transform-origin:top;background:#0B0A09}}
.cur.b{{bottom:0;transform-origin:bottom;background:#0B0A09}}
.W2 .cur.t{{background:linear-gradient(180deg,#F1EFEA,#DCD9D2)}}
.W2 .cur.b{{background:#34373C}}
.flash{{position:absolute;inset:0;background:#fff;opacity:0;z-index:4;pointer-events:none}}
.scan{{position:absolute;left:0;right:0;top:0;height:2px;background:rgba(237,237,235,.5);opacity:0;z-index:4;pointer-events:none}}
.spr{{position:absolute;left:0;right:0;height:10px;z-index:3;display:none;background-image:radial-gradient(circle,#0B0A09 2.6px,transparent 3px);background-size:16px 10px;background-position:4px 0}}
.spr.t{{top:32px}}.spr.b{{bottom:0}}
.W4 .spr{{display:block}}
.W4 .db{{padding-top:22px;padding-bottom:22px}}
'''
    for p in (0, 1):
        s = f'.p{p}'
        css += kf(p, 'vfin', 'from{transform:scale(1.06);opacity:0}to{transform:none;opacity:1}')
        css += kf(p, 'lampblink', '0%,100%{opacity:1}50%{opacity:.15}')
        css += kf(p, 'blackout', '0%{transform:scaleY(0)}33%{transform:scaleY(1)}100%{transform:scaleY(0)}')
        css += kf(p, 'curopen', 'from{transform:scaleY(1)}to{transform:scaleY(0)}')
        css += kf(p, 'curclose', 'from{transform:scaleY(0)}to{transform:scaleY(1)}')
        css += kf(p, 'curmiss', '0%{transform:scaleY(0)}40%{transform:scaleY(.55)}100%{transform:scaleY(0)}')
        css += kf(p, 'evfon', 'from{filter:brightness(.15)}to{filter:none}')
        css += kf(p, 'scanline', '0%{opacity:1;top:0}100%{opacity:0;top:100%}')
        css += kf(p, 'flashk', '0%{opacity:.85}100%{opacity:0}')
        css += kf(p, 'tothumb', 'from{transform:none;opacity:1}to{transform:translate(110px,330px) scale(.12);opacity:.6}')
        css += kf(p, 'redrim', '0%,100%{box-shadow:0 24px 60px rgba(0,0,0,.5)}30%{box-shadow:0 0 0 2px #E85A47,0 24px 60px rgba(0,0,0,.5)}')
        css += kf(p, 'windin', 'from{transform:translateX(70%);opacity:0}25%{opacity:1}to{transform:none;opacity:1}')
        css += kf(p, 'windout', 'from{transform:none;opacity:1}75%{opacity:1}to{transform:translateX(-80%);opacity:0}')
        css += kf(p, 'windmiss', '0%,100%{transform:none}45%{transform:translateX(-24%)}')
        css += kf(p, 'grow9', 'from{opacity:0;transform:scale(.9)}to{opacity:1;transform:none}')
        css += f'''
{s}.W1.opened .dlg{{animation:grow9{p} calc(300ms * {K}) {SPRING} both}}
{s}.W1.opened .vf{{animation:vfin{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(180ms * {K})}}
{s}.busy .ph .lamp{{animation:lampblink{p} calc(600ms * {K}) {INOUT} infinite}}
{s}.W1.done .cur{{animation:blackout{p} calc(240ms * {K}) {EASE} both}}
{s}.W1.closing .dlg{{animation:fadeout{p} calc(200ms * {K}) linear both}}
{s}.W2.opened .dlg{{animation:fadein{p} calc(120ms * {K}) linear both}}
{s}.W2.opened .cur{{animation:curopen{p} calc(440ms * {K}) {INOUT} both;animation-delay:calc(160ms * {K})}}
{s}.W2.done .cur{{animation:curclose{p} calc(120ms * {K}) {EASE} both}}
{s}.W2.fail .cur{{animation:curmiss{p} calc(360ms * {K}) {INOUT} both}}
{s}.W2.closing .dlg{{animation:fadeout{p} calc(200ms * {K}) linear both}}
{s}.W2.closing .cur{{transform:scaleY(1)}}
{s}.W3.opened .dlg{{animation:fadein{p} calc(120ms * {K}) linear both,evfon{p} calc(300ms * {K}) {EASE} both}}
{s}.W3.opened .scan{{animation:scanline{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(60ms * {K})}}
{s}.W3.done .flash{{animation:flashk{p} calc(300ms * {K}) {EASE} both}}
{s}.W3.fail .dlg{{animation:redrim{p} calc(400ms * {K}) {EASE} both}}
{s}.W3.closing .dlg{{transform-origin:center;animation:tothumb{p} calc(440ms * {K}) {INOUT} both}}
{s}.W4.opened .dlg{{animation:windin{p} calc(440ms * {K}) {EASE} both}}
{s}.W4.fail .dlg{{animation:windmiss{p} calc(440ms * {K}) {INOUT} both}}
{s}.W4.closing .dlg{{animation:windout{p} calc(440ms * {K}) {INOUT} both}}
{s}.closing .scrim{{animation:fadeout{p} calc(200ms * {K}) linear both}}
{s}.closing .cur,{s}.closing .flash,{s}.closing .scan,{s}.closing .vf{{animation:none!important}}
{s}.fail .pw{{animation:shake{p} calc(300ms * {K}) {EASE} both}}
'''
    return css


def build_window_camera():
    rows = ''.join(f'<div class="rw" style="top:{112 + 64 * i}px"></div>' for i in range(4))
    small = mark_small().replace('class="mk small"', 'class="m28"')
    dlg = f'''<sc-if value="{{{{open}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="scrim" aria-label="닫기" onClick="{{{{close}}}}"></button>
<div class="dlg" role="dialog" aria-label="로그인"><div class="ph">SIGN IN<span class="lamp"></span><button type="button" aria-label="닫기" onClick="{{{{close}}}}">×</button></div>
<span class="spr t"></span>
<div class="db"><div class="fld"><span>이메일</span><i>photo@example.com</i></div><div class="fld pw"><span>비밀번호</span><i>••••••••</i></div>
<sc-if value="{{{{failed}}}}" hint-placeholder-val="{{{{ false }}}}"><p class="msg">이메일이나 비밀번호가 맞지 않습니다</p></sc-if>
<div class="btns"><span class="ob">계정 만들기</span><button type="button" class="fb" onClick="{{{{submit}}}}">{{{{fbText}}}}</button></div></div>
<span class="spr b"></span><div class="vf"><i></i><i></i><i></i><i></i></div><span class="cur t"></span><span class="cur b"></span><span class="flash"></span><span class="scan"></span></div></sc-if>'''
    screen = f'''<div class="screen lp {{{{stageCls}}}}" style="--k:{{{{k}}}}"><div class="bg"><div class="cbar">{small}<i></i>카메라 없음</div><div class="tt">카메라</div>{rows}</div>
<div class="sbar"><span>{{{{syncText}}}}</span>
<sc-if value="{{{{signedOut}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="in" onClick="{{{{show}}}}">로그인</button></sc-if>
<sc-if value="{{{{signedIn}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="ok">로그인됨</span></sc-if></div>
{dlg}<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    acts = ('<button class="replay" type="button" onClick="{{reopen}}">팝업 다시 열기</button>'
            '<sc-for list="{{results}}" as="r" hint-placeholder-count="2"><button type="button" class="ghost {{r.cls}}" onClick="{{r.pick}}">{{r.t}}</button></sc-for>' + SPEEDS)
    chips_html = ('<div class="chips" style="grid-template-columns:repeat(4,minmax(0,1fr))"><sc-for list="{{modes}}" as="o" hint-placeholder-count="4">'
                  '<button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>')
    spec = ('<dl class="spec"><dd class="what">{{spec.what}}</dd><dt>시간</dt><dd>{{spec.time}}</dd>'
            '<dt>느낌</dt><dd>{{spec.feel}}</dd><dd class="why">{{spec.why}}</dd></dl>')
    body = f'''<div class="lwrap">
  <div class="stagewrap"><div class="phone">{screen}</div></div>
  <div class="rail"><div class="plate"><div class="h">WINDOW AS CAMERA<span>로고 없이 · 팝업 창이 카메라</span></div>{chips_html}{spec}</div>
    <div class="acts">{acts}</div>
    <div class="notes"><b>공통</b> · 팝업 안의 로고(지금 44px)를 뺀다. 로고는 앱 위 카메라 막대 왼쪽에 늘 있다. 머리(SIGN IN) 오른쪽의 작은 점이 카메라 기록등: 쉴 때 회색, 로그인 중 빨강 깜빡임, 되면 초록. 
    로그인 단추 안에서는 아무것도 돌지 않고 글자만 "로그인 중". 움직임 줄이기면 막·빛·이동 없이 기록등 색만 바뀐다. W1 은 팝업 열고 닫는 움직임이 지금 앱 그대로, W2–W4 는 팝업 열고 닫는 길까지 바꾼다(로그인 팝업에만).</div>
  </div></div>'''
    data = json.dumps({'modes': [{'k': k, 't': t} for k, t, _ in WIN_OPTS],
                       'specs': {k: dict(v, title=f'{k} {t}') for k, t, v in WIN_OPTS}}, ensure_ascii=False)
    script = f'''const DATA = {data};{SPEED_JS}
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'W1', tick = st.tick || 0, k = st.k || 1;
    const open = st.open ?? true, phase = st.phase || 'idle', wrong = !!st.wrong;
    const go = (patch) => {{ clearTimeout(this._t); this.setState({{ open: true, phase: 'idle', closing: false, synced: false, ...patch, tick: (this.state && this.state.tick || 0) + 1, openTick: (this.state && this.state.tick || 0) + 1 }}); }};
    const later = (ms, fn) => {{ clearTimeout(this._t); this._t = setTimeout(fn, ms * (this.state.k || 1)); }};
    const OUT = {{ W1: 220, W2: 220, W3: 460, W4: 460 }};
    const closeNow = (patch) => {{
      this.setState({{ closing: true, tick: (this.state.tick || 0) + 1 }});
      later(OUT[this.state.mode || 'W1'], () => this.setState({{ open: false, closing: false, phase: 'idle', ...patch, tick: (this.state.tick || 0) + 1 }}));
    }};
    return {{
      k, stageCls: ['p' + (tick % 2), mode, phase, open && tick === (st.openTick ?? 0) ? 'opened' : '', st.closing ? 'closing' : '', st.synced ? 'synced' : ''].join(' '),
      open, failed: phase === 'fail',
      fbText: phase === 'busy' ? '로그인 중' : phase === 'done' ? '로그인됨' : '로그인',
      signedOut: !st.synced, signedIn: !!st.synced,
      syncText: st.synced ? '방금 동기화' : '동기화 안 함',
      spec: DATA.specs[mode],
      modes: DATA.modes.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === 'W1' ? 'rec' : ''].join(' '), pick: () => go({{ mode: o.k }}) }})),
      speeds: speedChips(k, go),
      results: [
        {{ t: '결과: 성공', cls: wrong ? '' : 'on', pick: () => this.setState({{ wrong: false }}) }},
        {{ t: '결과: 틀린 비밀번호', cls: wrong ? 'on' : '', pick: () => this.setState({{ wrong: true }}) }},
      ],
      show: () => go({{}}), reopen: () => go({{}}), close: () => closeNow({{}}),
      submit: () => {{
        if (phase === 'busy' || phase === 'done') return;
        this.setState({{ phase: 'busy', tick: tick + 1 }});
        later(1800, () => {{
          if (this.state.wrong) return this.setState({{ phase: 'fail', tick: (this.state.tick || 0) + 1 }});
          this.setState({{ phase: 'done', tick: (this.state.tick || 0) + 1 }});
          const m = this.state.mode || 'W1';
          later(m === 'W2' ? 260 : m === 'W3' ? 320 : m === 'W4' ? 200 : 520, () => closeNow({{ synced: true }}));
        }});
      }},
    }};
  }}
}}'''
    return page('창이 카메라', 'SIGN IN · WINDOW AS CAMERA', '로그인 · 창이 카메라',
                '팝업 안 로고를 빼고, 로그인 창 전체를 카메라로 본 네 안. W1 은 고르신 A4(기록등과 셔터)를 창 크기로 넓힌 것. 결과를 골라 휴대폰 안의 <b>로그인</b>을 누른다.',
                body, script, LENS_CSS + PICK_CSS + logo_css() + win_css(), 1080)

# ================================================================ sign-in window rebuilt as a viewfinder

VF_OPTS = [
    ('V2', '상판 + 뷰파인더', {
        'what': '지금의 실버 판 머리를 카메라 상판으로 쓴다(SIGN IN 각인, 오른쪽 기록등). 그 아래 입력 칸들이 어두운 뷰파인더 칸 안에 들어가고, 칸 위쪽에 뷰파인더 글자처럼 상태(READY · WRITING · SAVED · ERROR)가 뜬다. 단추는 뷰파인더 밖 판 위, 지금처럼 오른쪽 끝',
        'time': '켜짐 300 · 셔터 80+160 · 날아감 440', 'feel': '앱의 판 카드 그대로라 가장 잘 어울림. 셔터는 뷰파인더 칸에만 걸림',
        'why': '실버 상판 + 검은 몸체 = 로고와 같은 색 나눔, 로고는 그리지 않음'}),
    ('V1', '창 전체가 뷰파인더', {
        'what': '실버 머리 없이 창 전체가 검은 뷰파인더. 위에 흰 각인 글자 줄(SIGN IN · 기록등 · 상태), 아래에 단추 줄이 뷰파인더 표시처럼 얹힌다. 네 귀퉁이 테두리',
        'time': '켜짐 300 · 셔터 80+160 · 날아감 440', 'feel': '가장 카메라 같지만 다른 팝업과 모양이 다름',
        'why': '로그인 창만 다른 모양이 되는 것을 감수'}),
    ('V3', '카메라 메뉴', {
        'what': '실버 머리 아래, 카메라 메뉴처럼 줄 두 개(이메일 · 비밀번호). 고른 줄은 앱의 값 줄처럼 왼쪽 빨간 막대와 어두운 빨강 바탕. 줄마다 오른쪽에 값. 뷰파인더 칸과 상태 글자는 V2 와 같음',
        'time': '켜짐 300 · 셔터 80+160 · 날아감 440', 'feel': 'TONE·FILM 판의 값 줄과 같은 모양. 입력 칸 테두리가 없어 가장 조용함',
        'why': '앱의 "고른 줄" 표현을 입력에 씀'}),
]


def vf_css():
    css = f'''
.vdlg{{position:absolute;z-index:6;left:16px;right:16px;top:150px;border-radius:14px;border:1px solid #3B3936;background:#1A1917;overflow:hidden;box-shadow:0 24px 60px rgba(0,0,0,.5)}}
.vdlg .ph{{height:32px;display:flex;align-items:center;gap:8px;padding:0 6px 0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 14px 'Barlow Condensed',sans-serif;letter-spacing:.1em}}
.vdlg .ph .lamp{{width:8px;height:8px;border-radius:50%;background:#9C9A96;margin-left:auto;box-shadow:inset 0 0 0 1px rgba(0,0,0,.25)}}
.vdlg .ph button{{appearance:none;border:0;background:transparent;width:28px;height:28px;font-size:18px;color:#5C5954;cursor:pointer}}
.busy .vdlg .lamp{{background:#E85A47}}.done .vdlg .lamp{{background:#3FB27F}}.fail .vdlg .lamp{{background:#E85A47}}
.vbody{{padding:12px}}
.vf2{{position:relative;border-radius:10px;background:#0B0A09;padding:22px 20px 20px;overflow:hidden}}
.vf2 .cn{{position:absolute;inset:0;pointer-events:none}}
.vf2 .cn i{{position:absolute;width:12px;height:12px;border-color:rgba(237,237,235,.45);border-style:solid;border-width:0}}
.vf2 .cn i:nth-child(1){{left:6px;top:6px;border-left-width:1.5px;border-top-width:1.5px}}
.vf2 .cn i:nth-child(2){{right:6px;top:6px;border-right-width:1.5px;border-top-width:1.5px}}
.vf2 .cn i:nth-child(3){{left:6px;bottom:6px;border-left-width:1.5px;border-bottom-width:1.5px}}
.vf2 .cn i:nth-child(4){{right:6px;bottom:6px;border-right-width:1.5px;border-bottom-width:1.5px}}
.fail .vf2 .cn i{{border-color:#E85A47}}
.ro{{display:flex;justify-content:space-between;align-items:center;font:600 11px 'Barlow Condensed',sans-serif;letter-spacing:.14em;color:#9C9A96;margin:0 4px 10px}}
.ro b{{font-weight:700;color:#EDEDEB}}
.busy .ro b{{color:#E85A47}}.done .ro b{{color:#3FB27F}}.fail .ro b{{color:#E85A47}}
.vf2 .fld{{display:flex;flex-direction:column;gap:4px;font-size:12px;color:#9C9A96;margin-bottom:10px}}
.vf2 .fld i{{font-style:normal;height:40px;border:1px solid #2F2D2B;border-radius:8px;background:#131210;display:flex;align-items:center;padding:0 12px;font-size:14px;color:#EDEDEB}}
.fail .vf2 .pw i{{border-color:#E85A47}}
.mrow{{display:none;height:44px;align-items:center;justify-content:space-between;padding:0 12px;border-radius:6px;font:600 13px 'Barlow Condensed',sans-serif;letter-spacing:.06em;color:#9C9A96}}
.mrow span{{font:500 13px -apple-system,'Noto Sans KR',sans-serif;letter-spacing:0;color:#EDEDEB}}
.mrow.on{{background:#3B1E1A;color:#EDEDEB;box-shadow:inset 3px 0 #E85A47}}
.V3 .mrow{{display:flex}}.V3 .vf2 .fld{{display:none}}
.msg2{{margin:6px 4px 0;font-size:12px;color:#E85A47}}
.vfoot{{display:flex;justify-content:flex-end;gap:8px;padding:12px 0 0}}
.vfoot .ob{{height:40px;padding:0 14px;border:1px solid #3B3936;border-radius:8px;display:flex;align-items:center;font-size:13px;color:#C9C7C2}}
.vfoot .fb{{appearance:none;border:0;height:40px;padding:0 16px;border-radius:8px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.cur2{{position:absolute;left:0;right:0;height:50%;background:#000;z-index:3;transform:scaleY(0);pointer-events:none}}
.cur2.t{{top:0;transform-origin:top}}.cur2.b{{bottom:0;transform-origin:bottom}}
.flash2{{position:absolute;inset:0;background:#fff;opacity:0;z-index:3;pointer-events:none}}
.scan2{{position:absolute;left:0;right:0;top:0;height:2px;background:rgba(237,237,235,.45);opacity:0;z-index:3;pointer-events:none}}
/* V1: no silver head; the whole window is the viewfinder */
.V1 .vdlg{{background:#0B0A09}}
.V1 .vdlg .ph{{background:transparent;color:#EDEDEB;border-bottom:1px solid #262523}}
.V1 .vdlg .ph button{{color:#9C9A96}}
.V1 .vbody{{padding:0}}
.V1 .vf2{{border-radius:0;padding:22px 20px 14px}}
.V1 .vfoot{{padding:0 16px 16px;background:#0B0A09}}
'''
    for p in (0, 1):
        s = f'.p{p}'
        css += common_kf(p)
        css += kf(p, 'grow9', 'from{opacity:0;transform:scale(.9)}to{opacity:1;transform:none}')
        css += kf(p, 'pwr', 'from{filter:brightness(.12)}to{filter:none}')
        css += kf(p, 'scanl', '0%{opacity:1;top:0}100%{opacity:0;top:100%}')
        css += kf(p, 'blink', '0%,100%{opacity:1}50%{opacity:.35}')
        css += kf(p, 'bo', '0%{transform:scaleY(0)}33%{transform:scaleY(1)}100%{transform:scaleY(0)}')
        css += kf(p, 'fl', '0%{opacity:.6}100%{opacity:0}')
        css += kf(p, 'thumb', 'from{transform:none;opacity:1}to{transform:translate(118px,350px) scale(.12);opacity:.5}')
        css += kf(p, 'cnin', 'from{transform:scale(1.06);opacity:0}to{transform:none;opacity:1}')
        css += f'''
{s}.opened .vdlg{{animation:grow9{p} calc(300ms * {K}) {SPRING} both}}
{s}.opened .vf2{{animation:pwr{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(120ms * {K})}}
{s}.opened .scan2{{animation:scanl{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(160ms * {K})}}
{s}.opened .vf2 .cn{{animation:cnin{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(260ms * {K})}}
{s}.busy .vdlg .lamp{{animation:blink{p} calc(900ms * {K}) {INOUT} infinite}}
{s}.done .cur2{{animation:bo{p} calc(240ms * {K}) {EASE} both}}
{s}.closing .cur2,{s}.closing .flash2,{s}.closing .scan2,{s}.closing .vf2,{s}.closing .vf2 .cn,{s}.closing .cur,{s}.closing .shut,{s}.closing .flash,{s}.closing .lmark .d,{s}.closing .cmark .d{{animation:none!important}}
{s}.closing .vdlg{{animation:thumb{p} calc(440ms * {K}) {INOUT} both}}
{s}.closing .scrim{{animation:fadeout{p} calc(300ms * {K}) linear both}}
{s}.fail .pw,{s}.fail .mrow.pwr{{animation:shake{p} calc(300ms * {K}) {EASE} both}}
{s}.synced .sbar .ok{{animation:mat{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(120ms * {K})}}
'''
    return css


def build_vf_signin():
    rows = ''.join(f'<div class="rw" style="top:{112 + 64 * i}px"></div>' for i in range(4))
    small = mark_small().replace('class="mk small"', 'class="m28"')
    dlg = f'''<sc-if value="{{{{open}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="scrim" aria-label="닫기" onClick="{{{{close}}}}"></button>
<div class="vdlg" role="dialog" aria-label="로그인"><div class="ph">SIGN IN<span class="lamp"></span><button type="button" aria-label="닫기" onClick="{{{{close}}}}">×</button></div>
<div class="vbody"><div class="vf2"><div class="cn"><i></i><i></i><i></i><i></i></div>
<div class="ro"><span>ACCOUNT</span><b>{{{{state}}}}</b></div>
<div class="fld"><span>이메일</span><i>photo@example.com</i></div><div class="fld pw"><span>비밀번호</span><i>••••••••</i></div>
<div class="mrow"><b>이메일</b><span>photo@example.com</span></div><div class="mrow pwr on"><b>비밀번호</b><span>••••••••</span></div>
<sc-if value="{{{{failed}}}}" hint-placeholder-val="{{{{ false }}}}"><p class="msg2">이메일이나 비밀번호가 맞지 않습니다</p></sc-if>
<span class="cur2 t"></span><span class="cur2 b"></span><span class="flash2"></span><span class="scan2"></span></div>
<div class="vfoot"><span class="ob">계정 만들기</span><button type="button" class="fb" onClick="{{{{submit}}}}">{{{{fbText}}}}</button></div></div></div></sc-if>'''
    screen = f'''<div class="screen lp {{{{stageCls}}}}" style="--k:{{{{k}}}}"><div class="bg"><div class="cbar">{small}<i></i>카메라 없음</div><div class="tt">카메라</div>{rows}</div>
<div class="sbar"><span>{{{{syncText}}}}</span>
<sc-if value="{{{{signedOut}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="in" onClick="{{{{show}}}}">로그인</button></sc-if>
<sc-if value="{{{{signedIn}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="ok">로그인됨</span></sc-if></div>
{dlg}<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    acts = ('<button class="replay" type="button" onClick="{{reopen}}">팝업 다시 열기</button>'
            '<sc-for list="{{results}}" as="r" hint-placeholder-count="2"><button type="button" class="ghost {{r.cls}}" onClick="{{r.pick}}">{{r.t}}</button></sc-for>' + SPEEDS)
    chips_html = ('<div class="chips" style="grid-template-columns:repeat(3,minmax(0,1fr))"><sc-for list="{{modes}}" as="o" hint-placeholder-count="3">'
                  '<button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>')
    spec = ('<dl class="spec"><dd class="what">{{spec.what}}</dd><dt>시간</dt><dd>{{spec.time}}</dd>'
            '<dt>느낌</dt><dd>{{spec.feel}}</dd><dd class="why">{{spec.why}}</dd></dl>')
    flow = picked('', '움직임 (W1 + W3)', [
        ('열 때', '팝업은 지금 앱처럼 뜬다. 안의 뷰파인더 칸만 꺼진 화면이 켜지듯 어둡게 시작해 밝아지고, 가는 선이 한 번 지나간 뒤 귀퉁이 테두리가 조여 든다'),
        ('로그인 중', '상판의 기록등이 빨갛게 깜빡이고, 뷰파인더 글자가 WRITING'),
        ('되면', '뷰파인더 칸만 셔터처럼 검게 닫혔다 열리고(80+160ms) 흰 빛이 살짝, 기록등 초록·SAVED. 이어서 창이 작은 사진처럼 아래 동기화 막대로 날아가 들어가며 "로그인됨"이 뜬다'),
        ('틀리면', '기록등이 빨갛게 멈추고 뷰파인더 귀퉁이가 빨개지며 ERROR. 비밀번호 칸이 흔들린다'),
        ('움직임 줄이기', '켜짐·셔터·날아감 없이 기록등과 글자만 바뀌고 흐려져 닫힘'),
    ])
    body = f'''<div class="lwrap">
  <div class="stagewrap"><div class="phone">{screen}</div></div>
  <div class="rail"><div class="plate"><div class="h">SIGN IN · VIEWFINDER<span>로그인 창만 새로 구성</span></div>{chips_html}{spec}</div>
    <div class="acts">{acts}</div>{flow}
  </div></div>'''
    data = json.dumps({'modes': [{'k': k, 't': t} for k, t, _ in VF_OPTS],
                       'specs': {k: dict(v, title=f'{k} {t}') for k, t, v in VF_OPTS}}, ensure_ascii=False)
    script = f'''const DATA = {data};{SPEED_JS}
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'V2', tick = st.tick || 0, k = st.k || 1;
    const open = st.open ?? true, phase = st.phase || 'idle', wrong = !!st.wrong;
    const go = (patch) => {{ clearTimeout(this._t); this.setState({{ open: true, phase: 'idle', closing: false, synced: false, ...patch, tick: (this.state && this.state.tick || 0) + 1, openTick: (this.state && this.state.tick || 0) + 1 }}); }};
    const later = (ms, fn) => {{ clearTimeout(this._t); this._t = setTimeout(fn, ms * (this.state.k || 1)); }};
    const closeNow = (patch) => {{
      this.setState({{ closing: true, tick: (this.state.tick || 0) + 1 }});
      later(460, () => this.setState({{ open: false, closing: false, phase: 'idle', ...patch, tick: (this.state.tick || 0) + 1 }}));
    }};
    return {{
      k, stageCls: ['p' + (tick % 2), mode, phase, open && tick === (st.openTick ?? 0) ? 'opened' : '', st.closing ? 'closing' : '', st.synced ? 'synced' : ''].join(' '),
      open, failed: phase === 'fail',
      state: {{ idle: 'READY', busy: 'WRITING', done: 'SAVED', fail: 'ERROR' }}[phase] || 'READY',
      fbText: phase === 'busy' ? '로그인 중' : phase === 'done' ? '로그인됨' : '로그인',
      signedOut: !st.synced, signedIn: !!st.synced,
      syncText: st.synced ? '방금 동기화' : '동기화 안 함',
      spec: DATA.specs[mode],
      modes: DATA.modes.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === 'V2' ? 'rec' : ''].join(' '), pick: () => go({{ mode: o.k }}) }})),
      speeds: speedChips(k, go),
      results: [
        {{ t: '결과: 성공', cls: wrong ? '' : 'on', pick: () => this.setState({{ wrong: false }}) }},
        {{ t: '결과: 틀린 비밀번호', cls: wrong ? 'on' : '', pick: () => this.setState({{ wrong: true }}) }},
      ],
      show: () => go({{}}), reopen: () => go({{}}), close: () => closeNow({{}}),
      submit: () => {{
        if (phase === 'busy' || phase === 'done') return;
        this.setState({{ phase: 'busy', tick: tick + 1 }});
        later(1800, () => {{
          if (this.state.wrong) return this.setState({{ phase: 'fail', tick: (this.state.tick || 0) + 1 }});
          this.setState({{ phase: 'done', tick: (this.state.tick || 0) + 1 }});
          later(520, () => closeNow({{ synced: true }}));
        }});
      }},
    }};
  }}
}}'''
    return page('뷰파인더 로그인', 'SIGN IN · VIEWFINDER WINDOW', '로그인 창 다시 구성',
                'W1(뷰파인더·셔터)이 지금 UI 와 어울리도록 로그인 창 구성을 새로 짠 세 안. 움직임은 W3 의 켜짐·촬영·날아감을 합쳤다. V2 를 권한다.',
                body, script, LENS_CSS + PICK_CSS + logo_css() + vf_css(), 1080)

# ================================================================ sign up (V1 window)

SU_OPTS = [
    ('U1', '같은 창에서 바꿈', {
        'what': '로그인 창의 "계정 만들기"를 누르면 같은 창이 가입 모드로 바뀐다. 머리 글자가 SIGN IN → SIGN UP 으로 굴러 바뀌고, 비밀번호 아래에 "비밀번호 확인" 칸이 아래로 열리며 나타난다. 단추는 [로그인으로] [계정 만들기]',
        'time': '글자 200 · 칸 열림 300 · 메일 보냄: 셔터 240 뒤 화면 바뀜 200', 'feel': '창이 그대로라 덜 흔들림. 가장 간단',
        'why': '같은 자리에서 바뀌는 것은 같은 물체(창)가 상태만 바꿈'}),
    ('U2', '단계로 나눔', {
        'what': '가입을 세 단계로: 1 이메일 → 2 비밀번호(두 번) → 3 확인 메일. 뷰파인더 위 글자에 1/3·2/3·3/3, 앞으로 가면 내용이 왼쪽으로, 뒤로 가면 오른쪽으로 밀린다. 단계마다 칸이 하나라 휴대폰 자판에 덜 가림',
        'time': '단계 넘김 300(앞뒤 방향) · 메일 보냄 셔터 240', 'feel': '처음 쓰는 사람에게 친절. 한 번 더 누름',
        'why': '앞으로/뒤로 방향이 맞는 이동(choreograph)'}),
]


def su_css():
    css = '''
.su .vdlg{top:140px}
.su .ph .tw{display:inline-block;overflow:hidden;height:16px;vertical-align:-3px}
.su .ph .tw span{display:block}
.su .fld.cf{overflow:hidden}
.su .eye{position:absolute;right:10px;top:50%;transform:translateY(-50%);font:600 11px -apple-system,'Noto Sans KR',sans-serif;color:#9C9A96}
.su .vf2 .fld i{position:relative}
.su .sent{display:flex;flex-direction:column;gap:10px;padding:2px 4px 6px;font-size:13.5px;line-height:21px;color:#C9C7C2}
.su .sent b{color:#EDEDEB}
.su .sent .mail{font:700 30px 'Barlow Condensed',sans-serif;color:#3FB27F;letter-spacing:.06em}
.su .step{display:flex;gap:6px;align-items:center}
.su .step i{width:18px;height:3px;border-radius:2px;background:#3B3936}
.su .step i.on{background:#EDEDEB}
.su .pane{will-change:transform}
.f-dup .vf2 .pw i{border-color:#2F2D2B}
.f-dup .vf2 .em i{border-color:#E85A47}
.su .link{appearance:none;border:0;background:transparent;color:#9C9A96;font:600 12px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;padding:0;margin-right:auto;text-decoration:underline;text-underline-offset:3px}
'''
    for p in (0, 1):
        s = f'.p{p}'
        css += kf(p, 'rollup', 'from{transform:translateY(100%);opacity:0}to{transform:none;opacity:1}')
        css += kf(p, 'open3', 'from{max-height:0;opacity:0;margin-bottom:0}to{max-height:120px;opacity:1;margin-bottom:12px}')
        css += kf(p, 'fromr', 'from{transform:translateX(40px);opacity:0}to{transform:none;opacity:1}')
        css += kf(p, 'froml', 'from{transform:translateX(-40px);opacity:0}to{transform:none;opacity:1}')
        css += f'''
{s}.su.vchg .ph .tw span{{animation:rollup{p} calc(200ms * {K}) {EASE} both}}
{s}.su.vchg.up .fld.cf{{animation:open3{p} calc(300ms * {K}) {EASE} both}}
{s}.su.vchg .pane.fw{{animation:fromr{p} calc(300ms * {K}) {EASE} both}}
{s}.su.vchg .pane.bk{{animation:froml{p} calc(300ms * {K}) {EASE} both}}
{s}.su.vchg.sentv .sent{{animation:mat{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(240ms * {K})}}
{s}.su.vchg.sentv .cur2{{animation:bo{p} calc(240ms * {K}) {EASE} both}}
{s}.su.sentv .vdlg .lamp{{background:#3FB27F}}
{s}.f-dup .pw{{animation:none}}
{s}.f-dup .em{{animation:shake{p} calc(300ms * {K}) {EASE} both}}
{s}.su.sentv .ro b{{color:#3FB27F}}
'''
    return css


def build_signup():
    rows = ''.join(f'<div class="rw" style="top:{112 + 64 * i}px"></div>' for i in range(4))
    small = mark_small().replace('class="mk small"', 'class="m28"')
    form = '''<sc-if value="{{showForm}}" hint-placeholder-val="{{ true }}"><div class="pane {{paneCls}}">
<sc-if value="{{showEmail}}" hint-placeholder-val="{{ true }}"><div class="fld em"><span>이메일</span><i>photo@example.com</i></div></sc-if>
<sc-if value="{{showPw}}" hint-placeholder-val="{{ true }}"><div class="fld pw"><span>비밀번호</span><i>••••••••<em class="eye">보기</em></i></div></sc-if>
<sc-if value="{{showConfirm}}" hint-placeholder-val="{{ false }}"><div class="fld cf"><span>비밀번호 확인</span><i>••••••••</i></div></sc-if>
<sc-if value="{{failed}}" hint-placeholder-val="{{ false }}"><p class="msg2">{{failText}}</p></sc-if>
</div></sc-if>
<sc-if value="{{showSent}}" hint-placeholder-val="{{ false }}"><div class="sent"><span class="mail">CHECK MAIL</span>
<span><b>photo@example.com</b> 로 확인 메일을 보냈습니다. 메일의 링크를 누른 뒤 로그인하세요.</span></div></sc-if>'''
    dlg = f'''<sc-if value="{{{{open}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="scrim" aria-label="닫기" onClick="{{{{close}}}}"></button>
<div class="vdlg" role="dialog" aria-label="{{{{headText}}}}"><div class="ph"><span class="tw"><sc-for list="{{{{heads}}}}" as="h" hint-placeholder-count="1"><span>{{{{h.t}}}}</span></sc-for></span><span class="lamp"></span><button type="button" aria-label="닫기" onClick="{{{{close}}}}">×</button></div>
<div class="vbody"><div class="vf2"><div class="cn"><i></i><i></i><i></i><i></i></div>
<div class="ro"><span>{{{{roLeft}}}}</span><b>{{{{state}}}}</b></div>
<sc-if value="{{{{showSteps}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="step" style="margin:0 4px 10px"><sc-for list="{{{{steps}}}}" as="st" hint-placeholder-count="3"><i class="{{{{st.cls}}}}"></i></sc-for></div></sc-if>
{form}
<span class="cur2 t"></span><span class="cur2 b"></span><span class="flash2"></span><span class="scan2"></span></div>
<div class="vfoot"><sc-if value="{{{{showForgot}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="link">비밀번호를 잊었을 때</button></sc-if>
<button type="button" class="ob" style="appearance:none;background:transparent;cursor:pointer;font:600 13px -apple-system,'Noto Sans KR',sans-serif;color:#C9C7C2" onClick="{{{{secondary}}}}">{{{{secText}}}}</button>
<button type="button" class="fb" onClick="{{{{primary}}}}">{{{{priText}}}}</button></div></div></div></sc-if>'''
    screen = f'''<div class="screen lp su V1 {{{{stageCls}}}}" style="--k:{{{{k}}}}"><div class="bg"><div class="cbar">{small}<i></i>카메라 없음</div><div class="tt">카메라</div>{rows}</div>
<div class="sbar"><span>{{{{syncText}}}}</span>
<sc-if value="{{{{signedOut}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="in" onClick="{{{{show}}}}">로그인</button></sc-if>
<sc-if value="{{{{signedIn}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="ok">로그인됨</span></sc-if></div>
{dlg}<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    acts = ('<button class="replay" type="button" onClick="{{reopen}}">처음부터</button>'
            '<sc-for list="{{results}}" as="r" hint-placeholder-count="3"><button type="button" class="ghost {{r.cls}}" onClick="{{r.pick}}">{{r.t}}</button></sc-for>' + SPEEDS)
    chips_html = ('<div class="chips" style="grid-template-columns:repeat(2,minmax(0,1fr))"><sc-for list="{{modes}}" as="o" hint-placeholder-count="2">'
                  '<button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>')
    spec = ('<dl class="spec"><dd class="what">{{spec.what}}</dd><dt>시간</dt><dd>{{spec.time}}</dd>'
            '<dt>느낌</dt><dd>{{spec.feel}}</dd><dd class="why">{{spec.why}}</dd></dl>')
    now = picked('', '지금 앱의 회원가입 (sign_in_page.dart 확인)', [
        ('칸', '로그인과 같은 이메일·비밀번호 두 칸에서 "계정 만들기"를 누르면 바로 가입. 비밀번호 확인 칸이 없어 오타를 못 막음. 비밀번호 보기 없음'),
        ('오류', '"이메일 또는 비밀번호가 맞지 않습니다" 하나만 한국어. 이미 가입한 이메일·짧은 비밀번호 같은 나머지는 서버의 영어 문장이 그대로 나옴'),
        ('메일', '확인 메일을 보내면 창 아래 작은 회색 글 한 줄만 바뀜. 창은 그대로 열려 있음'),
        ('없는 것', '비밀번호를 잊었을 때(재설정)'),
    ])
    fix = picked('', '새 안에서 바꾸는 것 (두 안 공통)', [
        ('칸', '가입할 때만 "비밀번호 확인" 칸. 비밀번호 칸 오른쪽 "보기"'),
        ('오류', '서버 오류를 쉬운 한국어로: 이미 가입한 이메일입니다 · 비밀번호가 너무 짧습니다 · 서버에 연결하지 못했습니다 · 두 비밀번호가 다릅니다(앱이 먼저 확인)'),
        ('메일 보냄', '뷰파인더에 셔터가 한 번 걸린 뒤 화면이 CHECK MAIL 로 바뀌고, 보낸 주소와 할 일이 크게. 단추는 [메일 다시 보내기] [로그인으로]'),
        ('바로 로그인', '서버가 메일 확인 없이 바로 로그인시키면(서버 설정) 로그인과 같이 동기화 막대로 날아감'),
        ('비밀번호 찾기', '로그인 모드 왼쪽 아래 글자 단추(재설정 메일). 이번 시안은 자리만'),
    ])
    body = f'''<div class="lwrap">
  <div class="stagewrap"><div class="phone">{screen}</div></div>
  <div class="rail"><div class="plate"><div class="h">SIGN UP · V1<span>창 전체가 뷰파인더</span></div>{chips_html}{spec}</div>
    <div class="acts">{acts}</div>
    <div style="display:grid;grid-template-columns:1fr 1fr;gap:14px">{now}{fix}</div>
  </div></div>'''
    data = json.dumps({'modes': [{'k': k, 't': t} for k, t, _ in SU_OPTS],
                       'specs': {k: dict(v, title=f'{k} {t}') for k, t, v in SU_OPTS}}, ensure_ascii=False)
    script = f'''const DATA = {data};{SPEED_JS}
const FAIL = {{ dup: '이미 가입한 이메일입니다', short: '비밀번호가 너무 짧습니다' }};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'U1', tick = st.tick || 0, k = st.k || 1;
    const open = st.open ?? true, view = st.view || 'in', phase = st.phase || 'idle';
    const step = st.step || 1, dir = st.dir || '', result = st.result || 'mail';
    const set = (patch) => {{ clearTimeout(this._t); this.setState({{ ...patch, tick: (this.state && this.state.tick || 0) + 1 }}); }};
    const go = (patch) => set({{ open: true, view: 'in', phase: 'idle', step: 1, dir: '', closing: false, synced: false, ...patch, openTick: (this.state && this.state.tick || 0) + 1, viewTick: (this.state && this.state.tick || 0) + 1 }});
    const later = (ms, fn) => {{ clearTimeout(this._t); this._t = setTimeout(fn, ms * (this.state.k || 1)); }};
    const closeNow = (patch) => {{
      this.setState({{ closing: true, tick: (this.state.tick || 0) + 1 }});
      later(460, () => this.setState({{ open: false, closing: false, phase: 'idle', ...patch, tick: (this.state.tick || 0) + 1 }}));
    }};
    const up = view === 'up', sent = view === 'sent';
    const send = () => {{
      if (phase === 'busy') return;
      set({{ phase: 'busy' }});
      later(1500, () => {{
        const r = this.state.result || 'mail';
        if (r === 'dup' || r === 'short') return set({{ phase: 'fail', fail: r, viewTick: (this.state.tick || 0) + 1, step: this.state.mode === 'U2' ? (r === 'dup' ? 1 : 2) : this.state.step }});
        if (r === 'session') {{ set({{ phase: 'done' }}); return later(520, () => closeNow({{ synced: true }})); }}
        set({{ viewTick: (this.state.tick || 0) + 1, view: 'sent', phase: 'sent' }});
      }});
    }};
    const signIn = () => {{
      if (phase === 'busy') return;
      set({{ phase: 'busy' }});
      later(1500, () => {{ set({{ phase: 'done' }}); later(520, () => closeNow({{ synced: true }})); }});
    }};
    const u2 = mode === 'U2' && up;
    let primary, priText, secondary, secText;
    if (sent) {{ priText = '로그인으로'; primary = () => set({{ viewTick: (this.state.tick || 0) + 1, view: 'in', phase: 'idle', dir: 'bk' }}); secText = '메일 다시 보내기'; secondary = () => set({{ phase: 'sent' }}); }}
    else if (!up) {{ priText = phase === 'busy' ? '로그인 중' : '로그인'; primary = signIn; secText = '계정 만들기'; secondary = () => set({{ viewTick: (this.state.tick || 0) + 1, view: 'up', phase: 'idle', step: 1, dir: 'fw' }}); }}
    else if (u2 && step < 2) {{ priText = '다음'; primary = () => set({{ viewTick: (this.state.tick || 0) + 1, step: step + 1, dir: 'fw', phase: 'idle' }}); secText = '로그인으로'; secondary = () => set({{ viewTick: (this.state.tick || 0) + 1, view: 'in', dir: 'bk', phase: 'idle' }}); }}
    else {{ priText = phase === 'busy' ? '보내는 중' : '계정 만들기'; primary = send; secText = u2 ? '이전' : '로그인으로'; secondary = u2 ? () => set({{ viewTick: (this.state.tick || 0) + 1, step: step - 1, dir: 'bk', phase: 'idle' }}) : () => set({{ viewTick: (this.state.tick || 0) + 1, view: 'in', dir: 'bk', phase: 'idle' }}); }}
    const head = up || sent ? 'SIGN UP' : 'SIGN IN';
    const stateText = sent ? 'MAIL SENT' : {{ idle: 'READY', busy: 'WRITING', done: 'SAVED', fail: 'ERROR', sent: 'MAIL SENT' }}[phase];
    return {{
      k, stageCls: ['p' + (tick % 2), mode, tick === (st.viewTick ?? 0) ? 'vchg' : '', up ? 'up' : '', sent ? 'sentv' : '', phase === 'busy' ? 'busy' : '', phase === 'done' ? 'done' : '', phase === 'fail' ? 'fail' : '', phase === 'fail' ? 'f-' + st.fail : '', open && tick === (st.openTick ?? 0) ? 'opened' : '', st.closing ? 'closing' : ''].join(' '),
      open, headText: head, heads: [{{ t: head }}],
      roLeft: sent ? (mode === 'U2' ? 'CHECK MAIL · 3/3' : 'NEW ACCOUNT') : up ? (u2 ? (step === 1 ? 'EMAIL · 1/3' : 'PASSWORD · 2/3') : 'NEW ACCOUNT') : 'ACCOUNT',
      state: stateText,
      showSteps: false, steps: [],
      showForm: !sent, showSent: sent, paneCls: dir,
      showEmail: !u2 || step === 1, showPw: !u2 || step === 2, showConfirm: up && (!u2 || step === 2),
      failed: phase === 'fail', failText: FAIL[st.fail] || '',
      showForgot: !up && !sent,
      primary, priText, secondary, secText,
      signedOut: !st.synced, signedIn: !!st.synced, syncText: st.synced ? '방금 동기화' : '동기화 안 함',
      spec: DATA.specs[mode],
      modes: DATA.modes.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === 'U1' ? 'rec' : ''].join(' '), pick: () => go({{ mode: o.k, view: 'up', dir: 'fw' }}) }})),
      speeds: speedChips(k, (p) => set(p)),
      results: [
        {{ t: '가입 결과: 확인 메일', cls: result === 'mail' ? 'on' : '', pick: () => this.setState({{ result: 'mail' }}) }},
        {{ t: '이미 가입한 이메일', cls: result === 'dup' ? 'on' : '', pick: () => this.setState({{ result: 'dup' }}) }},
        {{ t: '비밀번호가 짧음', cls: result === 'short' ? 'on' : '', pick: () => this.setState({{ result: 'short' }}) }},
      ],
      show: () => go({{}}), reopen: () => go({{}}), close: () => closeNow({{}}),
    }};
  }}
}}'''
    return page('회원가입', 'SIGN UP · V1', '회원가입',
                'V1(창 전체가 뷰파인더)으로 정한 로그인 창에서 회원가입까지. 휴대폰 안의 <b>계정 만들기</b>를 누르고, 오른쪽에서 가입 결과를 골라 본다.',
                body, script, LENS_CSS + PICK_CSS + logo_css() + vf_css() + su_css(), 1180)

# ================================================================ sign up, second pass (real inputs, live hints)

EYE = ('<svg width="18" height="18" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'
       '<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/></svg>')
EYE_OFF = ('<svg width="18" height="18" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'
           '<path d="M3 3l18 18"/><path d="M10.6 5.1A10.4 10.4 0 0 1 12 5c6.4 0 10 7 10 7a17.6 17.6 0 0 1-3.2 4.2"/><path d="M6.6 6.6C3.9 8.4 2 12 2 12s3.6 7 10 7a9.9 9.9 0 0 0 5.4-1.6"/><path d="M9.9 9.9a3 3 0 0 0 4.2 4.2"/></svg>')
CHECK = ('<svg width="12" height="12" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M4 12.5l5 5L20 6.5"/></svg>')


def su2_css():
    css = '''
.su2 .vf2 .fld{margin-bottom:12px}
.su2 .inwrap{position:relative}
.su2 .vf2 input{box-sizing:border-box;width:100%;height:40px;border:1px solid #2F2D2B;border-radius:8px;background:#131210;color:#EDEDEB;font:400 14px -apple-system,'Noto Sans KR',sans-serif;padding:0 44px 0 12px;outline:none;transition:border-color 200ms}
.su2 .vf2 input:focus{border-color:#6E6C68}
.su2 .vf2 input.ok{border-color:#2E6B50}
.su2 .vf2 input.bad{border-color:#E85A47}
.su2 .eye2{position:absolute;right:4px;top:4px;width:32px;height:32px;border:0;border-radius:6px;background:transparent;color:#9C9A96;display:flex;align-items:center;justify-content:center;cursor:pointer}
.su2 .eye2:hover{color:#EDEDEB}
.su2 .eye2:focus-visible{outline:2px solid #E85A47;outline-offset:1px}
.su2 .eye2 svg{display:block}
.su2 .hint{display:flex;align-items:center;gap:6px;min-height:18px;margin-top:6px;font-size:12px;line-height:18px;color:#9C9A96}
.su2 .hint.ok{color:#3FB27F}.su2 .hint.bad{color:#E85A47}
.su2 .rules{display:flex;gap:12px;margin-top:6px;font-size:12px;color:#6E6C68}
.su2 .rules span{display:flex;align-items:center;gap:4px;transition:color 200ms}
.su2 .rules span.ok{color:#3FB27F}
.su2 .vf2 .rules span i{width:12px;height:12px;min-height:0;padding:0;border-radius:50%;border:1.5px solid currentColor;background:none;box-sizing:border-box;display:inline-block;flex:none}
.su2 .vf2 .rules span.ok i{display:none}
.su2 .rules span svg{display:none}
.su2 .rules span.ok svg{display:block}
.su2 .fb.off{opacity:.45;cursor:default}
.su2 .sent{display:flex;flex-direction:column;gap:10px;padding:2px 4px 6px;font-size:13.5px;line-height:21px;color:#C9C7C2}
.su2 .sent b{color:#EDEDEB}
.su2 .sent .mail{font:700 30px 'Barlow Condensed',sans-serif;color:#3FB27F;letter-spacing:.06em}
'''
    for p in (0, 1):
        s = f'.p{p}'
        css += kf(p, 'shutclose', 'from{transform:scaleY(0)}to{transform:scaleY(1)}')
        css += kf(p, 'shutopen', 'from{transform:scaleY(1)}to{transform:scaleY(0)}')
        css += kf(p, 'hintin', 'from{opacity:0;transform:translateY(-3px);filter:blur(3px)}to{opacity:1;transform:none;filter:none}')
        css += f'''
{s}.su2.shot .cur2{{animation:shutclose{p} calc(80ms * {K}) {EASE} forwards}}
{s}.su2.shot .vdlg .lamp{{background:#3FB27F}}
{s}.su2.vchg.sentv .cur2{{animation:shutopen{p} calc(200ms * {K}) {EASE} both}}
{s}.su2.vchg.sentv .sent{{animation:fadein{p} calc(120ms * {K}) linear both}}
{s}.su2 .hint .tx{{display:inline-block}}
{s}.su2 .hint.fresh .tx{{animation:hintin{p} calc(200ms * {K}) {EASE} both}}
'''
    return css


def build_signup2():
    rows = ''.join(f'<div class="rw" style="top:{112 + 64 * i}px"></div>' for i in range(4))
    small = mark_small().replace('class="mk small"', 'class="m28"')
    eye = (f'<button type="button" class="eye2" aria-label="{{{{eyeLabel}}}}" onClick="{{{{toggleEye}}}}">'
           f'<sc-if value="{{{{eyeOpen}}}}" hint-placeholder-val="{{{{ false }}}}">{EYE_OFF}</sc-if><sc-if value="{{{{eyeShut}}}}" hint-placeholder-val="{{{{ true }}}}">{EYE}</sc-if></button>')
    rule = lambda key, text: f'<span class="{{{{{key}}}}}"><i></i>{CHECK}{text}</span>'
    form = f'''<sc-if value="{{{{showForm}}}}" hint-placeholder-val="{{{{ true }}}}"><div class="pane {{{{paneCls}}}}">
<sc-if value="{{{{showEmail}}}}" hint-placeholder-val="{{{{ true }}}}"><div class="fld em"><span>이메일</span><div class="inwrap"><input type="email" aria-label="이메일" autocomplete="email" value="{{{{email}}}}" class="{{{{emailCls}}}}" onInput="{{{{onEmail}}}}" placeholder="name@example.com"></div>
<sc-if value="{{{{emailHintOn}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="hint {{{{emailHintCls}}}}"><span class="tx">{{{{emailHint}}}}</span></div></sc-if></div></sc-if>
<sc-if value="{{{{showPw}}}}" hint-placeholder-val="{{{{ true }}}}"><div class="fld pw"><span>비밀번호</span><div class="inwrap"><input type="{{{{pwType}}}}" aria-label="비밀번호" autocomplete="{{{{pwAuto}}}}" value="{{{{pw}}}}" class="{{{{pwCls}}}}" onInput="{{{{onPw}}}}">{eye}</div>
<sc-if value="{{{{showRules}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="rules">{rule('r1', '8자 이상')}{rule('r2', '글자와 숫자 섞기')}</div></sc-if></div></sc-if>
<sc-if value="{{{{showConfirm}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="fld cf"><span>비밀번호 확인</span><div class="inwrap"><input type="{{{{pwType}}}}" aria-label="비밀번호 확인" autocomplete="new-password" value="{{{{pw2}}}}" class="{{{{pw2Cls}}}}" onInput="{{{{onPw2}}}}"></div>
<sc-if value="{{{{pw2HintOn}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="hint {{{{pw2HintCls}}}}"><span class="tx">{{{{pw2Hint}}}}</span></div></sc-if></div></sc-if>
<sc-if value="{{{{failed}}}}" hint-placeholder-val="{{{{ false }}}}"><p class="msg2">{{{{failText}}}}</p></sc-if>
</div></sc-if>
<sc-if value="{{{{showSent}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="sent"><span class="mail">CHECK MAIL</span>
<span><b>{{{{email}}}}</b> 로 확인 메일을 보냈습니다. 메일의 링크를 누른 뒤 로그인하세요.</span></div></sc-if>'''
    dlg = f'''<sc-if value="{{{{open}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="scrim" aria-label="닫기" onClick="{{{{close}}}}"></button>
<div class="vdlg" role="dialog" aria-label="{{{{headText}}}}"><div class="ph"><span class="tw"><sc-for list="{{{{heads}}}}" as="h" hint-placeholder-count="1"><span>{{{{h.t}}}}</span></sc-for></span><span class="lamp"></span><button type="button" aria-label="닫기" onClick="{{{{close}}}}">×</button></div>
<div class="vbody"><div class="vf2"><div class="cn"><i></i><i></i><i></i><i></i></div>
<div class="ro"><span>{{{{roLeft}}}}</span><b>{{{{state}}}}</b></div>
{form}
<span class="cur2 t"></span><span class="cur2 b"></span><span class="scan2"></span></div>
<div class="vfoot"><sc-if value="{{{{showForgot}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="link">비밀번호를 잊었을 때</button></sc-if>
<button type="button" class="ob" style="appearance:none;background:transparent;cursor:pointer;font:600 13px -apple-system,'Noto Sans KR',sans-serif;color:#C9C7C2" onClick="{{{{secondary}}}}">{{{{secText}}}}</button>
<button type="button" class="fb {{{{priCls}}}}" aria-disabled="{{{{priAria}}}}" onClick="{{{{primary}}}}">{{{{priText}}}}</button></div></div></div></sc-if>'''
    screen = f'''<div class="screen lp su su2 V1 {{{{stageCls}}}}" style="--k:{{{{k}}}}"><div class="bg"><div class="cbar">{small}<i></i>카메라 없음</div><div class="tt">카메라</div>{rows}</div>
<div class="sbar"><span>{{{{syncText}}}}</span>
<sc-if value="{{{{signedOut}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="in" onClick="{{{{show}}}}">로그인</button></sc-if>
<sc-if value="{{{{signedIn}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="ok">로그인됨</span></sc-if></div>
{dlg}<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    acts = ('<button class="replay" type="button" onClick="{{reopen}}">처음부터</button>'
            '<sc-for list="{{results}}" as="r" hint-placeholder-count="2"><button type="button" class="ghost {{r.cls}}" onClick="{{r.pick}}">{{r.t}}</button></sc-for>' + SPEEDS)
    chips_html = ('<div class="chips" style="grid-template-columns:repeat(2,minmax(0,1fr))"><sc-for list="{{modes}}" as="o" hint-placeholder-count="2">'
                  '<button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>')
    spec = ('<dl class="spec"><dd class="what">{{spec.what}}</dd><dt>시간</dt><dd>{{spec.time}}</dd>'
            '<dt>느낌</dt><dd>{{spec.feel}}</dd><dd class="why">{{spec.why}}</dd></dl>')
    changes = picked('', '이번에 고친 것 (2026-12-01)', [
        ('메일 보냄', '셔터가 먼저 닫히고(80ms, 기록등 초록), 닫힌 사이에 화면이 CHECK MAIL 로 바뀐 뒤 셔터가 열리며 드러난다(200ms). 앞 시안은 화면이 바뀌는 순간 셔터가 같이 돌아 묻혔음'),
        ('실패', '칸이 옆에서 밀려 들어오지 않는다. 그 칸만 빨간 테두리와 흔들림, 아래 문장. 앞 시안은 실패를 "화면 바뀜"으로 잘못 다뤄 이전 방향의 밀림이 다시 재생됐음. 단계형(U2)에서 이메일 문제로 1단계로 돌아갈 때만 뒤로(오른쪽으로) 밀림'),
        ('비밀번호 보기', '"보기" 글자 대신 눈 아이콘. 누르면 눈에 사선(숨기기), 두 칸이 함께 보임'),
        ('바로 안내', '쓰는 동안 칸 아래에 바로 알림. 이메일: 형식이 아니면 빨강, 맞으면 초록 "사용할 수 있는 형식". 비밀번호: 규칙 두 개가 맞을 때마다 초록 체크. 확인: 같으면 초록, 다르면 빨강. 모두 맞을 때만 [계정 만들기] 가 눌림. 안내는 흐림에서 또렷하게 200ms'),
        ('비밀번호 규칙', '시안의 "8자 이상 · 글자와 숫자 섞기"는 예시. 서버(Supabase) 설정과 맞춰 정해야 함'),
    ])
    body = f'''<div class="lwrap">
  <div class="stagewrap"><div class="phone">{screen}</div></div>
  <div class="rail"><div class="plate"><div class="h">SIGN UP · V1<span>칸에 직접 입력해 보기</span></div>{chips_html}{spec}</div>
    <div class="acts">{acts}</div>{changes}
  </div></div>'''
    data = json.dumps({'modes': [{'k': k, 't': t} for k, t, _ in SU_OPTS],
                       'specs': {k: dict(v, title=f'{k} {t}') for k, t, v in SU_OPTS}}, ensure_ascii=False)
    script = f'''const DATA = {data};{SPEED_JS}
const okEmail = (v) => /^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$/.test(v);
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'U1', tick = st.tick || 0, k = st.k || 1;
    const open = st.open ?? true, view = st.view || 'in', phase = st.phase || 'idle';
    const step = st.step || 1, dir = st.dir || '', result = st.result || 'mail';
    const email = st.email ?? 'photo@example.com', pw = st.pw ?? '', pw2 = st.pw2 ?? '';
    const nt = () => (this.state && this.state.tick || 0) + 1;
    const set = (patch) => {{ clearTimeout(this._t); this.setState({{ ...patch, tick: nt() }}); }};
    const go = (patch) => set({{ open: true, view: 'in', phase: 'idle', step: 1, dir: '', closing: false, synced: false, pw: '', pw2: '', show: false, ...patch, openTick: nt(), viewTick: nt() }});
    const later = (ms, fn) => {{ clearTimeout(this._t); this._t = setTimeout(fn, ms * (this.state.k || 1)); }};
    const closeNow = (patch) => {{
      this.setState({{ closing: true, tick: nt() }});
      later(460, () => this.setState({{ open: false, closing: false, phase: 'idle', ...patch, tick: nt() }}));
    }};
    const up = view === 'up', sent = view === 'sent', u2 = mode === 'U2' && up;
    const r1 = pw.length >= 8, r2 = /[A-Za-z가-힣]/.test(pw) && /[0-9]/.test(pw);
    const eOk = okEmail(email), pOk = r1 && r2, cOk = pw2.length > 0 && pw2 === pw;
    const ready = up ? (u2 ? (step === 1 ? eOk : pOk && cOk) : eOk && pOk && cOk) : (email.length > 0 && pw.length > 0);
    const send = () => {{
      if (phase === 'busy' || !ready) return;
      set({{ phase: 'busy' }});
      later(1500, () => {{
        if ((this.state.result || 'mail') === 'dup') {{
          const back = this.state.mode === 'U2' && (this.state.step || 1) !== 1;
          return set(back ? {{ phase: 'fail', fail: 'dup', step: 1, dir: 'bk', viewTick: nt() }} : {{ phase: 'fail', fail: 'dup' }});
        }}
        set({{ phase: 'shot' }});
        later(120, () => set({{ view: 'sent', phase: 'sent', viewTick: nt() }}));
      }});
    }};
    const signIn = () => {{
      if (phase === 'busy' || !ready) return;
      set({{ phase: 'busy' }});
      later(1500, () => {{ set({{ phase: 'done' }}); later(520, () => closeNow({{ synced: true }})); }});
    }};
    let primary, priText, secondary, secText;
    if (sent) {{ priText = '로그인으로'; primary = () => set({{ view: 'in', phase: 'idle', dir: 'bk', viewTick: nt(), pw: '', pw2: '' }}); secText = '메일 다시 보내기'; secondary = () => {{ set({{ phase: 'shot' }}); later(120, () => set({{ phase: 'sent', viewTick: nt() }})); }}; }}
    else if (!up) {{ priText = phase === 'busy' ? '로그인 중' : '로그인'; primary = signIn; secText = '계정 만들기'; secondary = () => set({{ view: 'up', phase: 'idle', step: 1, dir: 'fw', viewTick: nt(), pw: '', pw2: '' }}); }}
    else if (u2 && step < 2) {{ priText = '다음'; primary = () => ready && set({{ step: 2, dir: 'fw', phase: 'idle', viewTick: nt() }}); secText = '로그인으로'; secondary = () => set({{ view: 'in', dir: 'bk', phase: 'idle', viewTick: nt() }}); }}
    else {{ priText = phase === 'busy' ? '보내는 중' : '계정 만들기'; primary = send; secText = u2 ? '이전' : '로그인으로'; secondary = u2 ? () => set({{ step: 1, dir: 'bk', phase: 'idle', viewTick: nt() }}) : () => set({{ view: 'in', dir: 'bk', phase: 'idle', viewTick: nt() }}); }}
    const head = up || sent ? 'SIGN UP' : 'SIGN IN';
    const stateText = phase === 'shot' || sent ? 'MAIL SENT' : {{ idle: 'READY', busy: 'WRITING', done: 'SAVED', fail: 'ERROR' }}[phase];
    const dup = phase === 'fail' && st.fail === 'dup';
    const emailHint = !up ? '' : dup ? '이미 가입한 이메일입니다' : email.length === 0 ? '' : eOk ? '사용할 수 있는 형식입니다' : '이메일 형식이 아닙니다 (예: name@example.com)';
    const pw2Hint = pw2.length === 0 ? '' : cOk ? '두 비밀번호가 같습니다' : '두 비밀번호가 다릅니다';
    const hintFresh = (key, v) => {{ const was = (this._hints || {{}})[key]; this._hints = {{ ...(this._hints || {{}}), [key]: v }}; return was !== v ? 'fresh' : ''; }};
    return {{
      k, stageCls: ['p' + (tick % 2), mode, tick === (st.viewTick ?? 0) ? 'vchg' : '', up ? 'up' : '', sent ? 'sentv' : '', phase === 'busy' ? 'busy' : '', phase === 'done' ? 'done' : '', phase === 'shot' ? 'shot' : '', phase === 'fail' ? 'fail' : '', dup ? 'f-dup' : '', open && tick === (st.openTick ?? 0) ? 'opened' : '', st.closing ? 'closing' : ''].join(' '),
      open, headText: head, heads: [{{ t: head }}],
      roLeft: sent ? (mode === 'U2' ? 'CHECK MAIL · 3/3' : 'NEW ACCOUNT') : up ? (u2 ? (step === 1 ? 'EMAIL · 1/3' : 'PASSWORD · 2/3') : 'NEW ACCOUNT') : 'ACCOUNT',
      state: stateText,
      showForm: !sent, showSent: sent, paneCls: dir,
      showEmail: !u2 || step === 1, showPw: !u2 || step === 2, showConfirm: up && (!u2 || step === 2), showRules: up,
      email, pw, pw2,
      onEmail: (e) => this.setState({{ email: e.target.value, phase: phase === 'fail' ? 'idle' : phase }}),
      onPw: (e) => this.setState({{ pw: e.target.value }}), onPw2: (e) => this.setState({{ pw2: e.target.value }}),
      pwType: st.show ? 'text' : 'password', pwAuto: up ? 'new-password' : 'current-password',
      eyeOpen: !!st.show, eyeShut: !st.show, eyeLabel: st.show ? '비밀번호 숨기기' : '비밀번호 보기',
      toggleEye: () => this.setState({{ show: !st.show }}),
      emailCls: !up || email.length === 0 ? '' : dup || !eOk ? 'bad' : 'ok',
      pwCls: !up || pw.length === 0 ? '' : pOk ? 'ok' : '',
      pw2Cls: pw2.length === 0 ? '' : cOk ? 'ok' : 'bad',
      emailHintOn: !!emailHint, emailHint, emailHintCls: [dup || (!eOk && email.length) ? 'bad' : 'ok', hintFresh('e', emailHint)].join(' '),
      pw2HintOn: up && !!pw2Hint, pw2Hint, pw2HintCls: [cOk ? 'ok' : 'bad', hintFresh('c', pw2Hint)].join(' '),
      r1: r1 ? 'ok' : '', r2: r2 ? 'ok' : '',
      failed: dup && false, failText: '',
      showForgot: !up && !sent,
      primary, priText, secondary, secText, priCls: !sent && !ready ? 'off' : '', priAria: !sent && !ready ? 'true' : 'false',
      signedOut: !st.synced, signedIn: !!st.synced, syncText: st.synced ? '방금 동기화' : '동기화 안 함',
      spec: DATA.specs[mode],
      modes: DATA.modes.map((o) => ({{ ...o, cls: [o.k === mode ? 'on' : '', o.k === 'U1' ? 'rec' : ''].join(' '), pick: () => go({{ mode: o.k, view: 'up', dir: 'fw' }}) }})),
      speeds: speedChips(k, (p) => set(p)),
      results: [
        {{ t: '가입 결과: 확인 메일', cls: result === 'mail' ? 'on' : '', pick: () => this.setState({{ result: 'mail' }}) }},
        {{ t: '이미 가입한 이메일', cls: result === 'dup' ? 'on' : '', pick: () => this.setState({{ result: 'dup' }}) }},
      ],
      show: () => go({{}}), reopen: () => go({{}}), close: () => closeNow({{}}),
    }};
  }}
}}'''
    return page('회원가입', 'SIGN UP · V1', '회원가입',
                'V1 로그인 창의 회원가입. 휴대폰 안의 <b>계정 만들기</b>를 누르고 칸에 직접 써 본다. 규칙에 맞으면 초록, 아니면 빨강으로 바로 알려 준다.',
                body, script, LENS_CSS + PICK_CSS + logo_css() + vf_css() + su_css() + su2_css(), 1240)


BOARDS = {
    'FinalWait.dc.html': build_wait,
    'FinalSignIn.dc.html': build_sign,
    'FinalRest.dc.html': build_rest,
    'FinalPopup.dc.html': build_popup,
    'FinalWb.dc.html': build_wb,
    'BootLogo.dc.html': build_boot_logo,
    'LogoMotion.dc.html': build_logo_motion,
    'CameraSignIn.dc.html': build_cam_signin,
    'WindowCamera.dc.html': build_window_camera,
    'SignInViewfinder.dc.html': build_vf_signin,
    'SignUp.dc.html': build_signup2,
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
