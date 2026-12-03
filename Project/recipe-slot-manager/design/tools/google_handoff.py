"""Builds GoogleHandoff.dc.html: the Google sign-in trip and the sign-out
icon, on a Mac window and a phone side by side.

One flow plays in both devices at once:
  sign-in window -> Google (Mac: system sign-in sheet, phone: system
  account picker) -> back, checking -> signed in -> camera bar icons ->
  sign out.
Two choices:
  G1-G4  how the sign-in window shows the trip to Google and back
  O1-O3  where sign-out sits in the camera bar
Only token values: 200 / 300 / 440 ms, one ease curve, app colours.
Usage:
    python3 tools/google_handoff.py <canvas dir>
"""
import json
import os
import re
import sys

EASE = 'cubic-bezier(.22,1,.36,1)'
RUN = 1320  # AppMotion.slide * 3, one run of the G1 dots

MODES_G = [
    ('G1', '두 고리와 점(이전 앱)', {
        'what': '창 안에 앱 고리와 Google 고리, 그 사이 점 다섯. Google 에 가 있는 동안 빨간 점이 Google 쪽으로 계속 흐르고, 돌아오면 앱 쪽으로 흐른다. 로그인되면 점과 앱 고리가 초록',
        'good': '가고 오는 방향이 보인다',
        'bad': '점이 쉬지 않고 돈다(1.3초 반복). 창의 뷰파인더 모서리와 따로 노는 새 부품이다'}),
    ('G2', '초점 틀이 옮겨 감', {
        'what': '앱 카드와 Google 카드 두 장. 뷰파인더 모서리 틀이 Google 카드로 옮겨 가 기다리는 동안 숨 쉬듯 움찔거리고, 돌아오면 앱 카드로 와서 한 번 맞물린다. 로그인되면 틀이 초록',
        'good': '로그인 창 V1 의 모서리 말(초점 찾기·맞춤)을 그대로 쓴다. 지금 어디에 가 있는지 한눈에 보인다',
        'bad': '카드 두 장만큼 창이 조금 높아진다(약 16px)'}),
    ('G3', '창 모서리만', {
        'what': '새 부품 없이 창의 네 모서리가 초점을 찾듯 안팎으로 움직이고, 가운데에 "Google 창" 아이콘과 두 줄. 돌아오면 모서리가 맞물리고, 로그인되면 초록',
        'good': '가장 조용하다. 비밀번호 로그인(초점 찾기 → 맞춤)과 같은 움직임이라 배울 것이 없다',
        'bad': '"Google 로 갔다가 돌아온다"는 길은 글로만 보인다'}),
    ('G4', '마크가 다녀옴', {
        'what': '앱 마크 하나가 오른쪽 Google 자리로 미끄러져 가서 G 로 바뀌고, 돌아올 때 다시 왼쪽으로 와서 체크로 바뀐다. 길에는 흐린 점선',
        'good': '"다녀온다"가 가장 분명하다. 움직임이 한 번씩만 일어나 반복이 없다',
        'bad': '기다리는 동안 화면이 멈춰 있어 오래 걸리면 멈춘 것처럼 보일 수 있다'}),
    ('G5', 'Google 마크 초점 맞춤', {
        'what': '가운데 Google 마크 하나와 그것을 감싼 뷰파인더 모서리 틀. Google 에 가 있는 동안 마크가 흐리고 틀이 초점을 찾듯 움찔거린다. 돌아오면 조금 또렷해지고, 로그인되는 순간 또렷하게 맞으며 틀이 한 번 맞물리고 초록이 된다',
        'good': 'G2 의 초점 틀 말을 쓰면서 부품이 마크 하나뿐이라 가장 단순하다. "초점이 잡힘 = 로그인됨"이 카메라 앱 결과 맞는다',
        'bad': '앱에서 Google 로 "다녀온다"는 방향은 보이지 않고 글로만 알린다. 흐림(blur)은 맥·휴대폰에서 그리는 값이 든다(작은 마크 하나라 부담은 적음)'}),
]
MODES_O = [
    ('O1', '로그아웃 아이콘(이전 앱)', {
        'what': '카메라 막대의 동기화 아이콘 옆에 로그아웃 아이콘. 누르면 확인 창. 아이콘 위에 올리면 "로그아웃 · 이메일"',
        'good': '한 번에 찾는다',
        'bad': '자주 누르는 동기화 바로 옆이라 잘못 누르기 쉽다(확인 창이 막아 줌). 휴대폰 막대에서 한 칸을 늘 차지한다'}),
    ('O2', '계정 아이콘 → 메뉴', {
        'what': '동기화 옆에 계정 아이콘. 누르면 메뉴 맨 위에 로그인한 이메일, 그 아래 "로그아웃". 고르면 확인 창',
        'good': '많은 앱이 쓰는 자리라 찾기 쉽고, 누구로 로그인했는지 보인다. 계정 일(나중에 계정 지우기 등)이 생겨도 같은 메뉴에 붙인다',
        'bad': '로그아웃까지 한 번 더 누른다'}),
    ('O3', '동기화 메뉴 안(PR #58)', {
        'what': '아이콘을 더하지 않고 동기화 아이콘 메뉴 맨 아래 "로그아웃". 확인 창은 같다',
        'good': '막대가 가장 짧다',
        'bad': '로그아웃이 동기화 메뉴 안에 숨어 찾기 어렵다(앞서 아이콘으로 바꿔 달라고 한 이유)'}),
]
SPEC = {k: dict(v, title=t) for modes in (MODES_G, MODES_O) for k, t, v in modes}

# Phosphor google-logo (e292), the same glyph the app draws from its icon font.
GOOGLE = 'M224.0 128.0Q224.0 128.0 224.0 128.0Q224.0 128.0 224.0 128.0Q224.0 148.0 216.5 165.25Q209.0 182.75 195.87 195.87Q182.75 209.0 165.25 216.5Q148.0 224.0 128.0 224.0Q108.0 224.0 90.75 216.5Q73.25 209.0 60.12 195.87Q47.0 182.75 39.5 165.25Q32.0 148.0 32.0 128.0Q32.0 108.0 39.5 90.75Q47.0 73.25 60.12 60.12Q73.25 47.0 90.75 39.5Q108.0 32.0 128.0 32.0Q139.25 32.0 149.5 34.5Q160.0 37.0 169.5 41.5Q179.0 46.0 187.0 52.25Q195.25 58.75 202.0 66.75V67.0Q203.0 68.0 203.5 69.37Q204.0 70.75 204.0 72.25Q204.0 75.5 201.75 77.87Q199.5 80.25 196.0 80.25Q194.25 80.25 192.5 79.37Q190.75 78.5 189.75 77.0Q178.75 63.75 162.62 55.87Q146.5 48.0 128.0 48.0Q111.5 48.0 96.75 54.25Q82.25 60.5 71.37 71.37Q60.5 82.25 54.25 96.75Q48.0 111.5 48.0 128.0Q48.0 144.5 54.25 159.25Q60.5 173.75 71.37 184.62Q82.25 195.5 96.75 201.75Q111.5 208.0 128.0 208.0Q143.5 208.0 157.25 202.5Q171.0 197.0 181.75 187.25Q192.5 177.5 199.25 164.5Q206.0 151.5 207.5 136.25V136.0H128.0Q124.75 136.0 122.37 133.62Q120.0 131.25 120.0 128.0Q120.0 124.75 122.37 122.37Q124.75 120.0 128.0 120.0H216.0Q219.25 120.0 221.62 122.37Q224.0 124.75 224.0 128.0Z'


