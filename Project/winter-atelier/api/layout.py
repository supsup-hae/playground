"""Presentation layer for the existing tree application. Authentication stays in index."""
import html
import os
import re
from pathlib import Path
from urllib.parse import parse_qs, urlsplit
from .index import app as tree_app

_DESK = b'<link rel="stylesheet" href="/atelier-snow-tools.css?v=keeper-20261209">'
_UI = b'<link rel="stylesheet" href="/atelier-ui.css?v=copy-20261208"><script src="/atelier-ui.js?v=copy-20261208" defer></script><link rel="stylesheet" href="/atelier-stamp.css?v=copy-20261208"><script src="/atelier-stamp.js?v=copy-20261208" defer></script><link rel="stylesheet" href="/atelier-journey.css?v=copy-20261208"><script src="/atelier-journey.js?v=copy-20261208" defer></script><link rel="stylesheet" href="/atelier-visit.css?v=name-20261208"><script src="/atelier-visit.js?v=dock-20261209" defer></script><link rel="stylesheet" href="/winter-illustrated.css?v=copy-20261208"><link rel="stylesheet" href="/winter-polish.css?v=copy-20261208"><link rel="stylesheet" href="/winter-letterpress.css?v=dock-20261209"><script src="/winter-letterpress.js?v=dock-20261209" defer></script><link rel="stylesheet" href="/winter-keeper.css?v=voice-20261208c"><script src="/winter-keeper.js?v=sound-20261216" defer></script><script src="/winter-sound.js?v=sound-20261216" defer></script>'
# Waiting feedback (styles and script in every page head, the loading sheet at the top of tree pages).
_WAIT, _WAIT_SHEET = (Path(__file__).resolve().parents[1] / 'assets' / 'winter-wait.html').read_bytes().split(b'<!--winter-wait-mark-->\n', 1)
_UI = _WAIT + _UI
_VIEWPORT = b'<meta name="viewport" content="width=device-width,initial-scale=1">'
_TREE = b'<html lang="ko" data-shared>'
_ROOT = b'<html lang="ko">'
_FOREST = (Path(__file__).resolve().parents[1] / 'assets' / 'winter-postcard.html').read_bytes()
_ENVELOPE = b"""<svg class="post-envelope" viewBox="0 0 180 113" aria-hidden="true" focusable="false">
<path class="post-trails" d="M12 78h25M5 89h23m8 0h12m-29 11h28"/>
<g class="post-mail"><rect class="post-mail-back" x="43" y="45" width="99" height="56" rx="6"/>
<path class="post-fold" d="M43 49l49-26 50 26"/>
<g class="post-slip"><rect x="57" y="23" width="71" height="56" rx="4"/><path d="M66 36h33m-33 10h49m-49 10h42"/><path class="post-slip-star" d="m118 31 1 3 3 1-3 1-1 3-1-3-3-1 3-1z"/></g>
<path class="post-pocket" d="M43 54l49 22 50-22v41a6 6 0 0 1-6 6H49a6 6 0 0 1-6-6z"/><path class="post-seam" d="m47 96 32-23m59 23-32-23"/>
<g class="post-seal"><circle cx="92" cy="75" r="9"/><path d="m89 75 2 2 4-5"/></g></g></svg>"""
_VIEW = {'': b'home', 'account': b'account', 'create': b'create'}

_NAV_TREE = re.compile(r't/[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}/(?:join|screen|manage|invite|screen-invite)/?')
_RECOVERY = {
    '401': ('트리 주인 확인이 필요해요', '트리 주인이라면 로그인해 주세요. 초대장을 받은 손님은 받은 QR이나 링크로 바로 들어올 수 있어요.'),
    '403': ('이 링크로는 들어갈 수 없어요', '받은 링크를 다시 열어 보세요. 그래도 열리지 않으면 트리 주인에게 새 링크를 부탁해 주세요.'),
    '404': ('트리를 찾을 수 없어요', '링크가 맞는지 살펴보시거나, 트리 주인에게 새 초대 링크를 부탁해 주세요.'),
    '410': ('이 트리는 마감되었어요', '이제 새 편지를 걸거나 상영할 수 없어요. 걸려 있던 편지가 궁금하다면 트리 주인에게 물어봐 주세요.'),
    '429': ('손님이 잠시 많이 모였어요', '조금 뒤에 받은 링크를 다시 열어 주세요.'),
    '503': ('잠시 연결이 끊겼어요', '잠시 뒤에 받은 링크를 다시 열어 주세요.'),
}

