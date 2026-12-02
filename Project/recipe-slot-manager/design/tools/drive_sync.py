"""Builds DriveSync.dc.html: photo folders on Google Drive, Google sign-in,
and picking photo folders back up after signing in.

Four scenes in one Mac window (sign-in, photo sources, Drive folder pick,
right after signing in on a new Mac) and three choices:
  D1-D3  how the app reads Drive
  L1-L2  where the Google button sits in the sign-in window
  R1-R3  how the app asks to reconnect folders after signing in
Usage:
    python3 tools/drive_sync.py <canvas dir>
"""
import json
import os
import re
import sys

EASE = 'cubic-bezier(.22,1,.36,1)'

SCENES = [
    ('login', '① 로그인'),
    ('sources', '② 사진 출처'),
    ('picker', '③ 드라이브 폴더 고르기'),
    ('resume', '④ 새 맥에서 로그인한 뒤'),
]

MODES_D = [
    ('D1', '맥 Drive 데스크톱 폴더만', {
        'what': '맥에 Google Drive 데스크톱 앱을 깔면 드라이브가 맥의 폴더로 보인다. 지금의 폴더 고르기 창에서 그 폴더를 고른다. 앱은 경로로 드라이브 폴더임을 알아보고 출처 줄에 드라이브 표시만 붙인다',
        'good': '앱이 드라이브에 직접 묻지 않아 Google 검증·보안 평가가 없다. 만들 것이 가장 적다',
        'bad': '휴대폰은 안 된다(휴대폰 폴더 고르기에서 드라이브 폴더를 고를 수 있는지는 확인 전). 새 맥에서는 폴더를 한 번 다시 골라야 한다. 스트리밍 모드면 읽을 때 내려받는다'}),
    ('D2', '앱이 드라이브를 직접', {
        'what': '앱 안의 드라이브 폴더 판에서 폴더를 고른다. 앱이 드라이브에서 파일 목록과 사진 앞부분(촬영 정보)만 받아 색인한다. 계정에는 드라이브 폴더 id 가 남아 어느 기기에서든 이어진다',
        'good': '맥·휴대폰 모두 된다. 새 기기에서 로그인 + 드라이브 허용만 하면 바로 이어진다',
        'bad': '내 드라이브 전체를 읽는 권한은 Google 검증과 보안 평가가 필요하다. 고른 파일만 읽는 권한으로 폴더 안까지 되는지는 확인 전'}),
    ('D3', 'D1 먼저, D2 나중', {
        'what': '먼저 맥은 D1 로 쓰고(만들 것이 거의 없음), 휴대폰에서도 드라이브가 필요해지면 D2 를 더한다. 화면은 D1 과 같고, D2 가 들어오면 고르기 창이 앱 안 판으로 바뀐다',
        'good': '오늘 바로 쓸 수 있고, 무거운 검증은 필요해질 때만 한다',
        'bad': '당분간 휴대폰은 지금처럼 휴대폰 폴더만'}),
]
MODES_L = [
    ('L1', '맨 위 큰 단추', {
        'what': '뷰파인더 안 맨 위에 "Google 로 계속" 큰 단추, 그 아래 얇은 줄 "또는 이메일"과 이메일 칸',
        'good': '한 번에 로그인. 처음 쓰는 사람이 가장 먼저 본다',
        'bad': '창이 한 줄(약 56px) 길어진다'}),
    ('L2', '이메일 칸 아래 "또는"', {
        'what': '지금 창 그대로 이메일 칸과 [로그인] 아래에 "또는" 줄과 테두리 단추 "Google 로 계속"',
        'good': '지금 창 모양이 거의 그대로다',
        'bad': 'Google 단추가 아래로 밀려 덜 보인다'}),
]
MODES_R = [
    ('R1', '로그인 직후 판', {
        'what': '로그인하자마자 "사진 폴더" 판이 떠서 계정에 기록된 폴더를 보여 준다. 드라이브 폴더는 이어지고, 이 맥의 예전 폴더는 [다시 연결], 다른 기기 폴더는 흐리게',
        'good': '할 일을 바로 안다',
        'bad': '로그인할 때마다 판이 뜨면 귀찮다(새 기기에서 처음 한 번만 띄우는 것으로 제한)'}),
    ('R2', '사진 탭에 조용히', {
        'what': '판을 띄우지 않는다. 사진 탭 아이콘에 점이 붙고, 사진 출처 판에 [다시 연결] 줄이 나온다',
        'good': '로그인 흐름을 끊지 않는다. 지금 화면 구조 그대로다',
        'bad': '사진 탭에 가기 전에는 모른다'}),
    ('R3', '위 상태 막대 한 줄', {
        'what': '카메라 막대 아래에 "사진 폴더 2곳 다시 연결" 한 줄과 [보기]. 누르면 사진 출처 판으로 간다',
        'good': '어느 탭에서든 보인다',
        'bad': '화면 높이를 한 줄 쓴다. 상태 막대에 글이 늘어난다'}),
]
SPEC = {k: dict(v, title=t) for modes in (MODES_D, MODES_L, MODES_R) for k, t, v in modes}