def gmark(size=20):
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 256 256" aria-hidden="true">'
            f'<path fill="currentColor" d="{GOOGLE}"/></svg>')


ICON = {
    'aperture': '<circle cx="128" cy="128" r="96"/><path d="m128 32 32 56M224 128h-64M176 211l-32-56M80 211l32-56M32 128h64M80 45l32 56"/>',
    'signout': '<path d="M112 40H48a8 8 0 0 0-8 8v160a8 8 0 0 0 8 8h64M176 88l40 40-40 40M104 128h112"/>',
    'signin': '<path d="M144 40h64a8 8 0 0 1 8 8v160a8 8 0 0 1-8 8h-64M88 88l40 40-40 40M24 128h104"/>',
    'user': '<circle cx="128" cy="128" r="96"/><circle cx="128" cy="112" r="32"/><path d="M68 198a72 72 0 0 1 120 0"/>',
    'out': '<path d="M216 104V40h-64M144 112l72-72M184 144v64a8 8 0 0 1-8 8H48a8 8 0 0 1-8-8V80a8 8 0 0 1 8-8h64"/>',
    'cloud': '<path d="M80 200h104a56 56 0 1 0-14-110A72 72 0 1 0 80 200Z"/><path d="m100 148 20 20 40-40"/>',
    'check': '<path d="m40 144 56 56 120-136"/>',
    'x': '<path d="M200 56 56 200M200 200 56 56"/>',
    'plug': '<path d="m64 192-32 32M192 64l32-32M100 156l-28 28a24 24 0 0 0 34 0l22-22M156 100l28-28a24 24 0 0 0 0 34l-22 22M84 116l56 56M116 84l56 56"/>',
    'sync': '<path d="M176 104h48V56M80 152H32v48M200 104a80 80 0 0 0-140-40M56 152a80 80 0 0 0 140 40"/>',
    'pin': '<path d="M128 232s72-64 72-128a72 72 0 0 0-144 0c0 64 72 128 72 128Z"/><circle cx="128" cy="104" r="24"/>',
}


def icon(name, size=20):
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 256 256" aria-hidden="true" fill="none" '
            f'stroke="currentColor" stroke-width="16" stroke-linecap="round" stroke-linejoin="round">{ICON[name]}</svg>')


def chips(key):
    return (f'<div class="chips"><sc-for list="{{{{modes{key}}}}}" as="o" hint-placeholder-count="3">'
            '<button type="button" class="chip {{o.cls}}" onClick="{{o.pick}}"><i>{{o.k}}</i>{{o.t}}</button></sc-for></div>')


def spec(key):
    return (f'<dl class="spec"><dd class="what">{{{{spec{key}.what}}}}</dd><dt>좋은 점</dt><dd>{{{{spec{key}.good}}}}</dd>'
            f'<dt>아쉬운 점</dt><dd>{{{{spec{key}.bad}}}}</dd></dl>')


def corners():
    return '<i class="c tl"></i><i class="c tr"></i><i class="c bl"></i><i class="c br"></i>'


def words():
    return '<div class="hw"><b>{{hTitle}}</b><span>{{hNote}}</span></div>'


def handoff():
    """The linking view inside the sign-in window, one block per option."""
    dots = ''.join(f'<i class="dot" style="--i:{i};--j:{4 - i}"></i>' for i in range(5))
    g1 = (f'<div class="g1"><span class="ring app">{{{{appIconA}}}}</span>'
          f'<span class="trail">{dots}</span><span class="ring gg"><span class="gm">{gmark(20)}</span></span></div>')
    g2 = ('<div class="g2"><span class="card app">' + icon('aperture', 22) + '<small>앱</small></span>'
          '<span class="card gg"><span class="gm">' + gmark(22) + '</span><small>Google</small></span>'
          '<span class="frame">' + corners() + '</span></div>')
    g3 = '<div class="g3">' + icon('out', 28) + '</div>'
    g4 = ('<div class="g4"><span class="track"></span><span class="home"></span>'
          '<span class="mover"><span class="m-app">' + icon('aperture', 20) + '</span>'
          '<span class="m-g gm">' + gmark(20) + '</span><span class="m-ok">' + icon('check', 20) + '</span></span></div>')
    g5 = ('<div class="g5"><span class="frame">' + corners() + '</span>'
          '<span class="gm g5m">' + gmark(36) + '</span></div>')
    app_icons = {'aperture': icon('aperture', 20), 'check': icon('check', 20)}
    g1 = g1.replace('{{appIconA}}', '<span class="ai-a">' + app_icons['aperture'] + '</span><span class="ai-c">' + app_icons['check'] + '</span>')
    return (f'<div class="ho {{{{hoCls}}}}">'
            f'<sc-if value="{{{{isG1}}}}" hint-placeholder-val="{{{{ true }}}}">{g1}</sc-if>'
            f'<sc-if value="{{{{isG2}}}}" hint-placeholder-val="{{{{ false }}}}">{g2}</sc-if>'
            f'<sc-if value="{{{{isG3}}}}" hint-placeholder-val="{{{{ false }}}}">{g3}</sc-if>'
            f'<sc-if value="{{{{isG4}}}}" hint-placeholder-val="{{{{ false }}}}">{g4}</sc-if>'
            f'<sc-if value="{{{{isG5}}}}" hint-placeholder-val="{{{{ false }}}}">{g5}</sc-if>'
            f'{words()}</div>')


