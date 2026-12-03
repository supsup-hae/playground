"""Builds AccountLink.dc.html: linking an email account and a Google account
(decided 2026-12-03: "계정 잇기 필요"), drawn as the app does it.

Frames, all still (the motion is G5 from GoogleHandoff):
  account menu   email only / Google only / both
  LINK window    ready -> at Google (soft icon) -> linked; refused
  PASSWORD       a Google account's password: mail, then code and password
  unlink         the question before Google is unlinked
Only token values; Google's button is the B1 exception.
Usage:
    python3 tools/account_link.py <canvas dir> [<official G svg>]
"""
import os
import sys

from google_handoff import icon, official_g

ICON_EXTRA = {
    'link': '<path d="M136 72l14-14a40 40 0 0 1 56 56l-28 28a40 40 0 0 1-56 0M120 184l-14 14a40 40 0 0 1-56-56l28-28a40 40 0 0 1 56 0"/>',
    'linkbreak': '<path d="M136 72l14-14a40 40 0 0 1 56 56l-14 14M120 184l-14 14a40 40 0 0 1-56-56l14-14M56 40l16 24M200 216l-16-24M40 56l24 16M216 200l-24-16"/>',
    'password': '<path d="M48 56v144M88 128h-40M68 96l-20 32 20 32M168 128h48M200 96l16 32-16 32M120 112v32M104 120l32 16M136 120l-32 16"/>',
}


def ic(name, size=18):
    if name in ICON_EXTRA:
        return (f'<svg width="{size}" height="{size}" viewBox="0 0 256 256" aria-hidden="true" fill="none" '
                f'stroke="currentColor" stroke-width="16" stroke-linecap="round" stroke-linejoin="round">'
                f'{ICON_EXTRA[name]}</svg>')
    return icon(name, size)


CSS = """
*{box-sizing:border-box}
body{margin:0;background:#0B0A09;color:#EDEDEB;font-family:-apple-system,'Noto Sans KR',sans-serif}
.page{padding:48px 56px 64px}
.eyebrow{font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.18em;color:#8A8781}
h1{margin:6px 0 10px;font-size:30px;font-weight:700}
.lede{max-width:760px;font-size:14px;line-height:22px;color:#9C9A96;margin:0 0 32px}
.lede b{color:#EDEDEB;font-weight:600}
.row{display:flex;gap:32px;align-items:flex-start;flex-wrap:wrap;margin-bottom:48px}
.sec{font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.16em;color:#8A8781;margin:0 0 14px}
.cap{font-size:12px;color:#8A8781;margin:10px 0 0}
.cell{display:flex;flex-direction:column}
.bar{width:360px;height:52px;display:flex;align-items:center;justify-content:flex-end;gap:4px;padding:0 12px;border:1px solid #262523;border-radius:12px 12px 0 0;background:#131210;color:#9C9A96}
.bar .ic{width:40px;height:40px;display:grid;place-items:center;border-radius:8px}
.bar .ic.on{background:#201F1D;color:#EDEDEB}
.menu{width:260px;margin:4px 0 0 96px;background:#201F1D;border:1px solid #3B3936;border-radius:8px;padding:8px 0;box-shadow:0 12px 32px rgba(0,0,0,.45)}
.menu .who{padding:8px 16px 10px}
.menu .who b{display:block;font-size:14px;font-weight:600}
.menu .who span{font-size:12px;color:#8A8781}
.menu hr{border:0;border-top:1px solid #2F2D2B;margin:4px 0}
.menu .it{display:flex;align-items:center;gap:8px;height:40px;padding:0 16px;font-size:14px}
.menu .it.hi{background:#262523}
.win{width:360px;background:#0F0E0C;border:1px solid #262523;border-radius:16px;overflow:hidden}
.head{height:40px;display:flex;align-items:center;padding:0 8px 0 16px;border-bottom:1px solid #262523;font:700 14px 'Barlow Condensed',sans-serif;letter-spacing:.1em}
.head .lamp{width:8px;height:8px;border-radius:50%;background:#8A8781;margin-left:auto;margin-right:12px}
.head .lamp.red{background:#E85A47}.head .lamp.green{background:#4FA374}
.head .x{width:32px;height:32px;display:grid;place-items:center;color:#9C9A96}
.vf{position:relative;margin:8px;padding:24px 24px 16px}
.vf .c{position:absolute;width:12px;height:12px;border-color:#8A8781;border-style:solid}
.vf.red .c{border-color:#E85A47}.vf.green .c{border-color:#4FA374}
.c.tl{left:0;top:0;border-width:2px 0 0 2px}.c.tr{right:0;top:0;border-width:2px 2px 0 0}
.c.bl{left:0;bottom:0;border-width:0 0 2px 2px}.c.br{right:0;bottom:0;border-width:0 2px 2px 0}
.rd{display:flex;font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.16em;color:#8A8781;margin-bottom:12px}
.rd b{margin-left:auto;font-weight:700;color:#EDEDEB}
.rd b.red{color:#E85A47}.rd b.green{color:#4FA374}
.acct{display:flex;align-items:center;gap:8px;font-size:14px;color:#EDEDEB;margin-bottom:12px}
.acct svg{color:#9C9A96}
.gbtn{height:44px;display:flex;align-items:center;justify-content:center;gap:10px;background:#131214;border:1px solid #8E918F;border-radius:4px;color:#E3E3E3;font-size:14px;font-weight:500}
.hint{font-size:12px;color:#E85A47;margin-top:8px}
.ho{display:flex;flex-direction:column;align-items:center;gap:6px;padding:4px 0 8px}
.frame{position:relative;width:96px;height:96px;display:grid;place-items:center}
.frame .c{border-color:#E85A47}.frame.green .c{border-color:#4FA374}
.frame .soft{filter:blur(4px);opacity:.7}.frame .mid{filter:blur(2px);opacity:.85}
.ho b{font-size:15px;font-weight:600}.ho span{font-size:13px;color:#8A8781}
.field{height:48px;border-bottom:1px solid #5E5C59;display:flex;align-items:center;font-size:16px;color:#EDEDEB;margin-bottom:8px}
.field.off{color:#5E5C59}
.rules{display:flex;gap:12px;font-size:12px;color:#8A8781;margin:4px 0 8px}
.foot{display:flex;justify-content:flex-end;gap:8px;padding:0 16px 16px}
.b{height:44px;padding:0 18px;border-radius:999px;display:flex;align-items:center;font-size:14px}
.b.o{border:1px solid #3B3936;color:#EDEDEB}.b.f{background:#E6E3DD;color:#131210;font-weight:600}.b.dis{background:#262523;color:#5E5C59}
.dlg{width:320px;background:#201F1D;border:1px solid #3B3936;border-radius:16px;padding:24px}
.dlg h3{margin:0 0 12px;font-size:18px}.dlg p{margin:0 0 20px;font-size:14px;color:#9C9A96}
.dlg .acts{display:flex;justify-content:flex-end;gap:8px;font-size:14px;color:#EDEDEB}
.dlg .acts span{height:40px;padding:0 12px;display:flex;align-items:center}
.notes{max-width:760px;font-size:13px;line-height:21px;color:#9C9A96}
.notes b{color:#EDEDEB}
"""


