"""Builds the second motion round (2026-12-01): a whole-app audit and new
interactive candidates per area, each from one designer lens.

Sources (read 2026-12-01): emilkowalski/skills (find-animation-opportunities,
review-animations STANDARDS, improve-animations AUDIT, choreograph, animate
RECIPES) and the design-motion-principles skill (Emil / Jakub / Jhey lenses).
This app is a phone tool: Jakub first, Emil second, Jhey only for rare
moments (waiting, empty, success).

- MotionAudit.dc.html  every motion in the app, verdict per area, two demos
- WaitLens.dc.html     camera waiting C1-C7, five candidates
- SignInLens.dc.html   sign-in popup, five candidates
- RestLens.dc.html     six gaps x three lenses

Usage: python3 tools/motion_lens.py canvas
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from motion_gaps import BASE_CSS, EASE, SLOTS, chips, page  # noqa: E402

INOUT = 'cubic-bezier(.77,0,.175,1)'   # Emil's strong ease-in-out (not an app token yet)
DRAWER = 'cubic-bezier(.32,.72,0,1)'   # Emil's drawer curve (not an app token yet)
SPRING = 'cubic-bezier(.34,1.56,.64,1)'  # app spring, for Jhey's rare moments only
K = 'var(--k)'

LENS_CSS = '''
.lens{display:inline-block;padding:0 7px;border-radius:999px;font:700 10px 'Barlow Condensed',sans-serif;letter-spacing:.08em;vertical-align:1px;margin-right:6px}
.lens.le{background:#26323A;color:#9CC3DA}.lens.lj{background:#2F2A1E;color:#F2C46B}.lens.lh{background:#3B1E1A;color:#F08F80}.lens.ln{background:#262523;color:#9C9A96}
.opt > .lens{align-self:flex-start}
.lensgrid .chips{grid-template-columns:repeat(3,minmax(0,1fr))}
.chip .lens{margin-right:0}
.spec .why{grid-column:1/-1;font-size:12px;color:#9C9A96;border-top:1px solid #262523;padding-top:8px}
.weights{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;padding:12px}
.weights div{border:1px solid #2F2D2B;border-radius:10px;padding:10px 12px;font-size:12.5px;line-height:19px;color:#C9C7C2}
.weights b{display:block;font-size:13px;color:#EDEDEB;margin-bottom:4px}
'''


def lens_tag(code):
    return {'E': '<span class="lens le">EMIL</span>', 'J': '<span class="lens lj">JAKUB</span>',
            'H': '<span class="lens lh">JHEY</span>', 'N': '<span class="lens ln">지금</span>'}[code[0]]


def opts_js(opts, rec):
    return json.dumps({
        'modes': [{'k': k, 't': t, 'lens': k[0]} for k, t, _ in opts],
        'specs': {k: dict(v, title=f'{k} {t}') for k, t, v in opts},
        'rec': rec,
    }, ensure_ascii=False)


LENS_CHIPS = ('<div class="chips"><sc-for list="{{modes}}" as="o" hint-placeholder-count="6">'
              '<button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><span class="lens {{o.lc}}">{{o.ln}}</span><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>')

SPEC = ('<dl class="spec"><dd class="what">{{spec.what}}</dd><dt>시간</dt><dd>{{spec.time}}</dd>'
        '<dt>느낌</dt><dd>{{spec.feel}}</dd><dd class="why">{{spec.why}}</dd></dl>')

SPEEDS = ('<sc-for list="{{speeds}}" as="s" hint-placeholder-count="2"><button type="button" class="ghost {{s.cls}}" '
          'onClick="{{s.pick}}">{{s.t}}</button></sc-for>')

MODES_JS = '''
const LENS = { E: ['le', 'EMIL'], J: ['lj', 'JAKUB'], H: ['lh', 'JHEY'], M: ['le', 'EMIL'], N: ['ln', '지금'] };
const modeChips = (cur, go) => DATA.modes.map((o) => ({ ...o, lc: LENS[o.lens][0], ln: LENS[o.lens][1],
  cls: [o.k === cur ? 'on' : '', o.k === DATA.rec ? 'rec' : ''].join(' '), pick: () => go({ mode: o.k }) }));
const speedChips = (k, go) => [1, 4].map((v) => ({ t: v === 1 ? '보통 속도' : '4배 느리게', cls: v === k ? 'on' : '', pick: () => go({ k: v }) }));
'''


def kf(p, name, body):
    return f'@keyframes {name}{p}{{{body}}}\n'


COMMON_KF = {
    'fadein': 'from{opacity:0}to{opacity:1}',
    'fadeout': 'from{opacity:1}to{opacity:0}',
    'mat': 'from{opacity:0;transform:translateY(4px);filter:blur(4px)}to{opacity:1;transform:none;filter:none}',
    'matscale': 'from{opacity:0;transform:scale(.96);filter:blur(6px)}to{opacity:1;transform:none;filter:none}',
    'grow96': 'from{opacity:0;transform:scale(.96)}to{opacity:1;transform:none}',
    'shrink96': 'from{opacity:1;transform:none}to{opacity:0;transform:scale(.96)}',
    'shrink98': 'from{opacity:1;transform:none}to{opacity:0;transform:scale(.98)}',
    'rise8': 'from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}',
    'up': 'from{transform:translateY(100%)}to{transform:none}',
    'down': 'from{transform:none}to{transform:translateY(100%)}',
    'shake': '0%,100%{transform:none}20%{transform:translateX(-6px)}40%{transform:translateX(6px)}60%{transform:translateX(-4px)}80%{transform:translateX(3px)}',
    'wipe': 'from{clip-path:inset(0 0 100% 0)}to{clip-path:inset(0 0 0 0)}',
    'flow': '0%{opacity:1;transform:translateX(-100%)}100%{opacity:1;transform:translateX(340%)}',
}


def common_kf(p):
    return ''.join(kf(p, n, b) for n, b in COMMON_KF.items())


# Non-uniform stagger, gaps shrinking (choreograph rule 3), first seven.
NONUNI = [0, 30, 55, 75, 90, 100, 110]


# ================================================================ audit

AUDIT = [
    # area, code, freq, now, verdict, cls, why
    ('하단 탭 막대 자리 표시', 'notch_nav_bar.dart', '하루 수십 번', '홈이 spring(되튐) 곡선으로 440ms 에 옮겨 감',
     '고침: ease 300ms, 되튐 없음', 'fix', 'Emil: 자주 쓰는 길에 되튐·긴 시간 금지 · Jakub: 제품 기본은 bounce 0'),
    ('탭 바꾸기 다이얼 회전', 'screen_turn.dart · app_shell.dart', '하루 수십 번', '화면이 큰 원을 따라 돌며 440ms',
     '줄임: 300ms, 도는 각도 절반', 'cut', 'Emil: 자주 쓰는 것은 300ms 아래 · 회전 비유는 유지'),
    ('목록 차례로 나타남 Reveal', 'motion/feedback.dart', '화면 처음 볼 때', '모든 줄이 같은 40ms 간격, 12px 떠오름',
     '고침: 간격을 줄여 가며(0·30·55·75·90…), 8px, 앞 일곱 줄만', 'fix', 'choreograph 규칙 3: 같은 간격은 기계처럼 보임'),
    ('앱 시작 다이얼', 'dial_spin_loader.dart · main.dart', '앱 열 때마다', '불러오기가 끝나도 다이얼이 다 돌 때까지(약 1.8초) 기다림',
     '줄임: 준비되면 다이얼을 기다리지 않고 넘김', 'cut', 'Emil: 매일 보는 것은 빨리 · 첫 실행만 끝까지'),
    ('누르기 PressScale', 'motion/feedback.dart', '하루 수십 번', '120ms 에 98%',
     '유지', 'keep', 'Emil 기준(0.95–0.98, 100–160ms) 안'),
    ('값 글자 바뀜 RollSwitcher', 'plate_card.dart', '하루 수십 번', '새 값이 아래에서 200ms',
     '유지', 'keep', '상태 표시 · 짧음'),
    ('화면 열기·닫기', 'motion/page_route.dart', '가끔', '누른 카드에서 열림 440, 닫힘 300',
     '유지', 'keep', 'Jakub: 200–500 · 닫힘이 더 빠름'),
    ('슬롯 고른 점', 'slot_column.dart', '하루 수십 번', '점이 spring 으로 튀어나옴 300ms',
     '유지(작은 점만 되튐 허용)', 'keep', 'choreograph: 작은 것일수록 되튐이 살아 보임'),
    ('동기화·다시 읽기 아이콘', 'state_icon.dart', '상태', '일하는 동안 1.2초에 한 바퀴',
     '유지', 'keep', '계속 도는 것은 linear'),
    ('필름 통 고를 때', 'film_canister.dart', '가끔', '뚜껑 점 켜짐 + 휴대폰 펼침',
     '유지', 'keep', '1차에서 고름(A2·A4·P2)'),
    ('연결 중 다이얼', 'app_shell.dart ConnectingVeil', '가끔', '다이얼 + 최소 0.9초 남김',
     '유지', 'keep', '번쩍임 막기(짧게 끝나도 한 번은 읽힘)'),
    ('팝업 전부(확인 창·메뉴·아래 판·저장 팝업·슬롯 고르기)', 'motion/covers.dart 외', '가끔',
     '90% 되튐, 닫힘은 흐림만, 메뉴 줄 차례, 등장 두 겹', '고침 → PopupMotion 보드', 'fix', 'Emil 모달·팝오버 레시피 · 등장 하나'),
    ('연결 대기 C1–C7', 'waiting_slots.dart', '카메라 없을 때', '번호 색만 딱딱 바뀜', '새로 → WaitLens', 'add', '상태 표시 · 드문 순간이라 Jhey 허용'),
    ('로그인 팝업 안', 'sign_in_page.dart', '드묾', '열기·글자·흔들림, 성공 표시 없음', '새로 → SignInLens', 'add', '결과가 분명해야 함'),
    ('앱 시작 → 첫 화면', 'main.dart', '앱 열 때마다', '화면이 통째로 바뀜(끊김)', '더함 → RestLens 1', 'add', '끊김 막기'),
    ('읽기 끝 → 슬롯 카드', 'slots_page.dart', '가끔', '카드가 한 번에 나타남', '더함 → RestLens 2', 'add', '같은 자리에서 채워짐'),
    ('사진 칸 불러오기', 'photo_thumbnail.dart', '스크롤마다', '툭 나타남', '처음 불러올 때만 → RestLens 3', 'add', '자주 보는 곳은 짧고 약하게'),
    ('빈 상태', 'slot_dots.dart EmptyState', '드묾', '멈춤', '더함 → RestLens 4', 'add', '드문 순간: 맛을 낼 수 있는 곳'),
    ('연결 실패 카드', 'app_shell.dart', '가끔', '200ms 서로 바뀜', '고침 → RestLens 5', 'fix', '오류는 장난스럽지 않게'),
    ('레시피 사진 띠', 'recipe_photo_strip.dart', '가끔', '한 번에 나타남', '더함 → RestLens 6', 'add', '필름 비유'),
]

REJECTED = [
    ('사진 목록 줄마다 차례로 나타남', '스크롤하며 하루 수십 번 보는 목록. Emil 빈도 관문에서 탈락'),
    ('지도 핀이 떨어지는 움직임', '읽어야 하는 정보(위치). 기능 관문에서 탈락'),
    ('알림 줄(SnackBar) 새 움직임', 'Material 이 길이만 바꾸게 함. 효과 대비 손이 큼'),
    ('키보드로 여는 메뉴의 움직임', '키보드 동작은 움직이지 않음(Raycast 처럼). 지금도 없음'),
    ('값 판 숫자가 굴러가는 계기판 효과', '사용자가 읽는 숫자. 장식은 방해'),
]


def audit_css():
    css = '''
.aud{border:1px solid #2F2D2B;border-radius:14px;overflow:hidden}
.ar{display:grid;grid-template-columns:230px 200px 110px 1fr 250px 1fr;gap:12px;padding:9px 14px;border-top:1px solid #262523;font-size:13px;line-height:19px;color:#C9C7C2;align-items:start}
.ar.h{background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-weight:700;border-top:0}
.ar span:first-child{color:#EDEDEB;font-weight:600}
.ar.h span:first-child{color:#131210}
.ar code{font-size:11.5px;color:#9C9A96;word-break:break-all}
.vd{font-weight:700}
.vd.keep{color:#3FB27F}.vd.fix{color:#F2A93B}.vd.cut{color:#9CC3DA}.vd.add{color:#E85A47}
.two{display:grid;grid-template-columns:1fr 1fr;gap:20px;margin:24px 0}
.demo{border:1px solid #2F2D2B;border-radius:14px;background:#141311;overflow:hidden}
.demo .h{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-weight:700;font-size:13px}
.pair{display:grid;grid-template-columns:1fr 1fr;gap:12px;padding:12px}
.pair em{font-style:normal;font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.1em;color:#9C9A96}
.pair .b em{color:#E85A47}
.stage{position:relative;height:250px;border:1px solid #2A2826;border-radius:12px;background:#131210;overflow:hidden;margin-top:6px}
.ln{height:26px;margin:8px 12px 0;border:1px solid #2F2D2B;border-radius:6px;background:#1A1917}
.nav{position:absolute;left:12px;right:12px;bottom:40px;height:56px;border-radius:14px;background:#DCD9D2;overflow:hidden}
.notch{position:absolute;top:0;bottom:0;width:25%;background:#131210;border-radius:12px;box-shadow:inset 0 0 0 2px #E85A47}
.navlbl{position:absolute;left:12px;right:12px;bottom:16px;display:flex;justify-content:space-around;font-size:11px;color:#9C9A96}
.dsc{padding:0 14px 14px;font-size:12.5px;line-height:19px;color:#C9C7C2}
.rej{border:1px solid #2F2D2B;border-radius:14px;padding:12px 16px;font-size:13px;line-height:21px;color:#C9C7C2;margin-top:16px}
.rej b{color:#EDEDEB}
'''
    for p in (0, 1):
        css += common_kf(p)
        css += kf(p, 'riseu', 'from{opacity:0;transform:translateY(12px)}to{opacity:1;transform:none}')
        for i in range(7):
            css += f'.p{p} .a .ln:nth-child({i + 1}){{animation:riseu{p} calc(300ms * {K}) {EASE} both;animation-delay:calc({i * 40}ms * {K})}}\n'
            css += f'.p{p} .b .ln:nth-child({i + 1}){{animation:rise8{p} calc(300ms * {K}) {EASE} both;animation-delay:calc({NONUNI[i]}ms * {K})}}\n'
        css += kf(p, 'notch', 'from{left:0}to{left:75%}')
        css += f'.p{p} .a .notch{{animation:notch{p} calc(440ms * {K}) {SPRING} both;animation-delay:calc(300ms * {K})}}\n'
        css += f'.p{p} .b .notch{{animation:notch{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(300ms * {K})}}\n'
    return css


def build_audit():
    head = '<div class="ar h"><span>곳</span><span>코드</span><span>빈도</span><span>지금</span><span>판정</span><span>근거</span></div>'
    rows = ''.join(f'<div class="ar"><span>{a}</span><code>{c}</code><span>{f}</span><span>{n}</span><span class="vd {cl}">{v}</span><span>{w}</span></div>'
                   for a, c, f, n, v, cl, w in AUDIT)
    lines = ''.join('<div class="ln"></div>' for _ in range(7))
    nav = '<div class="nav"><div class="notch"></div></div><div class="navlbl"><span>레시피</span><span>세트</span><span>카메라</span><span>사진</span></div>'
    rej = ''.join(f'<li><b>{a}</b> · {b}</li>' for a, b in REJECTED)
    body = f'''<div class="weights" style="padding:0 0 18px"><div><b><span class="lens lj">JAKUB</span>주 기준</b>휴대폰 앱이라 매일 여러 번 쓴다. 눈치채지 못할 만큼 은은하게, 나갈 때는 들어올 때보다 약하게, 되튐 없이.</div>
<div><b><span class="lens le">EMIL</span>다음 기준</b>도구라 빨라야 한다. 하루 수십 번 보는 것은 줄이거나 없앤다. UI 는 300ms 아래(팝업·판은 예외).</div>
<div><b><span class="lens lh">JHEY</span>드문 순간만</b>카메라 기다림, 빈 상태, 처음 실행, 성공. 이런 곳에서만 장난스러운 움직임을 허용한다.</div></div>
<div class="acts" style="margin-bottom:14px"><button class="replay" type="button" onClick="{{{{replay}}}}">아래 두 예 다시 재생</button>{SPEEDS}</div>
<div class="two" style="--k:{{{{k}}}}">
 <div class="demo {{{{stageCls}}}}"><div class="h">목록 차례로 나타남 Reveal<span>고침</span></div><div class="pair"><div class="a"><em>지금 · 같은 40ms</em><div class="stage">{lines}</div></div><div class="b"><em>고침 · 줄어드는 간격</em><div class="stage">{lines}</div></div></div>
 <div class="dsc">왼쪽은 메트로놈처럼 같은 박자로 내려온다. 오른쪽은 앞쪽이 먼저 빨리 오고 뒤로 갈수록 붙어 들어와 하나의 물결로 읽힌다(choreograph 규칙 3).</div></div>
 <div class="demo {{{{stageCls}}}}"><div class="h">하단 탭 막대 자리 표시<span>고침</span></div><div class="pair"><div class="a"><em>지금 · spring 440</em><div class="stage">{nav}</div></div><div class="b"><em>고침 · ease 300</em><div class="stage">{nav}</div></div></div>
 <div class="dsc">탭은 하루 수십 번 누른다. 되튀며 지나쳤다 돌아오는 홈은 매번 눈을 끈다. 되튐 없이 짧게 가면 누른 곳으로 바로 간다.</div></div>
</div>
<div class="aud">{head}{rows}</div>
<div class="rej"><b>움직임을 넣지 않기로 한 곳</b> (find-animation-opportunities 의 거절 목록)<ul>{rej}</ul></div>'''
    script = MODES_JS.replace('DATA.', '({modes:[]}).') + '''
class Component extends DCLogic {
  renderVals() {
    const st = this.state || {};
    const tick = st.tick || 0, k = st.k || 1;
    const go = (patch) => this.setState({ ...patch, tick: tick + 1 });
    return {
      k, stageCls: 'p' + (tick % 2),
      spec: { title: '판정 20곳 · 거절 5곳' },
      speeds: speedChips(k, go),
      replay: () => go({}),
    };
  }
}'''
    return page('움직임 전역 검수', 'MOTION AUDIT · EMIL · JAKUB · JHEY', '움직임 전역 검수',
                '앱의 움직임과 빈 곳을 모두 스킬 기준(emilkowalski/skills, design-motion-principles)으로 다시 판정했다. <b>유지·고침·줄임·더함</b>과 근거, 넣지 않을 곳까지. 새 시안은 옆 보드들에 있다.',
                body, script, LENS_CSS + audit_css(), 1900)


# ================================================================ waiting

WAIT2 = [
    ('N0', '지금 앱', {
        'what': '번호 색만 350ms 마다 딱 켜져 남고, 일곱 개가 다 켜지면 한꺼번에 꺼진다. 연결되면 카드가 바로 바뀐다',
        'time': '한 바퀴 2.8초', 'feel': '멈춘 화면처럼 보임',
        'why': '판정: 상태가 바뀌는 순간(색)에 다리가 없음. 연결 순간도 끊김'}),
    ('E1', '조용한 신호', {
        'what': '카드는 멈춰 있고, 안내 줄의 플러그 아이콘만 6초에 한 번 살짝 흐려졌다 돌아온다(처음은 2.5초 뒤). 연결되면 일곱 카드의 내용이 함께 200ms 에 바뀐다',
        'time': '신호 6초 간격 · 바뀜 200ms(ease-out)', 'feel': '가장 차분함. 기다리는 화면이 시끄럽지 않음',
        'why': 'Emil: 주의 끌기 반복은 2.5초 뒤 시작, 드물게 반복 · 같은 순간 바뀌는 것은 함께(차례 없음)'}),
    ('J1', '은은한 빛', {
        'what': '빈 줄 위로 부드러운 빛이 일곱 카드에 동시에 지나간다(불러오는 중의 익숙한 신호). 연결되면 내용이 흐림에서 또렷하게 4px 떠오르며 나타나고, 앞 카드부터 간격이 줄어들며 이어진다',
        'time': '빛 1.6초 · 채움 300ms, 간격 0·30·55·75·90·100·110', 'feel': '제품다운 마감. 눈치채지 못할 만큼',
        'why': 'Jakub: 흐림+투명+작은 이동으로 나타남 · choreograph: 줄어드는 간격'}),
    ('J2', '차례로 밝아짐', {
        'what': 'W3 을 다듬은 안. 카드가 떠오르지 않고 테두리와 번호만 200ms 에 밝아진다. 간격이 줄어들며 C7 까지 한 물결로 가고, 함께 꺼진 뒤 1.5초 쉰다. 연결되면 J1 처럼 채워진다',
        'time': '물결 1.4초 + 남김 1.2초 + 쉼 1.5초 · 채움 300ms', 'feel': '1차에서 고른 W3 의 느낌을 살리되 덜 들썩임',
        'why': 'Jakub: 들썩이는 4px 대신 빛만 · Emil: 반복 사이 쉼'}),
    ('H1', '케이블 신호', {
        'what': '카드 왼쪽 선을 따라 빨간 점이 플러그에서 C7 까지 미끄러져 내려가고, 점이 지나는 카드가 잠깐 빛난다. 연결되면 선이 위에서 아래로 차오르며 점이 지난 카드부터 내용이 나타난다',
        'time': '점 2.4초(ease-in-out) + 쉼 1초 · 채움: 선 440ms, 카드는 점을 따라', 'feel': 'USB 로 잇는다는 뜻이 보임. 놀이에 가장 가까움',
        'why': 'Jhey: 드문 순간의 놀이 · choreograph: 원인(선)→결과(카드)를 이어 붙임'}),
    ('H2', '필름 계수기', {
        'what': '위에 필름 계수기처럼 C1→C7 숫자가 굴러 넘어가고, 그 번호의 카드만 켜진다. 연결되면 카드 묶음이 필름 한 칸만큼 감겨 올라가며 내용이 나타난다',
        'time': '숫자 450ms 마다(ease-in-out) · 감김 440ms', 'feel': '필름 비유. 켜진 것이 하나라 덜 번잡',
        'why': 'Jhey: 비유를 움직임으로 · Emil 강한 ease-in-out 은 화면 안 이동에'}),
]


def wait_css():
    css = '''
.th{padding:28px 20px 6px}.th b{display:block;font-size:24px;font-weight:700}.th span{font-size:13px;color:#9C9A96}
.note{display:flex;align-items:center;gap:8px;padding:6px 20px 0;font-size:13px;color:#9C9A96}
.note .plug{flex:none;display:block}
.help{padding:6px 20px 10px;font-size:13px;color:#9C9A96}
.counter{display:none;margin:0 20px 8px;height:34px;border:1px solid #2F2D2B;border-radius:8px;background:#0E0D0C;overflow:hidden;position:relative;width:76px}
.H2 .counter{display:block}
.counter .roll{position:absolute;left:0;right:0;top:0}
.counter .roll i{display:block;height:34px;line-height:34px;text-align:center;font:700 22px 'Barlow Condensed',sans-serif;font-style:normal;color:#E85A47}
.list{position:relative;margin:0 20px;padding-left:12px}
.wire{position:absolute;left:2px;top:0;width:2px;bottom:8px;background:#262523;border-radius:1px;display:none}
.wire .fill{display:block;position:absolute;inset:0;background:#E85A47;clip-path:inset(0 0 100% 0)}
.wire .dot{display:block;position:absolute;left:-3px;top:0;width:8px;height:8px;border-radius:50%;background:#E85A47;box-shadow:0 0 10px #E85A47;opacity:0}
.H1 .wire{display:block}
.card{position:relative;height:56px;margin-bottom:8px;border:1px solid #262523;border-radius:8px;display:flex;align-items:center;gap:12px;padding:0 12px;box-sizing:border-box;background:#131210}
.card .n{font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:22px;width:34px;color:#8A8781}
.card .body{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.card .bar{display:block;height:8px;border-radius:4px;background:#1A1917}
.card .bar.s{width:28%}
.card b{font-size:14px}
.card small{font-family:'Barlow Condensed',sans-serif;font-size:11px;letter-spacing:.04em;color:#9C9A96}
.filled .card{border-color:#2F2D2B;background:#1A1917}
.filled .card .n{color:#9C9A96}
.filled .card:first-of-type{border-color:#E85A47;background:#201F1D}
.filled .card:first-of-type .n{color:#E85A47}
.J1.wait .card .bar{background:linear-gradient(90deg,#1A1917 0%,#1A1917 35%,#2A2826 50%,#1A1917 65%,#1A1917 100%);background-size:300% 100%}
.veil{position:absolute;inset:0;z-index:8;background:rgba(19,18,16,.86);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;font-weight:700}
.spin{width:96px;height:96px;border-radius:50%;border:2px solid #3B3936;position:relative}
.spin i{position:absolute;left:50%;top:50%;width:8px;height:8px;margin:-4px;border-radius:50%;background:#5E5C59}
'''
    for k in range(7):
        css += f'.spin i:nth-child({k + 1}){{transform:rotate({k * 360 / 7:.2f}deg) translateY(-40px)}}\n'
    for p in (0, 1):
        css += common_kf(p)
        # N0: hard switch per step (as the app).
        for i in range(7):
            on = (i + 1) / 8 * 100
            css += kf(p, f'n0_{i}', f'0%,{on - .1:.2f}%{{color:#8A8781}}{on:.2f}%,99.9%{{color:#E85A47}}100%{{color:#8A8781}}')
            css += f'.p{p}.N0.wait .card:nth-of-type({i + 1}) .n{{animation:n0_{i}{p} calc(2800ms * {K}) linear infinite}}\n'
        # E1: attention pulse on the plug.
        css += kf(p, 'pulse', '0%,70%{opacity:1}80%{opacity:.35}90%,100%{opacity:1}')
        css += f'.p{p}.E1.wait .plug{{animation:pulse{p} calc(6000ms * {K}) {EASE} infinite;animation-delay:calc(2500ms * {K})}}\n'
        # J1: one shimmer for all bars at once.
        css += kf(p, 'shim', 'from{background-position:100% 0}to{background-position:0 0}')
        css += f'.p{p}.J1.wait .card .bar{{animation:shim{p} calc(1600ms * {K}) linear infinite}}\n'
        # J2: wave with shrinking gaps; lap 4100ms.
        lap = 4100
        starts = [200 + g * 4.2 for g in [0, 70, 130, 180, 220, 250, 270]]  # shrinking, ms
        for i, s in enumerate(starts):
            a = s / lap * 100
            b = (s + 200) / lap * 100
            off1 = 2600 / lap * 100
            off2 = 2800 / lap * 100
            css += kf(p, f'j2_{i}', f'0%,{a:.2f}%{{color:#8A8781;border-color:#262523}}{b:.2f}%,{off1:.2f}%{{color:#E85A47;border-color:rgba(232,90,71,.55)}}{off2:.2f}%,100%{{color:#8A8781;border-color:#262523}}')
            css += f'.p{p}.J2.wait .card:nth-of-type({i + 1}),.p{p}.J2.wait .card:nth-of-type({i + 1}) .n{{animation:j2_{i}{p} calc({lap}ms * {K}) {EASE} infinite}}\n'
        # H1: dot travels down 2400ms of a 3400ms lap.
        lap = 3400
        css += kf(p, 'dot', f'0%{{opacity:1;top:0}}{2400 / lap * 100:.2f}%{{opacity:1;top:calc(100% - 8px)}}{2700 / lap * 100:.2f}%,100%{{opacity:0;top:calc(100% - 8px)}}')
        css += f'.p{p}.H1.wait .wire .dot{{animation:dot{p} calc({lap}ms * {K}) {INOUT} infinite}}\n'
        for i in range(7):
            # Position along the ease-in-out is approximated: centre of card i.
            f = (i * 64 + 28) / (7 * 64)
            t = 2400 * (0.5 + (f - 0.5) * 0.62) if 0.2 < f < 0.8 else 2400 * (f * 0.75 if f <= 0.2 else 1 - (1 - f) * 0.75)
            a = max(0, t - 120) / lap * 100
            m = t / lap * 100
            b = (t + 400) / lap * 100
            css += kf(p, f'h1_{i}', f'0%,{a:.2f}%{{border-color:#262523;color:#8A8781}}{m:.2f}%{{border-color:#E85A47;color:#E85A47}}{b:.2f}%,100%{{border-color:#262523;color:#8A8781}}')
            css += f'.p{p}.H1.wait .card:nth-of-type({i + 1}),.p{p}.H1.wait .card:nth-of-type({i + 1}) .n{{animation:h1_{i}{p} calc({lap}ms * {K}) linear infinite}}\n'
        # H2: counter rolls C1..C7, 450ms each; one card lit at a time.
        lap = 450 * 7
        stops = ''.join(f'{(i / 7) * 100:.2f}%,{((i + .7) / 7) * 100:.2f}%{{transform:translateY({-34 * i}px)}}' for i in range(7))
        css += kf(p, 'roll', stops + '100%{transform:translateY(-238px)}')
        css += f'.p{p}.H2.wait .counter .roll{{animation:roll{p} calc({lap}ms * {K}) {INOUT} infinite}}\n'
        for i in range(7):
            a, b = i / 7 * 100, (i + 1) / 7 * 100
            body = (f'0%,{max(0, a - .01):.2f}%{{color:#8A8781;border-color:#262523}}{a:.2f}%,{b - .01:.2f}%{{color:#E85A47;border-color:rgba(232,90,71,.55)}}{b:.2f}%,100%{{color:#8A8781;border-color:#262523}}'
                    if i else f'0%,{b - .01:.2f}%{{color:#E85A47;border-color:rgba(232,90,71,.55)}}{b:.2f}%,100%{{color:#8A8781;border-color:#262523}}')
            css += kf(p, f'h2_{i}', body)
            css += f'.p{p}.H2.wait .card:nth-of-type({i + 1}),.p{p}.H2.wait .card:nth-of-type({i + 1}) .n{{animation:h2_{i}{p} calc({lap}ms * {K}) linear infinite}}\n'
        # Connecting veil.
        for kk in range(7):
            css += f'.p{p} .spin i:nth-child({kk + 1}){{animation:chase{p} calc(1400ms * {K}) linear infinite;animation-delay:calc({kk * 200}ms * {K})}}\n'
        css += kf(p, 'chase', '0%,14%{background:#E85A47}28%,100%{background:#5E5C59}')
        css += f'.p{p} .veil{{animation:fadein{p} calc(200ms * {K}) {EASE} both}}\n'
        # Filled.
        css += f'.p{p}.E1.filled .card .body{{animation:fadein{p} calc(200ms * {K}) {EASE} both}}\n'
        for i in range(7):
            css += f'.p{p}.J1.filled .card:nth-of-type({i + 1}),.p{p}.J2.filled .card:nth-of-type({i + 1}){{animation:mat{p} calc(300ms * {K}) {EASE} both;animation-delay:calc({NONUNI[i]}ms * {K})}}\n'
            css += f'.p{p}.H1.filled .card:nth-of-type({i + 1}) .body{{animation:wipe{p} calc(220ms * {K}) {EASE} both;animation-delay:calc({int(440 * (i + .5) / 7)}ms * {K})}}\n'
        css += kf(p, 'fill', 'from{clip-path:inset(0 0 100% 0)}to{clip-path:inset(0 0 0 0)}')
        css += f'.p{p}.H1.filled .wire .fill{{animation:fill{p} calc(440ms * {K}) {INOUT} both}}\n'
        css += kf(p, 'wind', 'from{transform:translateY(64px)}to{transform:none}')
        css += f'.p{p}.H2.filled .list{{animation:wind{p} calc(440ms * {K}) {INOUT} both}}\n'
        css += f'.p{p}.H2.filled .card .body{{animation:fadein{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(200ms * {K})}}\n'
    return css


PLUG = ('<svg class="plug" width="16" height="16" viewBox="0 0 16 16" aria-hidden="true"><path d="M5 1v4M11 1v4M3 5h10v3a5 5 0 0 1-10 0zM8 13v2" '
        'stroke="#9C9A96" stroke-width="1.4" fill="none" stroke-linecap="round"/></svg>')


def phone_rail(screen, head, sub, acts, notes):
    return f'''<div class="grid lensgrid">
    <div class="stagewrap"><div class="phone">{screen}</div></div>
    <div class="rail">
      <div class="plate"><div class="h">{head}<span>{sub}</span></div>{LENS_CHIPS}{SPEC}</div>
      <div class="acts">{acts}{SPEEDS}</div>
      <div class="notes">{notes}</div>
    </div>
  </div>'''


def build_wait():
    data = opts_js(WAIT2, 'J2')
    slots = json.dumps([{'n': f'C{i + 1}', 'i': i, 'w': f'{w * 100:.0f}%', 'name': s[0], 'film': s[1], 'vals': s[2]}
                        for i, (s, w) in enumerate(zip(SLOTS, [.62, .48, .7, .4, .56, .52, .44]))], ensure_ascii=False)
    roll = ''.join(f'<i>C{i + 1}</i>' for i in range(7)) + '<i>C1</i>'
    cards = '''<sc-for list="{{cards}}" as="c" hint-placeholder-count="7"><div class="card"><span class="n">{{c.n}}</span><div class="body">
<sc-if value="{{c.blank}}" hint-placeholder-val="{{ true }}"><i class="bar" style="width:{{c.w}}"></i><i class="bar s"></i></sc-if>
<sc-if value="{{c.full}}" hint-placeholder-val="{{ false }}"><b>{{c.name}}</b><small>{{c.film}} · {{c.vals}}</small></sc-if></div></div></sc-for>'''
    screen = f'''<div class="screen {{{{stageCls}}}}" style="--k:{{{{k}}}}">
<div class="th"><b>카메라</b><span>{{{{sub}}}}</span></div>
<div class="note">{PLUG}<span>{{{{noteText}}}}</span></div>
<div class="help">› 연결이 안 될 때</div>
<div class="counter"><div class="roll">{roll}</div></div>
<div class="list"><span class="wire"><span class="fill"></span><span class="dot"></span></span>{cards}</div>
<sc-if value="{{{{veil}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="veil"><div class="spin"><i></i><i></i><i></i><i></i><i></i><i></i><i></i></div><span>카메라 연결 중</span></div></sc-if>
<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    acts = '<button class="replay" type="button" onClick="{{connect}}">카메라 꽂아 보기</button><button class="ghost" type="button" onClick="{{unplug}}">카메라 빼기</button>'
    notes = ('<b>보는 법</b> · 시안을 고르면 기다리는 움직임이 돈다. <b>카메라 꽂아 보기</b>는 연결 중 다이얼(0.9초) 뒤 C1–C7 이 채워지는 순간까지. '
             '<b>4배 느리게</b>로 물결과 겹침을 본다.<br><b>모두 같은 규칙</b> · transform·opacity·blur·clip 만, 움직임 줄이기면 반복은 멈추고 채움은 흐림만. '
             '1차 W1–W5 는 ⓪-1 페이지에 기록으로 남겨 둔다.')
    body = phone_rail(screen, 'WAITING · 2차', '카메라가 없을 때 · 연결될 때', acts, notes)
    script = f'''const DATA = {opts_js(WAIT2, 'J2')};
const SLOTS = {slots};{MODES_JS}
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'J2', tick = st.tick || 0, phase = st.phase || 'wait', k = st.k || 1;
    const go = (patch) => {{ clearTimeout(this._t); this.setState({{ phase: 'wait', ...patch, tick: (this.state && this.state.tick || 0) + 1 }}); }};
    const full = phase === 'filled';
    return {{
      k, stageCls: ['p' + (tick % 2), mode, phase].join(' '),
      sub: full ? 'X-T5 · 연결됨' : '연결 안 됨',
      noteText: full ? '사용자 설정 7개를 불러왔습니다' : '카메라를 USB로 연결하면 사용자 설정을 바로 불러옵니다',
      veil: phase === 'connect',
      cards: SLOTS.map((s) => ({{ ...s, blank: !full, full }})),
      spec: DATA.specs[mode],
      modes: modeChips(mode, go), speeds: speedChips(k, (p) => go({{ ...p, phase }})),
      connect: () => {{
        go({{ phase: 'connect' }});
        this._t = setTimeout(() => this.setState({{ phase: 'filled', tick: (this.state.tick || 0) + 1 }}), 1100 * k);
      }},
      unplug: () => go({{ phase: 'wait' }}),
    }};
  }}
}}'''
    del data
    return page('연결 대기 2차', 'CAMERA WAITING · LENSES', '연결 대기 2차',
                '스킬 기준 새 시안 다섯 개(지금 앱 포함 여섯). 칩 앞의 <b>EMIL · JAKUB · JHEY</b> 는 어느 관점의 안인지다. 기다리는 움직임과 <b>연결되는 순간</b>을 함께 본다.',
                body, script, LENS_CSS + wait_css(), 1040)


# ================================================================ sign in

SIGN2 = [
    ('N0', '지금 앱', {
        'what': '창이 90% 에서 되튀며 커지고, 로그인 중엔 칸이 쉬고 단추 글자만 바뀐다. 되면 말없이 닫히고, 틀리면 비밀번호 칸이 흔들린다',
        'time': '열기 300 · 닫기 200(흐림만)', 'feel': '성공했는지 닫힌 뒤에야 앎',
        'why': '판정: 되튐, 닫힘이 열림과 다름, 성공 표시 없음'}),
    ('E1', '최소', {
        'what': '창은 96% 에서 250ms 에 커진다(되튐 없음). 로그인 중엔 단추 글자만 바뀌고 폭은 그대로. 되면 바로 닫히고, 아래 동기화 표시가 한 바퀴 돌며 "로그인됨"이 그 자리에 뜬다',
        'time': '열기 250 · 닫기 200(같은 길 거꾸로)', 'feel': '가장 빠름. 결과는 상태가 사는 곳(동기화 줄)에서',
        'why': 'Emil 모달 레시피 · 피드백은 원인이 있는 곳에'}),
    ('J1', '흐림으로 또렷하게', {
        'what': '창이 흐림에서 또렷해지며 96% 에서 커진다. 로그인 중엔 머리 아래 빨간 줄이 흐르고 단추 글자는 흐림을 거쳐 바뀐다. 되면 단추 안에 ✓ 가 또렷해지며 "로그인됨", 0.44초 뒤 창은 98% 로 살짝만 줄며 사라진다',
        'time': '열기 300 · 글자 200 · 완료 440 · 닫기 200', 'feel': '부드럽고 분명함. 나갈 때가 들어올 때보다 약함',
        'why': 'Jakub: 흐림+투명 등장, 아이콘 바뀜도 흐림으로, 나감은 더 약하게'}),
    ('J2', '단추가 변함', {
        'what': '로그인을 누르면 단추 안이 왼쪽부터 천천히 차오른다(80% 까지). 되면 끝까지 차고 단추가 둥근 ✓ 로 줄어든 뒤 창이 닫힌다. 틀리면 차오른 것이 빠르게 빠지고 칸이 흔들린다',
        'time': '차오름 1.2초(느리게) · 빠짐 200(빠르게) · 줄어듦 300', 'feel': '누른 그 단추가 결과를 말함',
        'why': 'Emil: 비대칭 시간(기다림은 느리게, 응답은 빠르게) · 상태 표시는 바뀌는 그 물체에서'}),
    ('H1', '마크 눈금', {
        'what': '창이 뜰 때 마크의 빨간 점이 다이얼을 돌려 맞추듯 들어온다. 로그인 중엔 점이 눈금을 한 칸씩 딸깍 옮긴다(계속 돌지 않음). 되면 점이 맨 위로 튀듯 돌아오고 테두리가 한 번 빨개진다',
        'time': '들어옴 440 · 눈금 300 · 완료 440(되튐)', 'feel': '시작 화면 다이얼과 이어짐. 로그인은 드물어 되튐 허용',
        'why': 'Jhey: 드문 순간의 맛 · 단추 안이 아니라 머리 마크에서만'}),
    ('M1', '휴대폰 아래 판', {
        'what': '휴대폰에서는 아래에서 판이 서랍 곡선으로 올라온다. 로그인 중엔 판 위쪽에 흐르는 줄, 되면 "로그인됨 ✓" 뒤 판이 같은 길로 내려가고 아래 막대에 "로그인됨"이 또렷해진다',
        'time': '올라옴 500(서랍 곡선) · 내려감 300', 'feel': '한 손으로 쓰기 쉬움. 설정·필터 판과 같은 모양',
        'why': 'Emil 서랍 레시피(0.32, 0.72, 0, 1) · 들어온 쪽으로 나감'}),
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
.M1 .dlg{{left:0;right:0;top:auto;bottom:0;border-radius:24px 24px 0 0;padding-bottom:18px}}
.ph{{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 6px 0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:14px;letter-spacing:.08em;position:relative}}
.M1 .ph{{border-radius:24px 24px 0 0}}
.ph .x{{appearance:none;border:0;background:transparent;width:28px;height:28px;font-size:18px;color:#5C5954;cursor:pointer}}
.flow{{position:absolute;left:0;bottom:-2px;height:2px;width:30%;background:{'#E85A47'};opacity:0}}
.db{{padding:18px 16px 16px;display:flex;flex-direction:column;gap:12px}}
.mark{{align-self:center}}
.fld{{display:flex;flex-direction:column;gap:4px;font-size:12px;color:#9C9A96}}
.fld i{{font-style:normal;height:40px;border:1px solid #3B3936;border-radius:8px;background:#131210;display:flex;align-items:center;padding:0 12px;font-size:14px;color:#EDEDEB;transition:opacity 200ms}}
.busy .fld i{{opacity:.5}}
.fail .pw i{{border-color:#E85A47}}
.msg{{margin:0;font-size:12px;color:#E85A47}}
.btns{{display:flex;justify-content:flex-end;gap:8px}}
.ob{{height:40px;padding:0 14px;border:1px solid #3B3936;border-radius:8px;display:flex;align-items:center;font-size:13px;color:#C9C7C2}}
.fb{{appearance:none;border:0;height:40px;min-width:76px;padding:0 16px;border-radius:8px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;overflow:hidden;position:relative;transition:min-width 300ms {INOUT},padding 300ms {INOUT},border-radius 300ms {INOUT},background-color 200ms}}
.fb .lb{{position:relative;z-index:1;display:inline-flex;align-items:center;gap:6px}}
.fb .fillb{{position:absolute;left:0;top:0;bottom:0;width:0;background:rgba(232,90,71,.35)}}
.J2.done .fb{{min-width:40px;padding:0;border-radius:20px;background:#3FB27F;color:#fff}}
.J1.done .fb{{background:#3FB27F;color:#fff}}
.M1.done .fb{{background:#3FB27F;color:#fff}}
'''
    for p in (0, 1):
        css += common_kf(p)
        css += kf(p, 'turnin', 'from{transform:rotate(-120deg)}to{transform:rotate(0)}')
        css += kf(p, 'tick', ''.join(f"{k / 7 * 100:.2f}%,{(k + .55) / 7 * 100:.2f}%{{transform:rotate({k * 360 / 7:.2f}deg)}}" for k in range(7)) + '100%{transform:rotate(360deg)}')
        css += kf(p, 'home', 'from{transform:rotate(200deg)}to{transform:rotate(360deg)}')
        css += kf(p, 'flash', '0%{stroke:#3B3936}30%{stroke:#E85A47}100%{stroke:#3B3936}')
        css += kf(p, 'spin1', 'from{transform:rotate(0)}to{transform:rotate(360deg)}')
        css += kf(p, 'fillto', 'from{width:0}to{width:80%}')
        css += kf(p, 'fillend', 'from{width:80%}to{width:100%}')
        css += kf(p, 'drain', 'from{width:80%}to{width:0}')
        css += kf(p, 'blurswap', 'from{opacity:0;filter:blur(4px)}to{opacity:1;filter:none}')
        css += kf(p, 'grow9', 'from{opacity:0;transform:scale(.9)}to{opacity:1;transform:none}')
        css += f'''
.p{p} .scrim{{animation:fadein{p} calc(300ms * {K}) {EASE} both}}
.p{p}.closing .scrim{{animation:fadeout{p} calc(200ms * {K}) {EASE} both}}
.p{p}.N0.opened .dlg{{animation:grow9{p} calc(300ms * {K}) {SPRING} both}}
.p{p}.N0.closing .dlg{{animation:fadeout{p} calc(200ms * {K}) linear both}}
.p{p}.E1.opened .dlg,.p{p}.H1.opened .dlg{{animation:grow96{p} calc(250ms * {K}) {EASE} both}}
.p{p}.E1.closing .dlg,.p{p}.H1.closing .dlg,.p{p}.J2.closing .dlg{{animation:shrink96{p} calc(200ms * {K}) {EASE} both}}
.p{p}.J1.opened .dlg{{animation:matscale{p} calc(300ms * {K}) {EASE} both}}
.p{p}.J1.closing .dlg{{animation:shrink98{p} calc(200ms * {K}) {EASE} both}}
.p{p}.J2.opened .dlg{{animation:grow96{p} calc(300ms * {K}) {EASE} both}}
.p{p}.M1.opened .dlg{{animation:up{p} calc(500ms * {K}) {DRAWER} both}}
.p{p}.M1.closing .dlg{{animation:down{p} calc(300ms * {K}) {EASE} both}}
.p{p}.busy.J1 .flow,.p{p}.busy.M1 .flow{{animation:flow{p} calc(1000ms * {K}) linear infinite}}
.p{p}.J1 .fb .lb{{animation:blurswap{p} calc(200ms * {K}) {EASE} both}}
.p{p}.busy.J2 .fb .fillb{{animation:fillto{p} calc(1200ms * {K}) {EASE} both}}
.p{p}.done.J2 .fb .fillb{{animation:fillend{p} calc(150ms * {K}) {EASE} both}}
.p{p}.fail.J2 .fb .fillb{{animation:drain{p} calc(200ms * {K}) {EASE} both}}
.p{p}.fail .pw{{animation:shake{p} calc(300ms * {K}) {EASE} both}}
.p{p}.E1 .msg,.p{p}.N0 .msg{{animation:fadein{p} calc(200ms * {K}) {EASE} both}}
.p{p}.J1 .msg,.p{p}.J2 .msg,.p{p}.H1 .msg,.p{p}.M1 .msg{{animation:mat{p} calc(200ms * {K}) {EASE} both}}
.p{p}.H1.opened .mark .dot{{animation:turnin{p} calc(440ms * {K}) {EASE} both}}
.p{p}.H1.busy .mark .dot{{animation:tick{p} calc(2100ms * {K}) {INOUT} infinite}}
.p{p}.H1.done .mark .dot{{animation:home{p} calc(440ms * {K}) {SPRING} both}}
.p{p}.H1.done .mark .ring{{animation:flash{p} calc(440ms * {K}) linear both}}
.p{p}.synced .sync .ic{{animation:spin1{p} calc(1200ms * {K}) linear 1 both}}
.p{p}.synced .sync .done{{animation:mat{p} calc(300ms * {K}) {EASE} both}}
'''
    return css


MARK = ('<svg class="mark" width="44" height="44" viewBox="0 0 44 44" aria-hidden="true">'
        '<circle class="ring" cx="22" cy="22" r="20" fill="#131210" stroke="#3B3936" stroke-width="2"/>'
        + ''.join(f'<circle cx="{22 + 14 * __import__("math").sin(k * 6.2832 / 7):.2f}" cy="{22 - 14 * __import__("math").cos(k * 6.2832 / 7):.2f}" r="1.6" fill="#6E6C68"/>' for k in range(7))
        + '<g class="dot" style="transform-origin:22px 22px"><circle cx="22" cy="8" r="3.4" fill="#E85A47"/></g></svg>')


def build_sign():
    dlg = f'''<sc-if value="{{{{open}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="scrim" aria-label="닫기" onClick="{{{{close}}}}"></button>
<div class="dlg" role="dialog" aria-label="로그인"><div class="ph">SIGN IN<button type="button" class="x" aria-label="닫기" onClick="{{{{close}}}}">×</button><span class="flow"></span></div>
<div class="db">{MARK}
<div class="fld"><span>이메일</span><i>photo@example.com</i></div>
<div class="fld pw"><span>비밀번호</span><i>••••••••</i></div>
<sc-if value="{{{{failed}}}}" hint-placeholder-val="{{{{ false }}}}"><p class="msg">이메일이나 비밀번호가 맞지 않습니다</p></sc-if>
<div class="btns"><span class="ob">계정 만들기</span><button type="button" class="fb" onClick="{{{{submit}}}}"><span class="fillb"></span><sc-for list="{{{{labels}}}}" as="l" hint-placeholder-count="1"><span class="lb">{{{{l.t}}}}</span></sc-for></button></div>
</div></div></sc-if>'''
    screen = f'''<div class="screen {{{{stageCls}}}}" style="--k:{{{{k}}}}"><div class="bg"><div class="th">카메라</div><div class="row"></div><div class="row"></div><div class="row"></div><div class="row"></div></div>
<div class="sync"><span class="ic"></span><span>{{{{syncText}}}}</span>
<sc-if value="{{{{signedOut}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="in" onClick="{{{{show}}}}">로그인</button></sc-if>
<sc-if value="{{{{signedIn}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="done">로그인됨</span></sc-if></div>
{dlg}<div class="tabs"><span>레시피</span><span>세트</span><b>카메라</b><span>사진</span></div></div>'''
    acts = ('<button class="replay" type="button" onClick="{{reopen}}">팝업 다시 열기</button>'
            '<sc-for list="{{results}}" as="r" hint-placeholder-count="2"><button type="button" class="ghost {{r.cls}}" onClick="{{r.pick}}">{{r.t}}</button></sc-for>')
    notes = ('<b>보는 법</b> · 팝업의 <b>로그인</b>을 누르면 1.2초 뒤 고른 결과로 끝난다. 아래 막대의 로그인으로 다시 연다.<br>'
             '<b>모두 지킨 것</b> · 단추 안에서 도는 것 없음, 단추는 글자 폭, [계정 만들기] [로그인] 오른쪽 끝, 틀리면 흔들림 + 빨간 테두리, 움직임 줄이기면 흐림만.')
    body = phone_rail(screen, 'SIGN IN · 2차', '로그인 팝업', acts, notes)
    script = f'''const DATA = {opts_js(SIGN2, 'J1')};{MODES_JS}
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const mode = st.mode || 'J1', tick = st.tick || 0, k = st.k || 1;
    const open = st.open ?? true, phase = st.phase || 'idle', wrong = !!st.wrong;
    const go = (patch) => {{ clearTimeout(this._t); this.setState({{ open: true, phase: 'idle', closing: false, synced: false, ...patch, tick: (this.state && this.state.tick || 0) + 1 }}); }};
    const later = (ms, fn) => {{ clearTimeout(this._t); this._t = setTimeout(fn, ms * (this.state.k || 1)); }};
    const closeNow = (patch) => {{
      this.setState({{ closing: true, tick: (this.state.tick || 0) + 1 }});
      later(300, () => this.setState({{ open: false, closing: false, phase: 'idle', ...patch, tick: (this.state.tick || 0) + 1 }}));
    }};
    const label = phase === 'busy' ? '로그인 중' : phase === 'done' ? (mode === 'J2' ? '✓' : mode === 'E1' || mode === 'N0' ? '로그인' : '✓ 로그인됨') : '로그인';
    return {{
      k, stageCls: ['p' + (tick % 2), mode, phase, open ? 'opened' : '', st.closing ? 'closing' : '', st.synced ? 'synced' : ''].join(' '),
      open, failed: phase === 'fail',
      labels: [{{ t: label }}],
      signedOut: !st.synced, signedIn: !!st.synced,
      syncText: st.synced ? '방금 동기화' : '동기화 안 함',
      spec: DATA.specs[mode],
      modes: modeChips(mode, go), speeds: speedChips(k, go),
      results: [
        {{ t: '결과: 성공', cls: wrong ? '' : 'on', pick: () => this.setState({{ wrong: false }}) }},
        {{ t: '결과: 틀린 비밀번호', cls: wrong ? 'on' : '', pick: () => this.setState({{ wrong: true }}) }},
      ],
      show: () => go({{ synced: false }}), reopen: () => go({{}}),
      close: () => closeNow({{}}),
      submit: () => {{
        if (phase === 'busy' || phase === 'done') return;
        this.setState({{ phase: 'busy', tick: tick + 1 }});
        later(1200, () => {{
          if (this.state.wrong) return this.setState({{ phase: 'fail', tick: (this.state.tick || 0) + 1 }});
          this.setState({{ phase: 'done', tick: (this.state.tick || 0) + 1 }});
          const m = this.state.mode;
          const hold = m === 'E1' || m === 'N0' ? 0 : m === 'J2' ? 600 : 440;
          later(hold, () => closeNow({{ synced: true }}));
        }});
      }},
    }};
  }}
}}'''
    return page('로그인 팝업 2차', 'SIGN IN · LENSES', '로그인 팝업 2차',
                '스킬 기준 새 시안 다섯 개(지금 앱 포함 여섯). 결과(성공·틀린 비밀번호)를 골라 휴대폰 안에서 눌러 본다. 열림·로그인 중·결과·닫힘이 모두 다르다.',
                body, script, LENS_CSS + sign_css(), 1040)


# ================================================================ the rest

REST2 = [
    ('boot', '앱 시작 → 첫 화면', '지금: 다이얼이 다 돌 때까지 기다린 뒤 화면이 통째로 바뀜', [
        ('E', '바로 넘김', '준비되면 다이얼을 기다리지 않고, 다이얼이 200ms 에 흐려지며 첫 화면이 같은 시간에 나타난다(움직임 없음)'),
        ('J', '흐림 교차', '다이얼이 96% 로 줄며 흐려지고, 첫 화면이 흐림에서 또렷해진다 300ms'),
        ('H', '다이얼이 탭으로', '다이얼이 작아지며 아래 탭 막대의 카메라 자리로 날아가 앉고, 화면이 그 뒤에 나타난다 440ms'),
    ]),
    ('slots', '읽기 끝 → 슬롯 카드', '지금: 읽는 다이얼이 사라지면 카드가 한 번에', [
        ('E', '함께', '일곱 카드가 200ms 에 함께 나타난다(같은 순간의 같은 무리)'),
        ('J', '물결', '흐림에서 4px 떠오르며, 간격이 줄어드는 물결(0·30·55·75·90·100·110)'),
        ('H', '번호 굴러 듦', '카드 자리는 그대로, 번호가 계수기처럼 굴러 들어가 멈추고 내용이 따라 나타난다'),
    ]),
    ('thumb', '사진 칸', '지금: 빈 칸에 사진이 툭', [
        ('E', '그대로', '스크롤하며 계속 보는 곳. 움직이지 않는다(빈도 관문)'),
        ('J', '첫 불러오기만 흐림', '처음 불러올 때만 흐림 6px→0 과 투명이 200ms. 다시 본 사진은 바로'),
        ('H', '현상', '처음 한 번, 사진이 어둡고 바랜 색에서 제 색으로 현상되듯 600ms'),
    ]),
    ('empty', '빈 상태', '지금: 멈춤', [
        ('E', '그대로', '읽을 글. 움직이지 않는다'),
        ('J', '한 번 또렷하게', '처음 보일 때 아이콘·글·단추가 흐림에서 또렷해지며 30ms 씩 이어진다'),
        ('H', '아이콘이 그려짐', '처음 한 번 아이콘 선이 그려지고(400ms), 다 그려지면 글과 단추가 나타난다'),
    ]),
    ('fail', '연결 실패 카드', '지금: 다이얼과 카드가 200ms 에 서로 바뀜', [
        ('E', '제자리 바뀜', '다이얼이 흐려지는 같은 자리에 카드가 200ms 에 나타난다. 흔들림 없음'),
        ('J', '커지며 한 번 흔들림', '카드가 96% 에서 흐림과 함께 커지고(300ms), 바로 한 번 짧게 흔들린다(로그인 실패와 같은 말)'),
        ('H', '점이 빨개져 모임', '다이얼의 점이 하나씩 빨개진 뒤 가운데로 모여 카드가 된다 600ms'),
    ]),
    ('strip', '레시피 사진 띠', '지금: 한 번에', [
        ('E', '함께', '띠 전체가 200ms 에 나타난다'),
        ('J', '물결', '사진이 왼쪽부터 흐림에서 8px 오며, 줄어드는 간격'),
        ('H', '필름 감김', '구멍 난 필름이 왼쪽에서 감겨 들어오며 사진이 칸에 맞춰 멈춘다(ease-in-out 440ms)'),
    ]),
]

PHOTOS = ['#6B7F8E', '#A88A5E', '#4E6B57', '#8E5E56', '#C9B48A', '#58627A', '#7A8B6C', '#9E7468', '#5D5A55']


def rest_css():
    css = '''
.tiles{display:grid;grid-template-columns:1fr 1fr;gap:20px}
.tile{border:1px solid #2F2D2B;border-radius:14px;background:#141311;overflow:hidden}
.tile > .h{height:34px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-weight:700;font-size:13px}
.tile > .h span{font-weight:500;font-size:11.5px;color:#5C5954}
.three{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;padding:12px}
.opt{display:flex;flex-direction:column;gap:6px}
.opt > b{font-size:12.5px;color:#EDEDEB}
.mini{position:relative;height:200px;border:1px solid #2A2826;border-radius:12px;background:#131210;overflow:hidden}
.opt p{margin:0;font-size:12px;line-height:18px;color:#9C9A96}
.m-row{height:22px;margin:8px 10px 0;border:1px solid #2F2D2B;border-radius:6px;background:#1A1917}
.m-head{height:12px;width:50%;margin:12px 10px 2px;border-radius:3px;background:#2F2D2B}
.m-dial{position:absolute;left:50%;top:50%;width:60px;height:60px;margin:-30px;border-radius:50%;border:2px solid #3B3936;box-sizing:border-box}
.m-dial i{position:absolute;left:50%;top:50%;width:6px;height:6px;margin:-3px;border-radius:50%;background:#5E5C59}
.m-tab{position:absolute;left:0;right:0;bottom:0;height:26px;border-top:1px solid #262523;background:#131210}
.m-tab i{position:absolute;bottom:6px;width:14px;height:14px;border-radius:50%;border:2px solid #3B3936;left:58%}
.m-card{height:20px;margin:6px 10px 0;border:1px solid #2F2D2B;border-radius:6px;background:#1A1917;display:flex;align-items:center;padding-left:6px;font:700 12px 'Barlow Condensed',sans-serif;color:#9C9A96;overflow:hidden}
.m-card span{display:inline-block}
.m-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:4px;padding:10px}
.m-ph{aspect-ratio:1;border-radius:4px;background:#1A1917;position:relative;overflow:hidden}
.m-ph i{position:absolute;inset:0}
.m-empty{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px}
.m-ic{display:block}
.m-tx{width:110px;height:9px;border-radius:4px;background:#3B3936}
.m-bt{width:90px;height:26px;border-radius:7px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2)}
.m-fail{position:absolute;left:12px;right:12px;top:52px;border:1px solid #3B3936;border-radius:10px;background:#1A1917;padding:12px;display:flex;flex-direction:column;gap:8px}
.m-fail b{font-size:12px;color:#EDEDEB}.m-fail span{height:7px;border-radius:3px;background:#3B3936;width:80%}
.m-fail .bt{align-self:flex-end;width:70px;height:22px;border-radius:6px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2)}
.m-strip{position:absolute;left:0;right:0;top:66px;height:70px;background:#0B0A09;border-top:6px dotted #2F2D2B;border-bottom:6px dotted #2F2D2B;display:flex;gap:4px;padding:4px 8px;box-sizing:border-box;overflow:hidden}
.m-strip i{flex:none;width:44px;height:100%;border-radius:3px}
.m-plain{position:absolute;left:0;right:0;top:72px;display:flex;gap:4px;padding:0 8px}
.m-plain i{flex:none;width:44px;height:58px;border-radius:4px}
'''
    for k, c in enumerate(PHOTOS):
        css += f'.m-ph:nth-child({k + 1}) i,.m-strip i:nth-child({k + 1}),.m-plain i:nth-child({k + 1}){{background:{c}}}\n'
    for k in range(7):
        css += f'.m-dial i:nth-child({k + 1}){{transform:rotate({k * 360 / 7:.2f}deg) translateY(-24px)}}\n'
    for p in (0, 1):
        css += common_kf(p)
        css += kf(p, 'cutin', '0%,99%{opacity:0}100%{opacity:1}')
        css += kf(p, 'cutout', '0%,99%{opacity:1}100%{opacity:0}')
        css += kf(p, 'dialaway', 'from{opacity:1;transform:none;filter:none}to{opacity:0;transform:scale(.96);filter:blur(4px)}')
        css += kf(p, 'dialfly', 'from{transform:none;opacity:1}to{transform:translate(17px,64px) scale(.22);opacity:.9}')
        css += kf(p, 'rollin', 'from{transform:translateY(100%)}to{transform:none}')
        css += kf(p, 'develop', 'from{filter:brightness(.35) sepia(.8) saturate(.4)}to{filter:none}')
        css += kf(p, 'matblur6', 'from{opacity:0;filter:blur(6px)}to{opacity:1;filter:none}')
        css += kf(p, 'draw', 'from{stroke-dashoffset:120}to{stroke-dashoffset:0}')
        css += kf(p, 'redden', 'from{background:#5E5C59}to{background:#E85A47}')
        css += kf(p, 'gather', 'from{transform:none}to{transform:translate(0,0) scale(.2);opacity:0}')
        css += kf(p, 'windin', 'from{transform:translateX(-110%)}to{transform:none}')
        css += kf(p, 'wipex', 'from{opacity:0;transform:translateX(-8px);filter:blur(4px)}to{opacity:1;transform:none;filter:none}')
        s = f'.p{p}'
        css += f'''
{s} .boot.E .m-dial{{animation:fadeout{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(500ms * {K})}}
{s} .boot.E .scr{{animation:fadein{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(500ms * {K})}}
{s} .boot.J .m-dial{{animation:dialaway{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(500ms * {K})}}
{s} .boot.J .scr{{animation:matscale{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(560ms * {K})}}
{s} .boot.H .m-dial{{animation:dialfly{p} calc(440ms * {K}) {INOUT} both;animation-delay:calc(500ms * {K})}}
{s} .boot.H .scr{{animation:fadein{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(800ms * {K})}}
{s} .slots.E .m-card{{animation:fadein{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(400ms * {K})}}
{s} .slots.H .m-card span{{animation:rollin{p} calc(300ms * {K}) {INOUT} both;animation-delay:calc((400ms + var(--i) * 35ms) * {K})}}
{s} .thumb.J .m-ph i{{animation:matblur6{p} calc(200ms * {K}) {EASE} both;animation-delay:calc((300ms + var(--i) * 70ms) * {K})}}
{s} .thumb.E .m-ph i{{animation:cutin{p} calc((300ms + var(--i) * 70ms) * {K}) linear both}}
{s} .thumb.H .m-ph i{{animation:cutin{p} calc((300ms + var(--i) * 70ms) * {K}) linear both,develop{p} calc(600ms * {K}) {EASE} both;animation-delay:0s,calc((300ms + var(--i) * 70ms) * {K})}}
{s} .empty.H .m-ic path{{stroke-dasharray:120;animation:draw{p} calc(400ms * {K}) {EASE} both;animation-delay:calc(200ms * {K})}}
{s} .empty.H .m-tx,{s} .empty.H .m-bt{{animation:fadein{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(600ms * {K})}}
{s} .fail.E .m-dial{{animation:fadeout{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(700ms * {K})}}
{s} .fail.E .m-fail{{animation:fadein{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(700ms * {K})}}
{s} .fail.J .m-dial{{animation:fadeout{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(700ms * {K})}}
{s} .fail.J .m-fail{{animation:matscale{p} calc(300ms * {K}) {EASE} both,shake{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(700ms * {K}),calc(1000ms * {K})}}
{s} .fail.H .m-dial{{animation:gather{p} calc(300ms * {K}) {INOUT} both;animation-delay:calc(1000ms * {K})}}
{s} .fail.H .m-fail{{animation:grow96{p} calc(300ms * {K}) {EASE} both;animation-delay:calc(1150ms * {K})}}
{s} .strip.E .m-plain i{{animation:fadein{p} calc(200ms * {K}) {EASE} both;animation-delay:calc(400ms * {K})}}
{s} .strip.H .m-strip{{animation:windin{p} calc(440ms * {K}) {INOUT} both;animation-delay:calc(400ms * {K})}}
'''
        for i in range(7):
            css += f'{s} .fail.H .m-dial i:nth-child({i + 1}){{animation:redden{p} calc(120ms * {K}) linear both;animation-delay:calc({200 + i * 100}ms * {K})}}\n'
            css += f'{s} .slots.J .m-card:nth-child({i + 1}){{animation:mat{p} calc(300ms * {K}) {EASE} both;animation-delay:calc({400 + NONUNI[i]}ms * {K})}}\n'
            css += f'{s} .strip.J .m-plain i:nth-child({i + 1}){{animation:wipex{p} calc(300ms * {K}) {EASE} both;animation-delay:calc({400 + NONUNI[i]}ms * {K})}}\n'
        for i in range(3):
            css += f'{s} .empty.J .m-empty > *:nth-child({i + 1}){{animation:mat{p} calc(300ms * {K}) {EASE} both;animation-delay:calc({200 + i * 30}ms * {K})}}\n'
    return css


ICON = ('<svg class="m-ic" width="34" height="34" viewBox="0 0 34 34" aria-hidden="true"><path d="M5 11h6l3-4h6l3 4h6v16H5z M17 14a5 5 0 1 0 0.01 0" '
        'fill="none" stroke="#9C9A96" stroke-width="2" stroke-linejoin="round"/></svg>')


def rest_mini(kind):
    if kind == 'boot':
        rows = ''.join('<div class="m-row"></div>' for _ in range(5))
        dial = '<div class="m-dial">' + '<i></i>' * 7 + '</div>'
        return f'<div class="scr" style="position:absolute;inset:0"><div class="m-head"></div>{rows}<div class="m-tab"><i></i></div></div>{dial}'
    if kind == 'slots':
        return ''.join(f'<div class="m-card" style="--i:{i}"><span>C{i + 1}</span></div>' for i in range(7))
    if kind == 'thumb':
        return '<div class="m-grid">' + ''.join(f'<div class="m-ph"><i style="--i:{i}"></i></div>' for i in range(9)) + '</div>'
    if kind == 'empty':
        return f'<div class="m-empty">{ICON}<i class="m-tx"></i><i class="m-bt"></i></div>'
    if kind == 'fail':
        return '<div class="m-dial">' + '<i></i>' * 7 + '</div><div class="m-fail"><b>연결 실패</b><span></span><span style="width:55%"></span><i class="bt"></i></div>'
    return ('<div class="m-plain">' + ''.join('<i></i>' for _ in range(7)) + '</div>')


def build_rest():
    tiles = ''
    for kind, title, now, opts in REST2:
        cells = ''
        for lens, name, desc in opts:
            inner = rest_mini(kind)
            if kind == 'strip' and lens == 'H':
                inner = '<div class="m-strip">' + ''.join('<i></i>' for _ in range(7)) + '</div>'
            if kind == 'fail' and lens != 'H':
                inner = inner  # same markup
            cells += f'''<div class="opt">{lens_tag(lens)}<b>{name}</b><div class="mini"><div class="{kind} {lens}" style="position:absolute;inset:0">{inner}</div></div><p>{desc}</p></div>'''
        tiles += f'<div class="tile"><div class="h">{title}<span>{now}</span></div><div class="three">{cells}</div></div>'
    body = f'''<div class="acts" style="margin-bottom:18px"><button class="replay" type="button" onClick="{{{{replay}}}}">모두 다시 재생</button>{SPEEDS}</div>
<div class="tiles {{{{stageCls}}}}" style="--k:{{{{k}}}}">{tiles}</div>
<div class="notes" style="margin-top:16px"><b>고르는 법</b> · 곳마다 EMIL·JAKUB·JHEY 중 하나. EMIL 은 거의 움직이지 않는 안, JAKUB 은 흐림을 쓰는 은은한 안, JHEY 는 비유를 살린 놀이 안이다.
사진 칸은 스크롤하며 계속 보는 곳이라 JHEY 안은 처음 불러올 때 한 번만이다. 1차 A/B 는 ⓪-1 페이지에 남겨 둔다.</div>'''
    script = MODES_JS.replace('DATA.', '({modes:[]}).') + '''
class Component extends DCLogic {
  renderVals() {
    const st = this.state || {};
    const tick = st.tick || 0, k = st.k || 1;
    const go = (patch) => this.setState({ ...patch, tick: tick + 1 });
    return {
      k, stageCls: 'p' + (tick % 2),
      spec: { title: '여섯 곳 × 세 관점' },
      speeds: speedChips(k, go),
      replay: () => go({}),
    };
  }
}'''
    return page('나머지 빈 곳 2차', 'MOTION GAPS · LENSES', '나머지 빈 곳 2차',
                '1차에서 고른 B 를 스킬 기준으로 다시 나눴다. 곳마다 <b>EMIL · JAKUB · JHEY</b> 세 안을 나란히 재생한다.',
                body, script, LENS_CSS + rest_css(), 1240)


BOARDS = {
    'MotionAudit.dc.html': build_audit,
    'WaitLens.dc.html': build_wait,
    'SignInLens.dc.html': build_sign,
    'RestLens.dc.html': build_rest,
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