def sign_in_window():
    form = ('<div class="vfl"><span>ACCOUNT</span><span>READY</span></div>'
            '<button type="button" class="gbtn" onClick="{{google}}"><span class="gm">' + gmark(20) + '</span>Google 로 계속</button>'
            '<div class="or"><i></i>또는 이메일<i></i></div>'
            '<label>이메일</label><div class="inp">photo@example.com</div>'
            '<label>비밀번호</label><div class="inp">••••••••</div>')
    linking = (f'<div class="vfl"><span>GOOGLE ACCOUNT</span><span class="ro {{{{roCls}}}}">{{{{readout}}}}</span></div>'
               f'<sc-if value="{{{{stepTick0}}}}" hint-placeholder-val="{{{{ true }}}}">{handoff()}</sc-if>'
               f'<sc-if value="{{{{stepTick1}}}}" hint-placeholder-val="{{{{ false }}}}">{handoff()}</sc-if>')
    return f'''<div class="dim"></div>
<div class="vf {{{{vfCls}}}}">
  <div class="vfh"><b>SIGN IN</b><span class="led"></span>{icon('x', 16)}</div>
  <div class="vfb">{corners()}
    <sc-if value="{{{{isForm}}}}" hint-placeholder-val="{{{{ false }}}}">{form}</sc-if>
    <sc-if value="{{{{linking}}}}" hint-placeholder-val="{{{{ true }}}}">{linking}</sc-if>
  </div>
  <div class="vff">
    <sc-if value="{{{{isForm}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="link">비밀번호를 잊었을 때</span><span class="sp"></span><button type="button" class="btn">계정 만들기</button><button type="button" class="btn pri">로그인</button></sc-if>
    <sc-if value="{{{{linking}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="btn {{{{cancelCls}}}}" onClick="{{{{cancel}}}}">취소</button><span class="sp"></span><button type="button" class="btn pri off">{{{{busyLabel}}}}</button></sc-if>
  </div>
</div>'''


def bar(phone):
    tip = '' if phone else ' data-tip="로그아웃 · photo@example.com"'
    return f'''<div class="cbar"><span class="mk"></span><span class="dt"></span><span class="cs">카메라 없음</span><span class="sp"></span>
  <sc-if value="{{{{signedIn}}}}" hint-placeholder-val="{{{{ true }}}}">
    <button type="button" class="ib" aria-label="동기화" onClick="{{{{openSync}}}}">{icon('cloud', 20)}</button>
    <sc-if value="{{{{isO1}}}}" hint-placeholder-val="{{{{ true }}}}"><button type="button" class="ib muted tip" aria-label="로그아웃"{tip} onClick="{{{{askOut}}}}">{icon('signout', 20)}</button></sc-if>
    <sc-if value="{{{{isO2}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="ib muted" aria-label="계정" onClick="{{{{openAcct}}}}">{icon('user', 20)}</button></sc-if>
  </sc-if>
  <sc-if value="{{{{signedOut}}}}" hint-placeholder-val="{{{{ false }}}}"><button type="button" class="ib muted" aria-label="로그인" onClick="{{{{reopen}}}}">{icon('signin', 20)}</button></sc-if>
  <button type="button" class="conn">{icon('plug', 16)}{'' if phone else '연결'}</button>
</div>'''


def menus():
    sync_items = (f'<button type="button">{icon("sync", 18)}지금 동기화</button>'
                  f'<button type="button">{icon("pin", 18)}위치 기록<span class="on-t">켬</span></button>')
    out_item = f'<button type="button" onClick="{{{{askOut}}}}">{icon("signout", 18)}로그아웃</button>'
    return f'''<sc-if value="{{{{syncMenu}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="scrim" onClick="{{{{closeMenu}}}}"></div><div class="menu">{sync_items}<sc-if value="{{{{isO3}}}}" hint-placeholder-val="{{{{ false }}}}"><hr>{out_item}</sc-if></div></sc-if>
<sc-if value="{{{{acctMenu}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="scrim" onClick="{{{{closeMenu}}}}"></div><div class="menu"><div class="who"><span class="gm">{gmark(20)}</span><span><b>photo@example.com</b><small>Google 로 로그인함</small></span></div><hr>{out_item}</div></sc-if>
<sc-if value="{{{{confirmOut}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="dim"></div><div class="dlg"><b>로그아웃</b><p>이 기기의 레시피와 사진 색인은 그대로 남습니다.</p><div class="dlf"><span class="sp"></span><button type="button" class="btn" onClick="{{{{closeMenu}}}}">취소</button><button type="button" class="btn pri" onClick="{{{{signOut}}}}">로그아웃</button></div></div></sc-if>'''


def mac_sheet():
    return f'''<sc-if value="{{{{macSheet}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="sheet">
  <div class="shh"><i></i><i></i><i></i><span>accounts.google.com</span></div>
  <sc-if value="{{{{macAsk}}}}" hint-placeholder-val="{{{{ true }}}}"><div class="ask"><b>"Recipe Slot Manager" 에서 로그인하려고 "supabase.co" 를 사용하려 합니다</b><p>macOS 가 띄우는 확인</p>
    <div class="dlf"><span class="sp"></span><button type="button" class="sbtn" onClick="{{{{cancel}}}}">취소</button><button type="button" class="sbtn pri" onClick="{{{{allow}}}}">계속</button></div></div></sc-if>
  <sc-if value="{{{{macPick}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="pick"><span class="gm big">{gmark(32)}</span><b>계정 선택</b>
    <button type="button" class="acc" onClick="{{{{choose}}}}"><span class="av">P</span><span><b>Photo</b><small>photo@example.com</small></span></button>
    <button type="button" class="acc"><span class="av o">+</span><span><b>다른 계정 사용</b></span></button>
    <button type="button" class="sl" onClick="{{{{cancel}}}}">취소</button></div></sc-if>
</div></sc-if>'''


def phone_sheet():
    return f'''<sc-if value="{{{{phoneSheet}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="psc"></div><div class="psheet">
  <span class="grab"></span><div class="pt"><span class="gm">{gmark(20)}</span><b>계정 선택</b></div><small class="pn">Recipe Slot Manager 로 계속</small>
  <button type="button" class="acc" onClick="{{{{choose}}}}"><span class="av">P</span><span><b>Photo</b><small>photo@example.com</small></span></button>
  <button type="button" class="acc"><span class="av o">+</span><span><b>다른 계정 추가</b></span></button>
  <button type="button" class="sl" onClick="{{{{cancel}}}}">취소</button>
</div></sc-if>'''