def corners():
    return '<i class="c tl"></i><i class="c tr"></i><i class="c bl"></i><i class="c br"></i>'


def bar():
    return (f'<div class="bar"><span class="ic">{icon("cloud", 20)}</span>'
            f'<span class="ic on">{icon("user", 20)}</span></div>')


def menu(methods, items, hi):
    rows = ''.join(f'<div class="it{" hi" if i == hi else ""}">{ic(name)}{text}</div>'
                   for i, (name, text) in enumerate(items))
    return (f'<div class="menu"><div class="who"><b>me@example.com</b><span>{methods}</span></div>'
            f'<hr>{rows}</div>')


def window(head, lamp, vf_cls, label, read, read_cls, body, foot):
    return (f'<div class="win"><div class="head">{head}<i class="lamp {lamp}"></i>'
            f'<span class="x">{icon("x", 16)}</span></div>'
            f'<div class="vf {vf_cls}">{corners()}<div class="rd">{label}<b class="{read_cls}">{read}</b></div>{body}</div>'
            f'{foot}</div>')


def foot(*buttons):
    return '<div class="foot">' + ''.join(f'<span class="b {c}">{t}</span>' for c, t in buttons) + '</div>'


def build(g):
    gbtn = f'<div class="gbtn">{g}<span>Google 로 계속</span></div>'
    acct = f'<div class="acct">{icon("user", 20)}me@example.com</div>'

    def handoff(cls, frame_cls, title, note):
        return (f'<div class="ho"><div class="frame {frame_cls}">{corners()}'
                f'<span class="{cls}">{icon("user", 38)}</span></div><b>{title}</b><span>{note}</span></div>')

    menus = [
        ('이메일만', menu('이메일 계정', [('link', 'Google 계정 잇기'), ('signout', '로그아웃')], 0)),
        ('Google 만', menu('Google 계정', [('password', '비밀번호 만들기'), ('signout', '로그아웃')], 0)),
        ('둘 다 이어짐', menu('Google · 이메일로 로그인', [('linkbreak', 'Google 연결 끊기'), ('signout', '로그아웃')], 0)),
    ]
    link = [
        ('준비', window('LINK', '', '', 'GOOGLE ACCOUNT', 'READY', '', acct + gbtn, foot(('o', '닫기')))),
        ('Google 에서 로그인 중', window('LINK', 'red', '', 'GOOGLE ACCOUNT', 'LINKING', 'red',
                                   handoff('soft', '', 'Google 에서 로그인하세요', '끝나면 이 창으로 돌아옵니다'),
                                   foot(('o', '취소'), ('dis', '연결 중')))),
        ('이어짐', window('LINK', 'green', 'green', 'GOOGLE ACCOUNT', 'LINKED', 'green',
                       handoff('', 'green', '계정 이어짐', '이제 Google 로도 로그인됩니다'),
                       foot(('o', '취소'), ('dis', '이어짐')))),
        ('다른 계정의 Google', window('LINK', 'red', 'red', 'GOOGLE ACCOUNT', 'ERROR', 'red',
                                 acct + gbtn + '<div class="hint">이 Google 계정은 이미 다른 계정에 이어져 있습니다</div>',
                                 foot(('o', '닫기')))),
    ]
    password = [
        ('메일 보내기', window('PASSWORD', '', '', 'PASSWORD', 'READY', '',
                          '<div class="field off">me@example.com</div>',
                          foot(('o', '닫기'), ('f', '메일 보내기')))),
        ('코드와 새 비밀번호', window('PASSWORD', 'green', '', 'PASSWORD', 'MAIL SENT', 'green',
                               '<div class="field">메일의 코드</div><div class="field">새 비밀번호</div>'
                               '<div class="rules"><span>8자 이상</span><span>글자와 숫자</span></div>'
                               '<div class="field">새 비밀번호 확인</div>',
                               foot(('o', '메일 다시 보내기'), ('f', '비밀번호 만들기')))),
    ]
    unlink = ('<div class="dlg"><h3>Google 연결 끊기</h3><p>이메일과 비밀번호로는 그대로 로그인됩니다.</p>'
              '<div class="acts"><span>취소</span><span>연결 끊기</span></div></div>')

    def cells(items, top=''):
        return ''.join(f'<div class="cell">{top}{body}<p class="cap">{cap}</p></div>' for cap, body in items)

    page = f'''<div class="page">
  <div class="eyebrow">ACCOUNT · LINK</div>
  <h1>계정 잇기 (앱에 넣은 안, 2026-12-03)</h1>
  <p class="lede">같은 사람의 <b>이메일 계정</b>과 <b>Google 계정</b>이 따로 생기지 않게, 카메라 막대의 계정 아이콘 메뉴에서 잇는다.
  잇는 창은 로그인 창(V1)과 같고 머리만 <b>LINK</b>, 가운데는 Google 로그인 진행(G5·M2) 그대로다.
  Google 로 만든 계정은 <b>비밀번호 만들기</b>로 이메일 로그인을 더한다(비밀번호 재설정과 같은 메일 코드).</p>
  <p class="sec">계정 메뉴</p>
  <div class="row">{cells(menus, bar())}</div>
  <p class="sec">이메일 계정에 Google 잇기 (LINK)</p>
  <div class="row">{cells(link)}</div>
  <p class="sec">Google 계정에 비밀번호 만들기 (PASSWORD)</p>
  <div class="row">{cells(password)}<div class="cell">{unlink}<p class="cap">Google 연결 끊기 (둘 다 이어졌을 때만)</p></div></div>
  <div class="notes"><p><b>서버 설정</b> · Supabase 의 수동 계정 잇기(manual linking)를 켜야 한다. 꺼져 있으면 LINK 창에 "서버에서 계정 잇기가 꺼져 있습니다".</p>
  <p><b>Google 규정</b> · G 는 단추(B1) 안에만. 진행 표시 가운데는 계정 아이콘(M2).</p>
  <p><b>로그인 방법이 하나뿐</b>이면 끊기 항목이 없다. 서버도 마지막 방법은 끊지 않는다.</p></div>
</div>'''
    return f'''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>계정 잇기</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&amp;display=swap" rel="stylesheet">
<style>{CSS}</style>
</helmet>
{page}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1920,"height":1680}}}}'>
class Component extends DCLogic {{
  renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
'''


if __name__ == '__main__':
    g = official_g(sys.argv[2] if len(sys.argv) > 2 else None)
    html = build(g)
    with open(os.path.join(sys.argv[1], 'AccountLink.dc.html'), 'w') as f:
        f.write(html)
    print('ok', len(html))