ICON = {
    'folder': '<path d="M216 208H40a8 8 0 0 1-8-8V56a8 8 0 0 1 8-8h53.3a8 8 0 0 1 4.8 1.6L128 72h88a8 8 0 0 1 8 8v120a8 8 0 0 1-8 8Z"/>',
    'drive': '<path d="M88 40h80l64 112-40 64H72l-40-64 56-112ZM88 40l64 112h80M168 40 72 216M32 152h120"/>',
    'phone': '<rect x="64" y="24" width="128" height="208" rx="16"/><path d="M112 56h32"/>',
    'laptop': '<path d="M40 176V72a16 16 0 0 1 16-16h144a16 16 0 0 1 16 16v104M16 176h224v16a16 16 0 0 1-16 16H32a16 16 0 0 1-16-16Z"/>',
    'plus': '<path d="M40 128h176M128 40v176"/>',
    'x': '<path d="M200 56 56 200M200 200 56 56"/>',
    'sync': '<path d="M176 104h48V56M80 152H32v48M200 104a80 80 0 0 0-140-40M56 152a80 80 0 0 0 140 40"/>',
    'check': '<path d="m40 144 56 56 120-136"/>',
    'chev': '<path d="m96 48 80 80-80 80"/>',
    'images': '<rect x="32" y="48" width="160" height="128" rx="8"/><path d="M224 80v128H64M32 144l40-40 64 64 24-24 32 32"/>',
    'plug': '<path d="m64 192-32 32M192 64l32-32M100 156l-28 28a24 24 0 0 0 34 0l22-22M156 100l28-28a24 24 0 0 0 0 34l-22 22M84 116l56 56M116 84l56 56"/>',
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


def source_row(cls, icon_name, name, where, meta, tail):
    return (f'<div class="src {cls}"><span class="si">{icon(icon_name, 20)}</span>'
            f'<span class="st"><b>{name}</b><span>{where}</span></span><span class="sm">{meta}</span>{tail}</div>')


def build():
    data = json.dumps({
        'scenes': [{'k': k, 't': t} for k, t in SCENES],
        'modesD': [{'k': k, 't': t} for k, t, _ in MODES_D],
        'modesL': [{'k': k, 't': t} for k, t, _ in MODES_L],
        'modesR': [{'k': k, 't': t} for k, t, _ in MODES_R],
        'spec': SPEC,
    }, ensure_ascii=False)

    google = '<button type="button" class="gbtn {{gCls}}" onClick="{{signIn}}"><span class="gm">G</span>Google 로 계속</button>'
    login = f'''<div class="dim-app"></div>
<div class="vf">
  <div class="vfh"><b>SIGN IN</b><span class="led"></span>{icon('x', 16)}</div>
  <div class="vfb"><i class="c tl"></i><i class="c tr"></i><i class="c bl"></i><i class="c br"></i>
    <div class="vfl"><span>ACCOUNT</span><span>READY</span></div>
    <sc-if value="{{{{isL1}}}}" hint-placeholder-val="{{{{ true }}}}">{google}<div class="or"><i></i>또는 이메일<i></i></div></sc-if>
    <label>이메일</label><div class="inp">photo@example.com</div>
    <label>비밀번호</label><div class="inp">••••••••</div>
  </div>
  <div class="vff"><span class="link">비밀번호를 잊었을 때</span><span class="sp"></span><button type="button" class="btn">계정 만들기</button><button type="button" class="btn pri" onClick="{{{{signIn}}}}">로그인</button></div>
  <sc-if value="{{{{isL2}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="l2"><div class="or"><i></i>또는<i></i></div>{google}</div></sc-if>
</div>'''

    driveTag = '<span class="tag">드라이브</span>'
    reconnect = '<button type="button" class="btn sm" onClick="{{pickAgain}}">다시 연결</button>'
    sources = f'''<div class="photos">
  <div class="plate src-plate"><div class="ph">SOURCES<span>출처</span></div>
    <div class="grp">이 MAC</div>
    <sc-if value="{{{{added}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="src new">
      <span class="si drv">{icon('drive', 20)}</span><span class="st"><b>Fujifilm {driveTag}</b><span>{{{{addedWhere}}}}</span></span><span class="sm">색인 중 312 / 1,284</span><span class="xb">{icon('x', 16)}</span></div></sc-if>
    {source_row('', 'folder', 'SD 카드', '/Volumes/X-T5', '206장 · 10.26', f'<span class="xb">{icon("x", 16)}</span>')}
    <div class="grp">다른 기기</div>
    {source_row('other', 'phone', 'Pixel 8', 'Pictures/FUJIFILM XApp', '512장 · 어제', '')}
    <div class="pf"><span class="addw"><button type="button" class="tb out" aria-label="출처 더하기" onClick="{{{{toggleMenu}}}}">{icon('plus')}</button>
      <sc-if value="{{{{menu}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="menu">
        <button type="button" onClick="{{{{pickLocal}}}}">{icon('folder', 18)}이 MAC 폴더</button>
        <button type="button" onClick="{{{{pickDrive}}}}">{icon('drive', 18)}Google 드라이브 폴더</button></div></sc-if></span>
      <span class="sp"></span><button type="button" class="tb" aria-label="다시 읽기">{icon('sync')}</button></div>
  </div>
  <div class="grid-ph">{''.join('<i></i>' for _ in range(12))}</div>
</div>'''

    picker_mac = f'''<div class="dim-app"></div>
<div class="panel">
  <div class="pnh"><i></i><i></i><i></i><span>폴더 고르기</span></div>
  <div class="pnb">
    <div class="pns"><span class="cap">즐겨찾기</span><span>{icon('folder', 14)}사진</span><span>{icon('folder', 14)}다운로드</span>
      <span class="cap">위치</span><span class="on">{icon('drive', 14)}Google Drive</span><span>{icon('folder', 14)}X-T5</span></div>
    <div class="pnm"><div class="crumb">Google Drive › 내 드라이브</div>
      <div class="fr on">{icon('folder', 16)}Fujifilm<span>1,284</span></div>
      <div class="fr">{icon('folder', 16)}X-T5 2026<span>402</span></div>
      <div class="fr">{icon('folder', 16)}여행<span>88</span></div>
      <div class="fr">{icon('folder', 16)}문서<span>—</span></div></div>
  </div>
  <div class="pnf"><span class="sp"></span><button type="button" class="btn" onClick="{{{{cancelPick}}}}">취소</button><button type="button" class="btn pri" onClick="{{{{usePick}}}}">열기</button></div>
</div>'''

    picker_app = f'''<div class="dim-app"></div>
<div class="plate gd">
  <div class="ph">GOOGLE DRIVE<span>photo@example.com</span></div>
  <div class="crumb in">내 드라이브 › <b>사진</b></div>
  <div class="fr on">{icon('folder', 16)}Fujifilm<span>1,284</span>{icon('chev', 14)}</div>
  <div class="fr">{icon('folder', 16)}X-T5 2026<span>402</span>{icon('chev', 14)}</div>
  <div class="fr">{icon('folder', 16)}여행<span>88</span>{icon('chev', 14)}</div>
  <div class="pnf"><button type="button" class="btn" onClick="{{{{cancelPick}}}}">취소</button><span class="sp"></span><button type="button" class="btn pri" onClick="{{{{usePick}}}}">이 폴더 쓰기</button></div>
</div>'''

    driveResume = ('<sc-if value="{{driveLinked}}" hint-placeholder-val="{{ true }}"><span class="ok">' + icon('check', 14) + '이어짐</span></sc-if>'
                   '<sc-if value="{{driveLocal}}" hint-placeholder-val="{{ false }}">' + reconnect + '</sc-if>')
    resume_rows = (
        f'<div class="src"><span class="si drv">{icon("drive", 20)}</span><span class="st"><b>Fujifilm {driveTag}</b><span>{{{{driveWhere}}}}</span></span><span class="sm">1,284장</span>{driveResume}</div>'
        + source_row('', 'folder', 'SD 카드', '이 MAC · 예전 설치', '206장', reconnect)
        + source_row('other', 'phone', 'Pixel 8', 'Pictures/FUJIFILM XApp', '512장', ''))
    resume = f'''<sc-if value="{{{{isR3}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="strip">{icon('folder', 16)}<b>사진 폴더 {{{{needCount}}}}곳 다시 연결</b><span class="sp"></span><button type="button" class="btn sm" onClick="{{{{toSources}}}}">보기</button></div></sc-if>
<sc-if value="{{{{onPhotos}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="photos"><div class="plate src-plate"><div class="ph">SOURCES<span>출처</span></div>{resume_rows}
  <div class="pf"><button type="button" class="tb out" aria-label="출처 더하기">{icon('plus')}</button><span class="sp"></span><button type="button" class="tb" aria-label="다시 읽기">{icon('sync')}</button></div></div>
  <div class="grid-ph">{''.join('<i></i>' for _ in range(12))}</div></div></sc-if>
<sc-if value="{{{{onCamera}}}}" hint-placeholder-val="{{{{ true }}}}"><div class="cam"><div class="cam-t">C1–C7</div><div class="slots">{''.join('<i></i>' for _ in range(7))}</div></div></sc-if>
<sc-if value="{{{{isR1}}}}" hint-placeholder-val="{{{{ false }}}}"><div class="dim-app"></div><div class="plate pop"><div class="ph">PHOTO FOLDERS<span>사진 폴더</span></div>{resume_rows}
  <div class="pnf"><span class="sp"></span><button type="button" class="btn" onClick="{{{{later}}}}">나중에</button></div></div></sc-if>'''

    css = f'''
body{{margin:0;background:#0E0D0C;word-break:keep-all;overflow-wrap:break-word;-webkit-font-smoothing:antialiased}}
.page{{max-width:1920px;margin:0 auto;padding:40px 48px 56px;box-sizing:border-box;color:#EDEDEB;font-family:-apple-system,'Noto Sans KR',sans-serif}}
.top{{display:flex;align-items:flex-end;justify-content:space-between;gap:24px;flex-wrap:wrap;margin-bottom:20px}}
.eyebrow{{font-family:'Barlow Condensed',sans-serif;font-size:13px;letter-spacing:.24em;color:#E85A47;font-weight:600}}
.title{{font-family:'Barlow Condensed',sans-serif;font-size:56px;line-height:1;font-weight:700;margin:6px 0 0}}
.title small{{font-size:.42em;color:#9C9A96;font-weight:500;margin-left:14px}}
.lede{{max-width:680px;font-size:14px;line-height:22px;color:#9C9A96;margin:0}}
.lede b{{color:#EDEDEB;font-weight:600}}
.scenes{{display:flex;gap:8px;margin-bottom:12px;flex-wrap:wrap}}
.scene{{appearance:none;height:40px;padding:0 16px;border-radius:10px;border:1px solid #2F2D2B;background:#131210;color:#C9C7C2;font:600 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}}
.scene.on{{background:#EDEDEB;color:#131210;border-color:#EDEDEB}}
.layout{{display:grid;grid-template-columns:minmax(0,1280px) minmax(320px,1fr);gap:32px;align-items:start}}
.win{{height:800px;border-radius:14px;border:1px solid #3B3936;background:#131210;overflow:hidden;display:flex;flex-direction:column;box-shadow:0 30px 80px rgba(0,0,0,.5)}}
.chrome{{height:32px;flex:none;display:flex;align-items:center;gap:8px;padding:0 14px;border-bottom:1px solid #262523;background:#0B0A09}}
.chrome i{{width:11px;height:11px;border-radius:50%;background:#2F2D2B}}
.appbar{{height:44px;flex:none;display:flex;align-items:center;gap:10px;padding:0 16px;border-bottom:1px solid #262523;font-size:14px;color:#9C9A96}}
.appbar .mk{{width:26px;height:26px;border-radius:50%;background:#CFCBC4}}
.appbar .dt{{width:7px;height:7px;border-radius:50%;background:#5E5C59}}
.appbar .sp{{flex:1}}
.appbar .acct{{height:32px;padding:0 12px;border-radius:8px;border:1px solid #3B3936;display:flex;align-items:center;gap:8px;font-size:13px;color:#EDEDEB}}
.ttl{{height:56px;flex:none;display:flex;align-items:center;padding:0 16px}}
.ttl h2{{margin:0;font-size:20px}}
.stage{{position:relative;flex:1;min-height:0;margin:0 16px;overflow:hidden}}
.nav{{height:52px;flex:none;margin-top:12px;border-top:1px solid #262523;background:#0B0A09;display:flex;justify-content:center;gap:72px;align-items:center;font-size:12px;color:#8A8781}}
.nav span{{position:relative}}
.nav .on{{color:#EDEDEB;font-weight:700}}
.nav .badge::after{{content:'';position:absolute;right:-10px;top:-2px;width:7px;height:7px;border-radius:50%;background:#E85A47}}
.sp{{flex:1}}
.tb{{width:40px;height:40px;border-radius:8px;border:1px solid transparent;background:transparent;color:#EDEDEB;display:flex;align-items:center;justify-content:center;cursor:pointer;font:inherit}}
.tb.out{{border-color:#3B3936}}
.btn{{appearance:none;height:40px;padding:0 16px;border-radius:10px;border:1px solid #3B3936;background:transparent;color:#EDEDEB;font:600 13px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;white-space:nowrap}}
.btn.pri{{background:#EDEDEB;color:#131210;border-color:#EDEDEB}}
.btn.sm{{height:32px;padding:0 12px;font-size:12px}}
.dim-app{{position:absolute;inset:0;background:rgba(0,0,0,.5)}}
.plate{{border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;overflow:hidden}}
.ph{{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 14px;background:linear-gradient(180deg,#F1EFEA,#DCD9D2);color:#131210;font:700 13px 'Barlow Condensed',sans-serif;letter-spacing:.08em}}
.ph span{{font:600 11px -apple-system,'Noto Sans KR',sans-serif;letter-spacing:0;color:#5C5954}}
/* sign-in viewfinder (V1) */
.vf{{position:absolute;left:50%;top:40px;transform:translateX(-50%);width:420px;border-radius:14px;border:1px solid #3B3936;background:#0B0A09;box-shadow:0 30px 80px rgba(0,0,0,.6);animation:rise 300ms {EASE} both}}
.vfh{{height:40px;display:flex;align-items:center;gap:8px;padding:0 14px;border-bottom:1px solid #262523;font:700 13px 'Barlow Condensed',sans-serif;letter-spacing:.14em}}
.vfh b{{flex:1}}
.led{{width:7px;height:7px;border-radius:50%;background:#9C9A96}}
.vfb{{position:relative;margin:14px;padding:16px 14px 14px;display:flex;flex-direction:column;gap:6px}}
.c{{position:absolute;width:14px;height:14px;border-color:#6E6B66;border-style:solid;border-width:0}}
.c.tl{{left:0;top:0;border-left-width:1.5px;border-top-width:1.5px}}.c.tr{{right:0;top:0;border-right-width:1.5px;border-top-width:1.5px}}
.c.bl{{left:0;bottom:0;border-left-width:1.5px;border-bottom-width:1.5px}}.c.br{{right:0;bottom:0;border-right-width:1.5px;border-bottom-width:1.5px}}
.vfl{{display:flex;justify-content:space-between;font:700 11px 'Barlow Condensed',sans-serif;letter-spacing:.14em;color:#9C9A96;margin-bottom:6px}}
.vfb label{{font-size:12px;color:#9C9A96;margin-top:4px}}
.inp{{height:40px;border-radius:8px;border:1px solid #2F2D2B;background:#131210;display:flex;align-items:center;padding:0 12px;font-size:14px}}
.vff{{display:flex;align-items:center;gap:8px;padding:0 14px 14px}}
.link{{font-size:12px;color:#9C9A96;text-decoration:underline}}
.gbtn{{appearance:none;height:44px;border-radius:10px;border:1px solid #EDEDEB;background:#EDEDEB;color:#131210;display:flex;align-items:center;justify-content:center;gap:10px;font:700 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;width:100%}}
.gbtn.line{{background:transparent;color:#EDEDEB;border-color:#3B3936}}
.gm{{width:22px;height:22px;border-radius:50%;background:#fff;color:#131210;display:flex;align-items:center;justify-content:center;font:800 13px -apple-system,sans-serif;border:1px solid #CFCBC4}}
.or{{display:flex;align-items:center;gap:10px;font-size:11px;color:#8A8781;margin:8px 0 2px}}
.or i{{flex:1;height:1px;background:#262523}}
.l2{{padding:0 14px 14px;display:flex;flex-direction:column;gap:8px}}
/* photos tab */
.photos{{position:absolute;inset:0;display:grid;grid-template-columns:400px 1fr;gap:12px}}
.src-plate{{align-self:start;overflow:visible}}
.src-plate .ph{{border-radius:12px 12px 0 0}}
.grp{{padding:10px 14px 4px;font:700 11px 'Barlow Condensed',sans-serif;letter-spacing:.12em;color:#8A8781}}
.src{{display:flex;align-items:center;gap:12px;padding:10px 14px;border-top:1px solid #262523}}
.src.new{{background:#3B1E1A;box-shadow:inset 4px 0 0 #E85A47;animation:lit 620ms {EASE} both}}
.src.other{{opacity:.55}}
.si{{width:36px;height:36px;border-radius:8px;background:#201F1D;display:flex;align-items:center;justify-content:center;color:#C9C7C2;flex:none}}
.si.drv{{color:#EDEDEB;background:#2A2826}}
.st{{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}}
.st b{{font-size:14px;display:flex;align-items:center;gap:6px;white-space:nowrap}}
.st span{{font-size:12px;color:#9C9A96;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.sm{{font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.04em;color:#9C9A96;white-space:nowrap}}
.tag{{font:600 10px -apple-system,'Noto Sans KR',sans-serif;color:#131210;background:#CFCBC4;border-radius:4px;padding:1px 5px}}
.xb{{color:#8A8781;display:flex}}
.ok{{display:flex;align-items:center;gap:4px;font-size:12px;font-weight:600;color:#3FB27F;white-space:nowrap}}
.pf{{display:flex;align-items:center;gap:8px;padding:10px 14px;border-top:1px solid #262523}}
.addw{{position:relative}}
.menu{{position:absolute;left:0;bottom:48px;width:240px;border-radius:12px;border:1px solid #3B3936;background:#201F1D;box-shadow:0 20px 50px rgba(0,0,0,.6);padding:6px;display:flex;flex-direction:column;z-index:2;animation:rise 200ms {EASE} both}}
.menu button{{appearance:none;height:44px;border:0;border-radius:8px;background:transparent;color:#EDEDEB;display:flex;align-items:center;gap:10px;padding:0 12px;font:600 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer;text-align:left}}
.menu button:hover{{background:#2A2826}}
.grid-ph{{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;align-content:start}}
.grid-ph i{{aspect-ratio:3/2;border-radius:8px;background:linear-gradient(135deg,#2A3346,#5A4A42)}}
/* pickers */
.panel{{position:absolute;left:50%;top:30px;transform:translateX(-50%);width:640px;border-radius:12px;border:1px solid #4A4845;background:#2A2826;box-shadow:0 30px 80px rgba(0,0,0,.6);overflow:hidden;animation:rise 300ms {EASE} both}}
.pnh{{height:36px;display:flex;align-items:center;gap:8px;padding:0 12px;background:#323028;font-size:13px;color:#C9C7C2}}
.pnh i{{width:11px;height:11px;border-radius:50%;background:#4A4845}}
.pnh span{{flex:1;text-align:center;margin-right:50px}}
.pnb{{display:grid;grid-template-columns:170px 1fr;height:300px}}
.pns{{background:#24221F;padding:10px;display:flex;flex-direction:column;gap:4px;font-size:13px;color:#C9C7C2}}
.pns span{{display:flex;align-items:center;gap:8px;height:26px;padding:0 8px;border-radius:6px}}
.pns .cap{{font-size:11px;color:#8A8781;height:22px;margin-top:6px}}
.pns .on{{background:#3B3936;color:#EDEDEB}}
.pnm{{padding:10px;display:flex;flex-direction:column;gap:2px}}
.crumb{{font-size:12px;color:#9C9A96;padding:4px 8px 8px}}
.crumb.in{{padding:12px 14px 6px}}
.crumb b{{color:#EDEDEB}}
.fr{{display:flex;align-items:center;gap:10px;height:36px;padding:0 10px;border-radius:6px;font-size:14px;color:#EDEDEB}}
.fr span{{margin-left:auto;font:600 12px 'Barlow Condensed',sans-serif;color:#9C9A96}}
.fr.on{{background:#3B1E1A;box-shadow:inset 3px 0 0 #E85A47}}
.pnf{{display:flex;align-items:center;gap:8px;padding:12px}}
.gd{{position:absolute;left:50%;top:40px;transform:translateX(-50%);width:460px;box-shadow:0 30px 80px rgba(0,0,0,.6);animation:rise 300ms {EASE} both}}
.gd .fr{{margin:0 6px}}
.pop{{position:absolute;left:50%;top:60px;transform:translateX(-50%);width:520px;box-shadow:0 30px 80px rgba(0,0,0,.6);animation:rise 300ms {EASE} both}}
.strip{{position:absolute;left:0;right:0;top:0;height:44px;display:flex;align-items:center;gap:10px;padding:0 6px 0 14px;border-radius:10px;border:1px solid #B8331F;background:#3B1E1A;font-size:13px;z-index:1}}
.strip+.sc-if .photos,.has-strip .photos{{top:56px}}
.cam{{position:absolute;inset:0}}
.cam-t{{font-size:20px;font-weight:700;margin:4px 0 12px}}
.slots{{display:grid;grid-template-columns:repeat(7,1fr);gap:8px}}
.slots i{{height:300px;border-radius:12px;border:1px solid #2F2D2B;background:#1A1917}}
.has-strip .cam{{top:56px}}
@keyframes rise{{from{{opacity:0;transform:translate(-50%,8px)}}to{{opacity:1;transform:translate(-50%,0)}}}}
.menu{{animation-name:menu}}
@keyframes menu{{from{{opacity:0;transform:translateY(6px)}}to{{opacity:1;transform:none}}}}
@keyframes lit{{0%{{background:#6A2A21}}100%{{background:#3B1E1A}}}}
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
.same{{border:1px solid #2A2826;border-radius:14px;padding:14px 16px;font-size:13px;line-height:21px;color:#9C9A96;background:#141311}}
.same b{{color:#EDEDEB}}
.same p{{margin:0 0 8px}}
.same p:last-child{{margin:0}}
@media (max-width:1300px){{.layout{{grid-template-columns:1fr}}}}
@media (prefers-reduced-motion: reduce){{.win *{{animation:none!important;transition:none!important}}}}
'''

    html = f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>드라이브 사진 폴더</title>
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
    <div><div class="eyebrow">PHOTOS · GOOGLE DRIVE · SIGN IN</div><h1 class="title">드라이브 사진 폴더<small>{{{{specD.title}}}} · {{{{specL.title}}}} · {{{{specR.title}}}}</small></h1></div>
    <p class="lede">사진 원본은 <b>Google 드라이브 폴더</b>에 두고 앱은 그 폴더를 읽어 색인한다(사진 파일은 올리지 않음). <b>Google 로 로그인</b>하면 계정에 남은 사진 폴더로 이어 간다. 장면을 고르고 창 안에서 [Google 로 계속]·[+]·[열기]를 눌러 본다.</p>
  </div>
  <div class="scenes"><sc-for list="{{{{scenes}}}}" as="s" hint-placeholder-count="4"><button type="button" class="scene {{{{s.cls}}}}" onClick="{{{{s.pick}}}}">{{{{s.t}}}}</button></sc-for></div>
  <div class="layout">
    <div class="win"><div class="chrome"><i></i><i></i><i></i></div>
      <div class="appbar"><span class="mk"></span><span class="dt"></span>카메라 없음<span class="sp"></span>
        <sc-if value="{{{{signedIn}}}}" hint-placeholder-val="{{{{ false }}}}"><span class="acct"><span class="gm">G</span>photo@example.com</span></sc-if>
        <sc-if value="{{{{signedOut}}}}" hint-placeholder-val="{{{{ true }}}}"><span class="acct">로그인</span></sc-if></div>
      <div class="ttl"><h2>{{{{tabTitle}}}}</h2></div>
      <div class="stage {{{{stageCls}}}}">
        <sc-if value="{{{{isLogin}}}}" hint-placeholder-val="{{{{ true }}}}"><div class="cam"><div class="cam-t">C1–C7</div><div class="slots">{''.join('<i></i>' for _ in range(7))}</div></div>{login}</sc-if>
        <sc-if value="{{{{isSources}}}}" hint-placeholder-val="{{{{ false }}}}">{sources}</sc-if>
        <sc-if value="{{{{isPicker}}}}" hint-placeholder-val="{{{{ false }}}}">{sources}<sc-if value="{{{{pickMac}}}}" hint-placeholder-val="{{{{ true }}}}">{picker_mac}</sc-if><sc-if value="{{{{pickApp}}}}" hint-placeholder-val="{{{{ false }}}}">{picker_app}</sc-if></sc-if>
        <sc-if value="{{{{isResume}}}}" hint-placeholder-val="{{{{ false }}}}">{resume}</sc-if>
      </div>
      <div class="nav"><span class="{{{{navCamera}}}}">카메라</span><span>레시피</span><span>세트</span><span class="{{{{navPhotos}}}}">사진</span></div>
    </div>
    <div class="rail">
      <div class="rplate"><div class="h">DRIVE<span>드라이브 읽는 방법</span></div>{chips('D')}{spec('D')}</div>
      <div class="rplate"><div class="h">SIGN IN<span>Google 단추 자리</span></div>{chips('L')}{spec('L')}</div>
      <div class="rplate"><div class="h">RECONNECT<span>로그인 뒤 다시 연결</span></div>{chips('R')}{spec('R')}</div>
      <div class="same"><p><b>모든 안에서 같은 것</b> · 사진 파일은 올리지 않는다. 계정에는 기기 목록과 사진 폴더 목록(이름, 보이는 경로, 사진 수, 마지막 색인)만 남는다. 경로의 홈 폴더는 ~ 로 바꿔 올린다.</p><p><b>다시 연결</b> · 맥의 폴더 허용과 휴대폰의 폴더 권한은 그 기기·그 설치에서만 쓸 수 있어, 새 기기나 다시 설치하면 기기 폴더는 한 번 다시 골라야 한다. 드라이브를 앱이 직접 읽으면(D2) 드라이브 폴더는 바로 이어진다.</p><p><b>권한</b> · 로그인할 때는 이름·이메일만, 드라이브 권한은 드라이브 폴더를 처음 고를 때 묻는다.</p></div>
    </div>
  </div>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":1100}}}}'>
const DATA = {data};
class Component extends DCLogic {{
  renderVals() {{
    const st = this.state || {{}};
    const scene = st.scene || 'login', d = st.d || 'D3', l = st.l || 'L1', r = st.r || 'R2', tick = st.tick || 0;
    const go = (patch) => this.setState({{ ...patch, tick: tick + 1 }});
    const app = d === 'D2';
    const isR1 = r === 'R1' && !st.later, isR3 = r === 'R3' && !st.goneToSources;
    const resumePhotos = r === 'R2' || st.goneToSources || (r === 'R1' && st.later);
    const pick = (k) => ({{ ...DATA.spec[k] }});
    return {{
      scenes: DATA.scenes.map((s) => ({{ ...s, cls: s.k === scene ? 'on' : '', pick: () => go({{ scene: s.k, menu: false, added: false, later: false, goneToSources: false }}) }})),
      isLogin: scene === 'login', isSources: scene === 'sources', isPicker: scene === 'picker', isResume: scene === 'resume',
      signedIn: scene !== 'login', signedOut: scene === 'login',
      tabTitle: scene === 'login' || (scene === 'resume' && !resumePhotos) ? '카메라' : '사진',
      navCamera: scene === 'login' || (scene === 'resume' && !resumePhotos) ? 'on' : '',
      navPhotos: [scene === 'login' || (scene === 'resume' && !resumePhotos) ? '' : 'on', scene === 'resume' && r === 'R2' ? 'badge' : ''].join(' '),
      stageCls: [isR3 && scene === 'resume' ? 'has-strip' : '', 't' + (tick % 2)].join(' '),
      isL1: l === 'L1', isL2: l === 'L2', gCls: l === 'L2' ? 'line' : '',
      signIn: () => go({{ scene: 'resume', later: false, goneToSources: false }}),
      menu: !!st.menu, added: !!st.added,
      addedWhere: app ? '내 드라이브 › 사진 › Fujifilm' : '~/Library/CloudStorage/GoogleDrive › 내 드라이브 › Fujifilm',
      toggleMenu: () => go({{ menu: !st.menu }}),
      pickLocal: () => go({{ menu: false }}),
      pickDrive: () => go({{ scene: 'picker', menu: false }}),
      pickMac: !app, pickApp: app,
      cancelPick: () => go({{ scene: 'sources' }}),
      usePick: () => go({{ scene: 'sources', added: true }}),
      isR1, isR3, onPhotos: scene === 'resume' && resumePhotos, onCamera: scene === 'resume' && !resumePhotos,
      driveLinked: app, driveLocal: !app, driveWhere: app ? '내 드라이브 › 사진 › Fujifilm' : '이 MAC · Google Drive 폴더',
      needCount: app ? 1 : 2,
      pickAgain: () => go({{ scene: 'picker' }}),
      later: () => go({{ later: true }}),
      toSources: () => go({{ goneToSources: true }}),
      specD: pick(d), specL: pick(l), specR: pick(r),
      modesD: DATA.modesD.map((o) => ({{ ...o, cls: [o.k === d ? 'on' : '', o.k === 'D3' ? 'rec' : ''].join(' '), pick: () => go({{ d: o.k }}) }})),
      modesL: DATA.modesL.map((o) => ({{ ...o, cls: [o.k === l ? 'on' : '', o.k === 'L1' ? 'rec' : ''].join(' '), pick: () => go({{ l: o.k, scene: 'login' }}) }})),
      modesR: DATA.modesR.map((o) => ({{ ...o, cls: [o.k === r ? 'on' : '', o.k === 'R2' ? 'rec' : ''].join(' '), pick: () => go({{ r: o.k, scene: 'resume', later: false, goneToSources: false }}) }})),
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
    with open(os.path.join(sys.argv[1], 'DriveSync.dc.html'), 'w') as f:
        f.write(html)
    print('ok', len(html))