def _recovery_page(code):
    title, message = _RECOVERY[code]
    cta = '<div class="visit-links"><a href="/">처음으로</a>'
    if code == '401':
        cta += '<a href="/account">트리 주인 로그인</a>'
    cta += '</div>'
    return (f'''<!doctype html><html lang="ko" data-winter-ui="arrival"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} · 그날 밤에 만나요</title>''' + _UI.decode() + '<main id="visit-main" class="visit-recovery">' +
            _ENVELOPE.decode() + f'<p class="visit-kicker">그날 밤에 만나요</p><h1>{title}</h1><p>{message}</p>{cta}</main></html>').encode()

def _redirect_page(location):
    link = html.escape(location, quote=True)
    return ('''<!doctype html><html lang="ko" data-winter-ui="connecting"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>Google 로그인 중 · 그날 밤에 만나요</title>'''
        + _UI.decode() + '''<main>''' + _ENVELOPE.decode() + '''
<p class="winter-eyebrow">그날 밤에 만나요</p>
<h1>Google 로그인 화면으로 안내하고 있어요</h1>
<p role="status">잠시만 기다려 주세요. 곧 Google 로그인 화면이 열려요.</p>
<a class="winter-action" data-google-continue href="''' + link + '''" rel="noreferrer">Google로 바로 이동 <span aria-hidden="true">↗</span></a>
<a class="winter-back" href="/account">로그인 화면으로 돌아가기</a></main></html>''').encode()

def _google_destination(location):
    try:
        to = urlsplit(location)
        server = urlsplit(os.environ.get('SUPABASE_URL', ''))
        return (to.scheme == server.scheme == 'https' and bool(server.hostname)
                and to.netloc == server.netloc and to.path == '/auth/v1/authorize'
                and parse_qs(to.query).get('provider') == ['google'])
    except ValueError:
        return False

def app(environ, start_response):
    path = environ.get('PATH_INFO', '/')
    route = path.lstrip('/')
    if path in ('/api/layout', '/api/layout.py'):
        route = parse_qs(environ.get('QUERY_STRING', ''), keep_blank_values=True).get('route', [''])[0].lstrip('/')
        environ = {**environ, 'PATH_INFO': '/api/index'}
    response = []
    def capture(status, headers, exc_info=None):
        response[:] = status, headers, exc_info
    chunks = tree_app(environ, capture)
    status, headers, exc_info = response
    is_html = any(k.lower() == 'content-type' and v.lower().startswith('text/html') for k, v in headers)
    location = next((v for k, v in headers if k.lower() == 'location'), '')
    body = None
    if route == 'login' and environ.get('REQUEST_METHOD') == 'POST' and status.startswith('303 ') and _google_destination(location):
        body = _redirect_page(location)
        status = '200 OK'
        headers = [(k, v) for k, v in headers if k.lower() not in ('location', 'content-type')]
        headers.append(('Content-Type', 'text/html; charset=utf-8'))
    elif (environ.get('REQUEST_METHOD') == 'GET'
          and 'text/html' in environ.get('HTTP_ACCEPT', '').lower()
          and re.fullmatch(_NAV_TREE, route)
          and status[:3] in _RECOVERY):
        body = _recovery_page(status[:3])
        headers = [(k, v) for k, v in headers if k.lower() != 'content-type']
        headers.extend([('Content-Type', 'text/html; charset=utf-8'), ('Vary', 'Accept')])
    elif is_html:
        raw = b''.join(chunks)
        if _TREE in raw and route.startswith('t/'):
            body = raw.replace(_TREE, _TREE + _DESK + _UI, 1).replace(_VIEWPORT, _VIEWPORT + _WAIT_SHEET, 1)
        elif route in _VIEW and _ROOT in raw:
            marker = b'<html lang="ko" data-winter-ui="' + _VIEW[route] + b'">'
            body = raw.replace(_ROOT, marker + _UI, 1)
            if route == 'account':
                # Account is the only short document without a main landmark.
                # Keep the existing envelope and form inside it, so the common skip link works.
                body = body.replace(b'<h1>', b'<main id="visit-main" tabindex="-1">' + _ENVELOPE + b'<h1>', 1)
                body = body.replace(b'</html>', b'</main></html>', 1)
            if route == '':
                story = '<h1>편지를 걸어 두면,<br>그날 밤 불이 켜져요</h1>'.encode()
                body = re.sub(rb'<h1>[^<]+</h1>', lambda _: story, body, count=1)
                body = body.replace(b'</main>', _FOREST + b'</main>', 1)
        elif _ROOT in raw and route.startswith('t/') and route.rstrip('/').rsplit('/', 1)[-1] in ('invite', 'screen-invite'):
            body = raw.replace(_ROOT, b'<html lang="ko" data-winter-ui="arrival">' + _UI, 1)
        else:
            chunks = [raw]
    if body is not None:
        headers = [(k, v) for k, v in headers if k.lower() != 'content-length']
        headers.append(('Content-Length', str(len(body))))
        chunks = [body]
    start_response(status, headers, exc_info)
    return chunks