def device(phone):
    cam = '<div class="slots">' + ''.join('<i></i>' for _ in range(3 if phone else 7)) + '</div>'
    head = '' if phone else '<div class="chrome"><i></i><i></i><i></i></div>'
    nav = '<div class="nav"><span class="on">카메라</span><span>레시피</span><span>세트</span><span>사진</span></div>'
    return f'''<div class="{'phone' if phone else 'win'}">{head}{bar(phone)}
  <div class="ttl"><h2>카메라</h2></div>
  <div class="stage">{cam}
    <sc-if value="{{{{showWindow}}}}" hint-placeholder-val="{{{{ true }}}}">{sign_in_window()}</sc-if>
    {menus()}
    {'' if phone else mac_sheet()}
    {phone_sheet() if phone else ''}
  </div>{nav}</div>'''


def build():
    data = json.dumps({
        'modesG': [{'k': k, 't': t} for k, t, _ in MODES_G],
        'modesO': [{'k': k, 't': t} for k, t, _ in MODES_O],
        'spec': SPEC,
    }, ensure_ascii=False)

    css = f'''
body{{margin:0;background:#0E0D0C;word-break:keep-all;overflow-wrap:break-word;-webkit-font-smoothing:antialiased}}
.page{{max-width:1920px;margin:0 auto;padding:36px 40px 48px;box-sizing:border-box;color:#EDEDEB;font-family:-apple-system,'Noto Sans KR',sans-serif}}
.top{{display:flex;align-items:flex-end;justify-content:space-between;gap:24px;flex-wrap:wrap;margin-bottom:16px}}
.eyebrow{{font-family:'Barlow Condensed',sans-serif;font-size:13px;letter-spacing:.24em;color:#E85A47;font-weight:600}}
.title{{font-family:'Barlow Condensed',sans-serif;font-size:52px;line-height:1;font-weight:700;margin:6px 0 0}}
.title small{{font-size:.42em;color:#9C9A96;font-weight:500;margin-left:14px}}
.lede{{max-width:640px;font-size:14px;line-height:22px;color:#9C9A96;margin:0}}
.lede b{{color:#EDEDEB;font-weight:600}}
.ctl{{display:flex;gap:8px;margin-bottom:14px;flex-wrap:wrap;align-items:center}}
.scene{{appearance:none;height:40px;padding:0 16px;border-radius:10px;border:1px solid #2F2D2B;background:#131210;color:#C9C7C2;font:600 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.scene.on{{background:#EDEDEB;color:#131210;border-color:#EDEDEB}}
.ctl .gap{{width:16px}}
.state{{font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.12em;color:#8A8781;margin-left:8px}}
.layout{{display:grid;grid-template-columns:minmax(0,1040px) 390px minmax(300px,1fr);gap:28px;align-items:start}}
.cap{{font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.16em;color:#8A8781;margin:0 0 8px}}
.win,.phone{{position:relative;background:#131210;overflow:hidden;display:flex;flex-direction:column;box-shadow:0 30px 80px rgba(0,0,0,.5)}}
.win{{height:760px;border-radius:14px;border:1px solid #3B3936}}
.phone{{height:820px;border-radius:44px;border:1px solid #3B3936;padding-top:28px;box-sizing:border-box}}
.chrome{{height:32px;flex:none;display:flex;align-items:center;gap:8px;padding:0 14px;border-bottom:1px solid #262523;background:#0B0A09}}
.chrome i{{width:11px;height:11px;border-radius:50%;background:#2F2D2B}}
.cbar{{height:52px;flex:none;display:flex;align-items:center;gap:4px;padding:0 12px 0 16px;border-bottom:1px solid #262523;font-size:14px;color:#9C9A96}}
.cbar .mk{{width:26px;height:26px;border-radius:50%;background:#CFCBC4;margin-right:6px}}
.cbar .dt{{width:7px;height:7px;border-radius:50%;background:#5E5C59;margin-right:6px}}
.phone .cbar{{padding:0 8px 0 12px}}
.phone .cs{{font-size:13px}}
.sp{{flex:1}}
.ib{{position:relative;width:40px;height:40px;border-radius:8px;border:0;background:transparent;color:#EDEDEB;display:flex;align-items:center;justify-content:center;cursor:pointer;transition:background 200ms {EASE}}}
.ib:hover{{background:#201F1D}}
.ib.muted{{color:#9C9A96}}
.phone .ib{{width:44px;height:44px}}
.tip[data-tip]:hover::after{{content:attr(data-tip);position:absolute;top:46px;right:0;white-space:nowrap;padding:6px 10px;border-radius:8px;background:#201F1D;border:1px solid #3B3936;color:#EDEDEB;font-size:12px;z-index:5;animation:fadeIn 200ms {EASE} both}}
.conn{{height:36px;margin-left:6px;padding:0 12px;border-radius:10px;border:1px solid #3B3936;background:transparent;color:#EDEDEB;display:flex;align-items:center;gap:6px;font:600 13px -apple-system,'Noto Sans KR',sans-serif}}
.phone .conn{{width:44px;height:44px;padding:0;justify-content:center}}
.ttl{{height:52px;flex:none;display:flex;align-items:center;padding:0 16px}}
.ttl h2{{margin:0;font-size:20px}}
.stage{{position:relative;flex:1;min-height:0;margin:0 16px;overflow:visible}}
.slots{{display:grid;grid-template-columns:repeat(7,1fr);gap:8px}}
.phone .slots{{grid-template-columns:1fr;gap:8px}}
.slots i{{height:280px;border-radius:12px;border:1px solid #2F2D2B;background:#1A1917}}
.phone .slots i{{height:96px}}
.nav{{height:52px;flex:none;margin-top:12px;border-top:1px solid #262523;background:#0B0A09;display:flex;justify-content:center;gap:72px;align-items:center;font-size:12px;color:#8A8781}}
.phone .nav{{gap:44px;height:64px}}
.nav .on{{color:#EDEDEB;font-weight:700}}
.btn{{appearance:none;height:40px;padding:0 16px;border-radius:10px;border:1px solid #3B3936;background:transparent;color:#EDEDEB;font:600 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;white-space:nowrap;transition:opacity 200ms {EASE}}}
.btn.pri{{background:#EDEDEB;color:#131210;border-color:#EDEDEB}}
.btn.off{{opacity:.4;cursor:default}}
.dim{{position:absolute;inset:-200px -16px;background:rgba(0,0,0,.5);animation:fadeIn 200ms {EASE} both}}
/* sign-in window V1 */
.vf{{position:absolute;left:50%;top:24px;transform:translateX(-50%);width:420px;border-radius:14px;border:1px solid #3B3936;background:#0B0A09;box-shadow:0 30px 80px rgba(0,0,0,.6);animation:rise 300ms {EASE} both}}
.phone .vf{{width:100%;top:8px}}
.vf.closing{{animation:sink 300ms {EASE} both}}
.vfh{{height:40px;display:flex;align-items:center;gap:8px;padding:0 14px;border-bottom:1px solid #262523;font:700 13px 'Barlow Condensed',sans-serif;letter-spacing:.14em}}
.vfh b{{flex:1}}
.led{{width:7px;height:7px;border-radius:50%;background:#9C9A96}}
.vf.busy .led{{background:#E85A47}}
.vf.ok .led{{background:#3FB27F}}
.vfb{{position:relative;margin:14px;padding:16px 14px 14px;display:flex;flex-direction:column;gap:6px;min-height:220px;box-sizing:border-box}}
.c{{position:absolute;width:14px;height:14px;border-color:#6E6B66;border-style:solid;border-width:0;transition:border-color 200ms {EASE}}}
.c.tl{{left:0;top:0;border-left-width:1.5px;border-top-width:1.5px}}.c.tr{{right:0;top:0;border-right-width:1.5px;border-top-width:1.5px}}
.c.bl{{left:0;bottom:0;border-left-width:1.5px;border-bottom-width:1.5px}}.c.br{{right:0;bottom:0;border-right-width:1.5px;border-bottom-width:1.5px}}
.vfl{{display:flex;justify-content:space-between;font:700 11px 'Barlow Condensed',sans-serif;letter-spacing:.14em;color:#9C9A96;margin-bottom:6px}}
.ro.busy{{color:#E85A47}}.ro.ok{{color:#3FB27F}}
.vfb label{{font-size:12px;color:#9C9A96;margin-top:4px}}
.inp{{height:40px;border-radius:8px;border:1px solid #2F2D2B;background:#131210;display:flex;align-items:center;padding:0 12px;font-size:14px}}
.vff{{display:flex;align-items:center;gap:8px;padding:0 14px 14px}}
.link{{font-size:12px;color:#9C9A96;text-decoration:underline}}
.gbtn{{appearance:none;height:44px;border-radius:10px;border:1px solid #3B3936;background:transparent;color:#EDEDEB;display:flex;align-items:center;justify-content:center;gap:10px;font:700 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;width:100%}}
.gm{{display:inline-flex;align-items:center;justify-content:center;flex:none;color:inherit}}
.or{{display:flex;align-items:center;gap:10px;font-size:11px;color:#8A8781;margin:8px 0 2px}}
.or i{{flex:1;height:1px;background:#262523}}
/* handoff, shared */
.ho{{display:flex;flex-direction:column;align-items:center;gap:14px;padding:18px 0 6px;animation:focusIn 200ms {EASE} both}}
.hw{{display:flex;flex-direction:column;align-items:center;gap:4px;text-align:center}}
.hw b{{font-size:15px;font-weight:600}}
.hw span{{font-size:13px;color:#8A8781}}
/* G1 rings and dots */
.g1{{display:flex;align-items:center;width:100%;max-width:320px;height:48px}}
.ring{{width:44px;height:44px;border-radius:50%;border:1.5px solid #9C9A96;color:#9C9A96;display:flex;align-items:center;justify-content:center;flex:none;box-sizing:border-box;transition:border-color 200ms {EASE},color 200ms {EASE}}}
.ring .gm{{background:transparent;border:0;color:inherit;font-size:16px}}
.trail{{flex:1;display:flex;justify-content:space-evenly}}
.dot{{width:6px;height:6px;border-radius:50%;background:#5E5C59;transition:background 200ms {EASE}}}
.ai-c{{display:none}}
.s-choose .g1 .gg{{border-color:#E85A47;color:#E85A47}}
.s-choose .dot{{animation:lit {RUN}ms steps(1,end) infinite;animation-delay:calc(var(--i) * {RUN // 5}ms)}}
.s-confirm .g1 .app{{border-color:#E85A47;color:#E85A47}}
.s-confirm .dot{{animation:lit {RUN}ms steps(1,end) infinite;animation-delay:calc(var(--j) * {RUN // 5}ms)}}
.s-linked .g1 .app{{border-color:#3FB27F;color:#3FB27F}}
.s-linked .dot{{background:#3FB27F}}
.s-linked .ai-a{{display:none}}.s-linked .ai-c{{display:flex}}
@keyframes lit{{0%{{background:#E85A47}}20%,100%{{background:#5E5C59}}}}
/* G2 focus frame moving between two cards */
.g2{{position:relative;display:flex;justify-content:space-between;width:100%;max-width:300px;height:76px}}
.card{{width:96px;height:76px;border-radius:10px;border:1px solid #2F2D2B;background:#131210;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;color:#9C9A96;transition:color 200ms {EASE}}}
.card small{{font-size:11px;color:#8A8781}}
.frame{{position:absolute;top:-6px;width:108px;height:88px;left:-6px}}
.frame .c{{border-color:#E85A47}}
.s-choose .frame{{animation:toRight 440ms {EASE} both,hunt 1320ms ease-in-out 440ms infinite alternate}}
.s-choose .g2 .gg{{color:#EDEDEB}}
.s-confirm .frame{{animation:toLeft 440ms {EASE} both,lock 300ms {EASE} 440ms both}}
.s-confirm .g2 .app{{color:#EDEDEB}}
.s-linked .frame .c{{border-color:#3FB27F}}
.s-linked .g2 .app{{color:#3FB27F}}
@keyframes toRight{{from{{left:-6px}}to{{left:calc(100% - 102px)}}}}
@keyframes toLeft{{from{{left:calc(100% - 102px)}}to{{left:-6px}}}}
@keyframes hunt{{from{{transform:scale(1)}}to{{transform:scale(.9)}}}}
@keyframes lock{{0%,100%{{transform:scale(1)}}50%{{transform:scale(.94)}}}}
.s-choose .g2 .frame{{left:calc(100% - 102px)}}
/* G3 window corners only */
.g3{{width:56px;height:56px;border-radius:50%;border:1.5px solid #3B3936;color:#EDEDEB;display:flex;align-items:center;justify-content:center;transition:color 200ms {EASE},border-color 200ms {EASE}}}
.s-linked .g3{{color:#3FB27F;border-color:#3FB27F}}
.vf.g3-hunt .vfb .c{{border-color:#E85A47;animation:huntC 1320ms ease-in-out infinite alternate}}
.vf.g3-lock .vfb .c{{border-color:#E85A47;animation:lockC 300ms {EASE} both}}
.vf.g3-ok .vfb .c{{border-color:#3FB27F}}
@keyframes huntC{{from{{margin:0}}to{{margin:10px}}}}
@keyframes lockC{{0%,100%{{margin:0}}50%{{margin:5px}}}}
/* G4 mark travels */
.g4{{position:relative;width:100%;max-width:300px;height:48px}}
.track{{position:absolute;left:22px;right:22px;top:23px;border-top:1.5px dashed #3B3936}}
.home{{position:absolute;left:0;top:2px;width:44px;height:44px;border-radius:50%;border:1.5px dashed #3B3936;box-sizing:border-box}}
.mover{{position:absolute;top:2px;left:0;width:44px;height:44px;border-radius:50%;background:#201F1D;border:1.5px solid #9C9A96;box-sizing:border-box;color:#EDEDEB;display:flex;align-items:center;justify-content:center}}
.mover>span{{position:absolute;display:flex;opacity:0;transition:opacity 200ms {EASE}}}
.mover .m-g{{background:transparent;border:0;color:#EDEDEB;font-size:16px}}
.s-choose .mover{{animation:goG 440ms {EASE} both;border-color:#E85A47}}
.s-choose .m-g{{opacity:1;transition-delay:300ms}}
.s-confirm .mover{{animation:goApp 440ms {EASE} both;border-color:#E85A47}}
.s-confirm .m-app{{opacity:1}}
.s-linked .mover{{border-color:#3FB27F;color:#3FB27F}}
.s-linked .m-ok{{opacity:1}}
@keyframes goG{{from{{left:0}}to{{left:calc(100% - 44px)}}}}
@keyframes goApp{{from{{left:calc(100% - 44px)}}to{{left:0}}}}
/* G5 one Google mark that comes into focus */
.g5{{position:relative;width:96px;height:96px;display:flex;align-items:center;justify-content:center}}
.g5 .frame{{position:absolute;inset:0;top:0;left:0;width:auto;height:auto}}
.g5 .frame .c{{border-color:#6E6B66}}
.g5m{{color:#EDEDEB;transition:filter 440ms {EASE},opacity 440ms {EASE}}}
.s-choose .g5 .frame{{animation:hunt 1320ms ease-in-out infinite alternate}}
.s-choose .g5 .frame .c{{border-color:#E85A47}}
.s-choose .g5m{{animation:blurHunt 1320ms ease-in-out infinite alternate}}
.s-confirm .g5 .frame .c{{border-color:#E85A47}}
.s-confirm .g5 .frame{{animation:closeIn 440ms {EASE} both}}
.s-confirm .g5m{{filter:blur(2px);opacity:.85}}
.s-linked .g5 .frame{{animation:lock 300ms {EASE} both}}
.s-linked .g5 .frame .c{{border-color:#3FB27F}}
.s-linked .g5m{{filter:none;opacity:1}}
@keyframes blurHunt{{from{{filter:blur(6px);opacity:.6}}to{{filter:blur(3px);opacity:.75}}}}
@keyframes closeIn{{from{{transform:scale(.9)}}to{{transform:scale(.96)}}}}
/* camera bar menus and confirm */
.scrim{{position:absolute;inset:-200px -16px;z-index:3}}
.phone .scrim{{inset:-200px -16px -100px;background:rgba(0,0,0,.5);animation:fadeIn 200ms {EASE} both}}
.menu{{position:absolute;right:0;top:-48px;width:260px;border-radius:12px;border:1px solid #3B3936;background:#201F1D;box-shadow:0 20px 50px rgba(0,0,0,.6);padding:6px;display:flex;flex-direction:column;z-index:4;animation:drop 200ms {EASE} both;transform-origin:top right}}
.phone .menu{{position:absolute;left:-16px;right:-16px;top:auto;bottom:-76px;width:auto;border-radius:20px 20px 0 0;padding:10px 10px 28px;animation:up 300ms {EASE} both}}
.menu button{{appearance:none;height:44px;border:0;border-radius:8px;background:transparent;color:#EDEDEB;display:flex;align-items:center;gap:10px;padding:0 12px;font:600 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;text-align:left}}
.phone .menu button{{height:52px}}
.menu button:hover{{background:#2A2826}}
.menu .on-t{{margin-left:auto;font-size:12px;color:#3FB27F}}
.menu hr{{border:0;border-top:1px solid #2F2D2B;margin:4px 6px}}
.who{{display:flex;align-items:center;gap:10px;padding:8px 12px}}
.who span:last-child{{display:flex;flex-direction:column;gap:2px}}
.who b{{font-size:13px}}
.who small{{font-size:12px;color:#8A8781}}
.dlg{{position:absolute;left:50%;top:120px;transform:translateX(-50%);width:360px;max-width:100%;box-sizing:border-box;border-radius:14px;border:1px solid #3B3936;background:#201F1D;padding:20px;z-index:4;box-shadow:0 30px 80px rgba(0,0,0,.6);animation:rise 300ms {EASE} both}}
.dlg b{{font-size:16px}}
.dlg p{{font-size:14px;line-height:21px;color:#9C9A96;margin:8px 0 16px}}
.dlf{{display:flex;gap:8px;align-items:center}}
/* system sheets (not app parts) */
.sheet{{position:absolute;left:50%;top:-20px;transform:translateX(-50%);width:440px;border-radius:12px;background:#F1EFEA;color:#131210;box-shadow:0 30px 90px rgba(0,0,0,.7);overflow:hidden;z-index:6;animation:rise 300ms {EASE} both}}
.shh{{height:32px;display:flex;align-items:center;gap:7px;padding:0 12px;background:#DCD9D2;font-size:12px;color:#5C5954}}
.shh i{{width:11px;height:11px;border-radius:50%;background:#CFCBC4}}
.shh span{{flex:1;text-align:center;margin-right:46px}}
.ask{{padding:20px}}
.ask b{{font-size:14px;line-height:20px}}
.ask p{{font-size:12px;color:#5C5954;margin:6px 0 16px}}
.sbtn{{appearance:none;height:32px;padding:0 14px;border-radius:8px;border:1px solid #CFCBC4;background:#F1EFEA;color:#131210;font:600 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.sbtn.pri{{background:#131210;color:#F1EFEA;border-color:#131210}}
.pick{{padding:22px 22px 16px;display:flex;flex-direction:column;align-items:center;gap:10px}}
.pick>b,.pt b{{font-size:18px}}
.acc{{appearance:none;width:100%;display:flex;align-items:center;gap:12px;padding:10px 12px;border-radius:10px;border:1px solid #CFCBC4;background:transparent;color:#131210;cursor:pointer;text-align:left;font:inherit}}
.acc:hover{{background:#DCD9D2}}
.acc span:last-child{{display:flex;flex-direction:column;gap:2px}}
.acc b{{font-size:14px}}
.acc small{{font-size:12px;color:#5C5954}}
.av{{width:32px;height:32px;border-radius:50%;background:#131210;color:#F1EFEA;display:flex;align-items:center;justify-content:center;font-weight:700;flex:none}}
.av.o{{background:transparent;color:#5C5954;border:1px solid #CFCBC4}}
.sl{{appearance:none;border:0;background:transparent;color:#5C5954;font:600 13px -apple-system,'Noto Sans KR',sans-serif;text-decoration:underline;cursor:pointer;height:32px}}
.psc{{position:absolute;inset:-200px -16px -100px;background:rgba(0,0,0,.5);z-index:5;animation:fadeIn 200ms {EASE} both}}
.psheet{{position:absolute;left:-16px;right:-16px;bottom:-76px;border-radius:24px 24px 0 0;background:#F1EFEA;color:#131210;padding:10px 20px 30px;display:flex;flex-direction:column;gap:10px;z-index:6;animation:up 300ms {EASE} both}}
.grab{{width:36px;height:4px;border-radius:2px;background:#CFCBC4;align-self:center}}
.pt{{display:flex;align-items:center;gap:10px;margin-top:6px}}
.pn{{font-size:12px;color:#5C5954}}
/* rail */
.rail{{display:flex;flex-direction:column;gap:14px}}
.rplate{{border:1px solid #2F2D2B;border-radius:14px;background:#1A1917;overflow:hidden}}
.rplate .h{{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font-family:'Barlow Condensed',sans-serif;font-weight:700;font-size:13px;letter-spacing:.08em}}
.rplate .h span{{font-family:-apple-system,'Noto Sans KR',sans-serif;font-weight:600;font-size:11px;letter-spacing:0;color:#5C5954}}
.chips{{display:grid;grid-template-columns:1fr;gap:6px;padding:10px}}
.chip{{appearance:none;border:1px solid #2F2D2B;background:#131210;color:#C9C7C2;border-radius:9px;height:44px;font:600 13px -apple-system,'Noto Sans KR',sans-serif;display:flex;align-items:center;gap:10px;padding:0 12px;cursor:pointer}}
.chip i{{font-style:normal;font-family:'Barlow Condensed',sans-serif;font-weight:700;color:#9C9A96}}
.chip.on{{background:#B8331F;border-color:#B8331F;color:#fff}}
.chip.on i{{color:#FFD9D2}}
.chip.now::after{{content:'지금 앱';margin-left:auto;font-size:11px;color:#8A8781}}
.chip.rec::after{{content:'권장';margin-left:auto;font-size:11px;color:#E85A47}}
.chip.on.rec::after,.chip.on.now::after{{color:#FFD9D2}}
.spec{{padding:4px 16px 16px;display:grid;grid-template-columns:64px 1fr;gap:8px 12px;font-size:13px;line-height:20px;color:#C9C7C2;margin:0}}
.spec dt{{color:#8A8781;font-family:'Barlow Condensed',sans-serif;letter-spacing:.06em}}
.spec dd{{margin:0}}
.spec .what{{grid-column:1/-1;color:#EDEDEB;font-size:14px;line-height:22px}}
.same{{border:1px solid #2A2826;border-radius:14px;padding:14px 16px;font-size:13px;line-height:21px;color:#9C9A96;background:#141311}}
.same b{{color:#EDEDEB}}
.same p{{margin:0 0 8px}}
.same p:last-child{{margin:0}}
@keyframes rise{{from{{opacity:0;transform:translate(-50%,8px)}}to{{opacity:1;transform:translate(-50%,0)}}}}
@keyframes sink{{from{{opacity:1;transform:translate(-50%,0) scale(1)}}to{{opacity:0;transform:translate(-50%,0) scale(.97)}}}}
@keyframes fadeIn{{from{{opacity:0}}to{{opacity:1}}}}
@keyframes focusIn{{from{{opacity:0;filter:blur(4px)}}to{{opacity:1;filter:none}}}}
@keyframes drop{{from{{opacity:0;transform:translateY(-4px) scale(.98)}}to{{opacity:1;transform:none}}}}
@keyframes up{{from{{transform:translateY(100%)}}to{{transform:none}}}}
@media (max-width:1500px){{.layout{{grid-template-columns:minmax(0,1040px) 390px}}.rail{{grid-column:1/-1}}}}
@media (prefers-reduced-motion: reduce){{.win *,.phone *{{animation:none!important;transition:none!important}}}}
'''

    # Every duration and delay follows the 4x slow switch.
    css = re.sub(r'(?<![\w.])(\d+)ms', r'calc(var(--k,1) * \1ms)', css)

    html = f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>Google 로그인 진행 · 로그아웃</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&amp;display=swap" rel="stylesheet">
<style>{css}</style>
</helmet>
<div class="page" style="{{{{pageStyle}}}}">
  <div class="top">
    <div><div class="eyebrow">SIGN IN · GOOGLE · SIGN OUT</div><h1 class="title">Google 로그인 진행 · 로그아웃<small>{{{{specG.title}}}} · {{{{specO.title}}}}</small></h1></div>
    <p class="lede">맥과 휴대폰에서 같은 흐름을 함께 돌린다. 창 안의 <b>[Google 로 계속]</b>을 누르면 Google 쪽 창이 뜨고, 계정을 고르면 돌아와 확인한 뒤 로그인된다. 로그인 뒤 카메라 막대의 아이콘으로 로그아웃해 본다. <b>G5·O2 로 정해 앱에 넣었다(2026-12-03)</b>. G1·O1 은 그 전 앱(23d9065)이다. Google 마크는 앱 아이콘과 같은 Phosphor 선 아이콘이다.</p>
  </div>
  <div class="ctl">
    <button type="button" class="scene {{{{sceneLoginCls}}}}" onClick="{{{{toLogin}}}}">① 로그인 진행</button>
    <button type="button" class="scene {{{{sceneBarCls}}}}" onClick="{{{{toBar}}}}">② 카메라 막대 · 로그아웃</button>
    <span class="gap"></span>
    <button type="button" class="scene" onClick="{{{{play}}}}">처음부터 저절로</button>
    <button type="button" class="scene" onClick="{{{{playCancel}}}}">Google 에서 취소</button>
    <button type="button" class="scene {{{{slowCls}}}}" onClick="{{{{toggleSlow}}}}">4배 느리게</button>
    <span class="state">{{{{stateLabel}}}}</span>
  </div>
  <div class="layout">
    <div><p class="cap">MAC · 1040 × 760</p>{device(False)}</div>
    <div><p class="cap">PHONE · 390</p>{device(True)}</div>
    <div class="rail">
      <div class="rplate"><div class="h">GOOGLE<span>로그인 진행 표시</span></div>{chips('G')}{spec('G')}</div>
      <div class="rplate"><div class="h">SIGN OUT<span>로그아웃 자리</span></div>{chips('O')}{spec('O')}</div>
      <div class="same"><p><b>기기별로 다른 것</b> · 맥은 macOS 의 로그인 창(ASWebAuthenticationSession)이 앱 위에 따로 뜨고 끝나면 스스로 닫힌다. 처음에 macOS 가 "supabase.co 를 사용하려 합니다" 확인을 띄우는지는 기기에서 확인 전. 휴대폰(Android)은 시스템 계정 고르기 판이 아래에서 올라온다. 두 Google 쪽 화면은 앱이 그리지 않는다(밝은 판은 자리 표시).</p><p><b>모든 안에서 같은 것</b> · 취소는 Google 쪽에 있을 때만 된다(돌아온 뒤 확인 중에는 서버 일이라 되돌릴 수 없음). 글은 "Google 에서 로그인하세요 → 계정 확인 중 → 로그인됨" 세 가지. 시간 200·300·440 ms 와 곡선 하나, 움직임 줄이기가 켜져 있으면 멈춘 모습과 글만.</p></div>
    </div>
  </div>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":1200}}}}'>
const DATA = {data};
const TITLES = {{ choose: ['Google 에서 로그인하세요', '끝나면 이 창으로 돌아옵니다'], confirm: ['계정 확인 중', 'Google 에서 돌아왔습니다'], linked: ['로그인됨', '동기화를 이어갑니다'] }};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const g = st.g || 'G1', o = st.o || 'O1', step = st.step || 'form', k = st.k || 1, tick = st.tick || 0;
    const nt = () => ((this.state && this.state.tick) || 0) + 1;
    const later = (ms, fn) => {{ clearTimeout(this._t); this._t = setTimeout(fn, ms * ((this.state && this.state.k) || 1)); }};
    const set = (patch) => {{ clearTimeout(this._t); this.setState({{ ...patch, tick: nt() }}); }};
    const fresh = {{ menu: '', confirmOut: false, closing: false }};
    const toStep = (s, extra) => set({{ ...fresh, step: s, ...extra }});
    const linkedThenClose = () => {{
      this.setState({{ step: 'linked', tick: nt() }});
      later(900, () => {{
        this.setState({{ closing: true, tick: nt() }});
        later(300, () => this.setState({{ step: 'bar', closing: false, out: false, tick: nt() }}));
      }});
    }};
    const choose = () => {{ toStep('confirm', {{ asked: true }}); later(1400, linkedThenClose); }};
    const google = () => toStep('choose', {{ asked: false }});
    const cancel = () => {{ if ((this.state && this.state.step) === 'choose') toStep('form'); }};
    const linking = step === 'choose' || step === 'confirm' || step === 'linked';
    const hs = linking ? 's-' + step : '';
    const [hTitle, hNote] = TITLES[step] || ['', ''];
    const g3 = g === 'G3' ? {{ choose: 'g3-hunt', confirm: 'g3-lock', linked: 'g3-ok' }}[step] || '' : '';
    const onBar = step === 'bar';
    const pick = (key) => ({{ ...DATA.spec[key] }});
    return {{
      pageStyle: '--k:' + k,
      sceneLoginCls: onBar ? '' : 'on', sceneBarCls: onBar ? 'on' : '', slowCls: k > 1 ? 'on' : '',
      stateLabel: {{ form: 'FORM', choose: 'AT GOOGLE', confirm: 'BACK · CHECK', linked: 'SIGNED IN', bar: st.out ? 'SIGNED OUT' : 'CAMERA BAR' }}[step],
      toLogin: () => toStep('form'),
      toBar: () => toStep('bar', {{ out: false }}),
      toggleSlow: () => set({{ k: k > 1 ? 1 : 4 }}),
      play: () => {{
        toStep('form');
        later(700, () => {{
          google();
          later(1100, () => {{ this.setState({{ asked: true, tick: nt() }}); later(1300, choose); }});
        }});
      }},
      playCancel: () => {{
        toStep('form');
        later(700, () => {{ google(); later(1500, () => toStep('form')); }});
      }},
      showWindow: !onBar, isForm: step === 'form', linking,
      vfCls: [st.closing ? 'closing' : '', step === 'choose' || step === 'confirm' ? 'busy' : '', step === 'linked' ? 'ok' : '', g3].join(' '),
      google, cancel, choose,
      allow: () => this.setState({{ asked: true, tick: nt() }}),
      readout: {{ choose: 'GOOGLE', confirm: 'CHECK', linked: 'OK' }}[step] || '',
      roCls: step === 'linked' ? 'ok' : 'busy',
      cancelCls: step === 'choose' ? '' : 'off',
      busyLabel: step === 'linked' ? '로그인됨' : '연결 중',
      hoCls: hs, hTitle, hNote,
      stepTick0: linking && tick % 2 === 0, stepTick1: linking && tick % 2 === 1,
      isG1: g === 'G1', isG2: g === 'G2', isG3: g === 'G3', isG4: g === 'G4', isG5: g === 'G5',
      macSheet: step === 'choose', macAsk: step === 'choose' && !st.asked, macPick: step === 'choose' && !!st.asked,
      phoneSheet: step === 'choose',
      signedIn: onBar && !st.out, signedOut: onBar && !!st.out,
      isO1: o === 'O1', isO2: o === 'O2', isO3: o === 'O3',
      syncMenu: st.menu === 'sync', acctMenu: st.menu === 'acct', confirmOut: !!st.confirmOut,
      openSync: () => set({{ menu: 'sync', confirmOut: false }}),
      openAcct: () => set({{ menu: 'acct', confirmOut: false }}),
      closeMenu: () => set({{ menu: '', confirmOut: false }}),
      askOut: () => set({{ menu: '', confirmOut: true }}),
      signOut: () => set({{ menu: '', confirmOut: false, out: true }}),
      reopen: () => toStep('form'),
      specG: pick(g), specO: pick(o),
      modesG: DATA.modesG.map((m) => ({{ ...m, cls: [m.k === g ? 'on' : '', m.k === 'G5' ? 'now' : ''].join(' '), pick: () => toStep('choose', {{ g: m.k, asked: true }}) }})),
      modesO: DATA.modesO.map((m) => ({{ ...m, cls: [m.k === o ? 'on' : '', m.k === 'O2' ? 'now' : ''].join(' '), pick: () => toStep('bar', {{ o: m.k, out: false }}) }})),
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
    with open(os.path.join(sys.argv[1], 'GoogleHandoff.dc.html'), 'w') as f:
        f.write(html)
    print('ok', len(html))
