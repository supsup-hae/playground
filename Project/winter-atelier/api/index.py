"""Vercel Python function. Production requires only the Python standard library."""
import base64
import hashlib
import hmac
import html
import json
import os
import re
import secrets
import sys
import uuid
from datetime import date, datetime, timedelta, timezone
from http import HTTPStatus
from http.cookies import SimpleCookie
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.parse import parse_qs, urlencode
from urllib.request import Request, urlopen
from options_winter import COLORS, METALS, OPTIONS

KST = timezone(timedelta(hours=9))
MAX_DAYS = 365

ASSETS = Path(__file__).resolve().parents[1] / "assets"
STATIC = {"atelier-font.css", "atelier-snow-tools.css", "atelier-qrcode.js", "atelier-snow.js", "atelier-scenery.js", "atelier-snow-tools.js"}
UUID = r"[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}"
ERRORS = {401:"트리 주인만 들어올 수 있어요. 먼저 로그인해 주세요.",403:"이 트리에 들어올 수 없어요. 트리 주인에게 새 초대 링크를 받아 주세요.",
          410:"이 트리는 편지 받기를 모두 마쳤어요.",429:"손님이 잠시 많이 모였어요. 조금 뒤에 다시 시도해 주세요.",503:"잠시 연결이 끊겼어요. 조금 뒤에 다시 시도해 주세요."}

class Failure(Exception):
    def __init__(self, status, error=None, retry=None, limit=None):
        self.limit = limit
        self.status, self.error, self.retry = status, error, retry

def compact(value):
    return json.dumps(value, ensure_ascii=False, separators=(',', ':'))

def mac(label, *values):
    key = os.environ["WINTER_SECRET"].encode()
    if len(key)<32: raise RuntimeError("configuration")
    return hmac.new(key,compact([label,*values]).encode(),hashlib.sha256).hexdigest()

def check_database_target():
    target = os.environ.get('VERCEL_ENV')
    if target not in ('preview', 'production'):
        if os.environ.get('VERCEL') and target != 'development':
            raise Failure(503, 'environment_unavailable')
        return
    preview = os.environ.get('WINTER_PREVIEW_REF', '')
    production = os.environ.get('WINTER_PRODUCTION_REF', '')
    expected = preview if target == 'preview' else production
    if (not re.fullmatch('[a-z0-9]{20}', production) or not re.fullmatch('[a-z0-9]{20}', expected) or
            preview == production or
            os.environ.get('SUPABASE_URL', '').rstrip('/') != 'https://' + expected + '.supabase.co'):
        raise Failure(503, 'environment_unavailable')

def upstream(path, key, payload=None, bearer=None):
    check_database_target()
    h = {"apikey":key, "Content-Type":"application/json"}
    if path == '/rest/v1/rpc/winter_request':
        credential = os.environ.get('WINTER_RELEASE_KEY', '')
        if not re.fullmatch('[a-f0-9]{64}', credential):
            raise Failure(503, 'environment_unavailable')
        h['X-Winter-Release'] = credential
    if bearer: h["Authorization"]="Bearer "+bearer
    req=Request(os.environ["SUPABASE_URL"].rstrip('/')+path, headers=h,
                data=compact(payload).encode() if payload is not None else None)
    try:
        with urlopen(req, timeout=9) as response:
            raw=response.read()
            return json.loads(raw) if raw else {}
    except HTTPError as e:
        if path.startswith('/auth/') and e.code in (400,401,403,422,429):
            raise Failure(429 if e.code==429 else 401, retry=e.headers.get("Retry-After") if e.code==429 else None) from None
        raise Failure(503) from None
    except (URLError, TimeoutError):
        raise Failure(503) from None

def rpc(params):
    key=os.environ["SUPABASE_SERVER_KEY"]
    value=upstream('/rest/v1/rpc/winter_request',key,{"p":params},key if key.startswith('eyJ') else None)
    if 'status' in value: raise Failure(value['status'],value.get('error'),value.get('retry'),value.get('limit'))
    return value

def auth(path, payload=None, bearer=None):
    return upstream('/auth/v1/'+path,os.environ["SUPABASE_PUBLISHABLE_KEY"],payload,bearer)

def google_owner(user):
    metadata = user.get('app_metadata') or {}
    providers = metadata.get('providers') or []
    return (not user.get('is_anonymous') and user.get('email_confirmed_at') and
            (metadata.get('provider') == 'google' or 'google' in providers))

def new_links(tree, kinds=('invite','screen')):
    values={}
    for kind in kinds:
        nonce=secrets.token_hex(16)
        code=mac(kind,tree,nonce)
        values[kind+'_nonce']=nonce
        values[kind+'_digest']=mac('verify',code)
    return values

NAME_MAX=20

def tree_name(value):
    # The tree's own name: optional, one line, up to NAME_MAX characters. Empty means no name.
    if value is None:return ''
    if not isinstance(value,str):raise ValueError('tree_name')
    name=' '.join(value.split())
    if len(name)>NAME_MAX or re.search(r'[\x00-\x1f\x7f]',name):raise ValueError('tree_name')
    return name

def validate(op,d):
    if op=='rename':return dict(name=tree_name(d.get('name')))
    if op=='letter':
        note=d['text'].strip();name=d.get('name','').strip() or '익명'
        if '\0' in note+name: raise ValueError
        (note+name).encode('utf-8')
        if not 0<len(note)<=80 or len(name)>24 or type(d['model']) is not int or d['model'] not in range(7) or d['color'] not in COLORS or d.get('trim','gold') not in METALS:raise ValueError
        if d.get('twig') is not None and (type(d['twig']) is not int or not 0<=d['twig']<65536):raise ValueError
        if not re.fullmatch('[0-9a-f]{32}',d['requestKey']):raise ValueError
        return dict(text=note,name=name,model=d['model'],color=d['color'],trim=d.get('trim','gold'),twig=d.get('twig'),requestKey=d['requestKey'])
    if op=='moderate' and (type(d['hidden']) is not bool or type(d['id']) is not int):raise ValueError
    if op=='settings' and d['value'] not in OPTIONS[d['key']]:raise ValueError
    if op=='publish' and d.get('first') is not None and type(d['first']) is not int:raise ValueError
    if op=='control' and (d['command'] not in ('pause','resume','next') or type(d['seq']) is not int):raise ValueError
    return d

class Session:
    def __init__(self,env):
        self.env=env
        self.jar=SimpleCookie()
        self.jar.load(env.get('HTTP_COOKIE',''))
        self.headers=[]
        self.origin=os.environ["APP_ORIGIN"].rstrip('/')
        is_local=self.origin.startswith(('http://localhost:', 'http://127.0.0.1:'))
        if not self.origin.startswith('https://') and not is_local:raise RuntimeError('origin')
        self.allowed_origins={self.origin}
        if os.environ.get('VERCEL_ENV')=='preview':
            for key in ('VERCEL_URL','VERCEL_BRANCH_URL'):
                host=os.environ.get(key,'')
                if re.fullmatch(r'[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.vercel\.app',host):
                    self.allowed_origins.add('https://'+host)
        self.flags='; HttpOnly; SameSite=Lax'+('' if is_local else '; Secure')
        # Vercel replaces x-vercel-forwarded-for at the edge. Local adapters use their peer.
        ip=env.get('HTTP_X_VERCEL_FORWARDED_FOR','') if os.environ.get('VERCEL') else env.get('REMOTE_ADDR','')
        self.ip=mac('network',ip.split(',')[0].strip() or 'unknown')
    def get(self,k):
        return self.jar[k].value if k in self.jar else ''
    def cookie(self,k,v,path='/',age=3600*24*370):
        self.headers.append(('Set-Cookie',f'{k}={v}; Path={path}; Max-Age={int(age)}'+self.flags))
    def signed(self,label,tree,value):
        return value+'.'+mac(label,tree,value)
    def verify(self,label,tree,value):
        raw,_,sig=value.rpartition('.')
        return raw if raw and hmac.compare_digest(sig,mac(label,tree,raw)) else ''
    def browser(self):
        ident=self.verify('browser','',self.get('winter_browser'))
        if not ident:
            ident=secrets.token_hex(20)
            self.cookie('winter_browser',self.signed('browser','',ident))
        return ident
    def tokens(self,result):
        self.cookie('winter_auth',result['access_token'],age=2592000)
        self.cookie('winter_refresh',result['refresh_token'],age=2592000)
    def user(self):
        token=self.get('winter_auth')
        if not token: raise Failure(401)
        try: user=auth('user',bearer=token)
        except Failure as e:
            refresh=self.get('winter_refresh')
            if e.status!=401 or not refresh:raise
            result=auth('token?grant_type=refresh_token',{'refresh_token':refresh})
            self.tokens(result);user=auth('user',bearer=result['access_token'])
        if not google_owner(user):raise Failure(403)
        return str(uuid.UUID(user['id']))

def document(body):
    return '<!doctype html><html lang="ko"><meta charset=utf-8><meta name=viewport content="width=device-width,initial-scale=1"><title>그날 밤에 만나요</title><style>body{font:17px/1.6 system-ui;background:#17120f;color:#f4e3c9;max-width:37rem;margin:12vh auto;padding:1rem}a,button{color:#f2c889}button,input{font:inherit;padding:.55em}button{background:#3a2a1c;border:1px solid #ad8c65;border-radius:8px;cursor:pointer}label{display:block;margin:.6em 0}input{max-width:92%}</style>'+body+'</html>'

def landing(kind, base):
    label='상영 화면으로 가는 중' if kind=='screen' else '트리로 가는 중'
    status='상영 링크를 확인하고 있어요…' if kind=='screen' else '초대장의 봉인을 확인하고 있어요…'
    return document('<base href="'+base+'"><main><h1>'+label+'</h1><p role=status>'+status+'</p></main>'+"""
<script>(async()=>{
 const code=location.hash.slice(1);history.replaceState(null,'',location.pathname);
 const destination='../'+(document.baseURI.endsWith('/screen-invite/')?'screen':'join');
 if(!code){location.replace(new URL(destination,document.baseURI));return}
 try{const r=await fetch('redeem',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({code})});
 if(r.ok){location.replace(new URL(destination,document.baseURI));return}
 document.querySelector('p').textContent=r.status===410?'이 트리는 편지 받기를 모두 마쳤어요.':r.status===429?'손님이 한꺼번에 많이 찾아왔어요. 잠시 숨을 고른 뒤 받은 링크를 다시 열어 주세요.':'이 초대 링크는 쓸 수 없어요. 트리 주인에게 새 초대 링크를 받아 주세요.';
 }catch{document.querySelector('p').textContent='눈길에서 연결이 잠시 끊겼어요. 받은 링크를 다시 열어 주세요.'}
})();</script>""")

def seoul_today():
    return datetime.now(KST).date()

def special_date(value, today):
    if not isinstance(value,str) or not re.fullmatch(r'[0-9]{4}-[0-9]{2}-[0-9]{2}',value):
        raise ValueError('special_date')
    selected=date.fromisoformat(value)
    if not today<=selected<=today+timedelta(days=MAX_DAYS):
        raise ValueError('special_date')
    return selected

def create_form(today, error=None, name=''):
    message={'date':'<p role="alert">오늘부터 1년 사이의 날짜 중에서 골라 주세요.</p>','name':f'<p role="alert">트리 이름은 {NAME_MAX}자까지 쓸 수 있어요.</p>'}.get(error,'')
    return document('<main><a href="/">← 처음으로</a><h1>트리에 불을 켤 날을 정해요</h1>'
                    '<p>송년회나 크리스마스 파티처럼 다 같이 모이는 밤으로 골라 보세요.</p>'
                    +message+f'<form method="post" action="/create"><label for="special-date">불 켜는 날 (한국 시간)</label>'
                    f'<input id="special-date" name="specialDate" type="date" required min="{today}" '
                    f'max="{today+timedelta(days=MAX_DAYS)}" value="{today+timedelta(days=7)}">'
                    '<p>정한 날 다음 날 아침 6시(한국 시간)까지 편지를 모으고 불을 켤 수 있어요. 마감 뒤에도 30일 동안 편지를 파일로 저장해 간직할 수 있어요.</p>'
                    f'<label for="tree-name">트리 이름 (안 써도 돼요)</label><input id="tree-name" name="treeName" maxlength="{NAME_MAX}" '
                    f'placeholder="예: 우리 팀 송년회" autocomplete="off" value="{html.escape(name)}">'
                    '<button>트리 만들기</button></form></main>')

# Owners delete a tree from the home list too, not only from the folded panel on the manage page.
TREE_DELETE="""<script>document.querySelector('#my-trees')?.addEventListener('click',async e=>{
 const b=e.target.closest('.tree-delete');if(!b||b.disabled)return;
 if(!confirm('이 트리와 가지에 걸린 편지를 모두 지우고 작별할까요? 한 번 지우면 되돌릴 수 없으니, 간직할 편지는 먼저 파일로 저장해 두세요.'))return;
 const done=window.winterWait?window.winterWait.busy(b,'지우는 중'):()=>{};
 b.disabled=true;
 try{const r=await fetch('/t/'+b.dataset.tree+'/manage/delete_tree',{method:'POST',headers:{'Content-Type':'application/json'},body:'{}',credentials:'same-origin'});
  if(!r.ok)throw r.status;const list=b.closest('ul');b.closest('li').remove();
  if(!list.children.length)list.insertAdjacentHTML('afterend','<p>트리를 고이 정리했어요.</p>');
 }catch{done();b.disabled=false;b.textContent='지우지 못했어요 · 다시 눌러 주세요'}
});</script>"""

def closing_label(closes):
    try:
        dt=datetime.fromisoformat(closes).astimezone(KST)
        # Trees made before 2026-12-08 close at midnight: show that as the evening before.
        if (dt.hour,dt.minute,dt.second)==(0,0,0):
            day=dt-timedelta(days=1);clock='밤 12시'
        else:
            day=dt;clock=('오전 ' if dt.hour<12 else '오후 ')+f'{dt.hour%12 or 12}시'+(f' {dt.minute}분' if dt.minute else '')
        stamp=f'{day.year}년 {day.month}월 {day.day}일 {clock}'
        return f' · 마감됨 ({stamp})' if dt<=datetime.now(KST) else f' · 편지 마감 {stamp}'
    except (ValueError,TypeError):
        return ''

def dispatch(s):
    env=s.env;method=env['REQUEST_METHOD'];path=env['PATH_INFO']
    # A rewrite may preserve the public path or deliver the internal function path.
    if path in ('/api/index','/api/index.py'):
        path='/'+parse_qs(env.get('QUERY_STRING','')).get('route',[''])[0].lstrip('/')
    post=method=='POST'
    if method not in ('GET','POST'):raise Failure(405)
    data={}
    if post:
        if env.get('HTTP_ORIGIN') not in s.allowed_origins:raise Failure(403)
        try:length=int(env.get('CONTENT_LENGTH') or '0')
        except ValueError:raise Failure(400)
        if length>4096:raise Failure(413)
        if length<0:raise Failure(400)
        raw=env['wsgi.input'].read(length).decode('utf-8')
        if env.get('CONTENT_TYPE','').split(';')[0]=='application/json':
            data=json.loads(raw)
        else:data={k:v[0] for k,v in parse_qs(raw).items()}
        if not isinstance(data,dict):raise Failure(400)
    def ret(v,status=200,kind='application/json'):
        return status,kind,v if isinstance(v,str) else compact(v)
    def go(url):
        s.headers.append(('Location',url));return ret('',303,'text/plain')
    def call(op,**params):
        return rpc(dict(op=op,ip=s.ip,**params))
    if not post and path[1:] in STATIC:
        name=path[1:];return ret((ASSETS.parent/'public'/name).read_text(),kind='text/css' if name.endswith('.css') else 'application/javascript')
    if not post and path=='/':
        home=(ASSETS/'atelier-home.html').read_text()
        if s.get('winter_auth'):
            try:
                result=call('list',owner=s.user())
                forms='<section id="my-trees"><h2>내 트리</h2><ul>'+''.join('<li><a href="/t/'+r['id']+'/manage">'+html.escape(r.get('name') or '내 트리 · '+r['id'][:8])+'</a>'+closing_label(r.get('closes'))+' · <a href="/t/'+r['id']+'/manage/export">편지 파일로 저장</a> <button type="button" class="tree-delete" data-tree="'+html.escape(r['id'])+'">트리 지우기</button></li>' for r in result['trees'])+'</ul></section>'+TREE_DELETE+'<form action="/logout" method="post"><button>로그아웃</button></form>'
                before, account = home.split('<!--account:start-->',1)
                home = before + forms + account.split('<!--account:end-->',1)[1]
            except Failure as e:
                if e.status!=401:raise
        return ret(home,kind='text/html')
    if path=='/account' and not post:
        query=parse_qs(env.get('QUERY_STRING',''),keep_blank_values=True)
        if 'code' in query or 'error' in query:
            verifier=s.verify('oauth-google',s.origin,s.get('winter_pkce'))
            s.cookie('winter_pkce','',path='/account',age=0)
            codes=query.get('code',[])
            if 'error' in query or not re.fullmatch(r'[A-Za-z0-9_-]{43}',verifier) or len(codes)!=1 or not re.fullmatch(r'[A-Za-z0-9_-]{1,256}',codes[0]):
                return go('/account?login_error=1')
            try:
                result=auth('token?grant_type=pkce',{'auth_code':codes[0],'code_verifier':verifier})
                user=result.get('user') or {}
                if not google_owner(user):
                    return go('/account?login_error=1')
                s.tokens(result)
            except Failure:
                return go('/account?login_error=1')
            return go('/')
        message='<p role="alert">로그인을 마무리하지 못했어요. 다시 한 번 시도해 주세요.</p>' if 'login_error' in query else ''
        return ret(document('<h1>트리 주인 로그인</h1><p>크리스마스 트리를 만들려면 Google 계정으로 로그인해 주세요. 초대장을 받은 손님은 로그인 없이 QR만으로 바로 들어올 수 있어요.</p>'+message+'<form method="post" action="/login"><button>Google로 계속하기</button></form>'),kind='text/html')
    if post and path=='/login':
        if env.get('HTTP_ORIGIN')!=s.origin:
            return go(s.origin+'/account')
        call('guard')
        verifier=secrets.token_urlsafe(32)
        challenge=base64.urlsafe_b64encode(hashlib.sha256(verifier.encode('ascii')).digest()).rstrip(b'=').decode('ascii')
        s.cookie('winter_pkce',s.signed('oauth-google',s.origin,verifier),path='/account',age=600)
        params={'provider':'google','redirect_to':s.origin+'/account','code_challenge':challenge,'code_challenge_method':'s256','scopes':'openid email profile'}
        return go(os.environ['SUPABASE_URL'].rstrip('/')+'/auth/v1/authorize?'+urlencode(params))
    if path=='/logout' and post:
        if s.get('winter_auth'):
            try:auth('logout?scope=local',{},s.get('winter_auth'))
            except Failure as e:
                if e.status!=401:raise
        for k in ('winter_auth','winter_refresh'):s.cookie(k,'',age=0)
        return go('/')
    if path=='/create':
        if not (s.get('winter_auth') or s.get('winter_refresh')):
            if post:call('guard')
            return go('/account')
        try:uid=s.user()
        except Failure as e:
            if e.status==401:return go('/account')
            raise
        today=seoul_today()
        if not post:return ret(create_form(today),kind='text/html')
        raw_name=data.get('treeName') if isinstance(data.get('treeName'),str) else ''
        try:name=tree_name(raw_name)
        except ValueError:return ret(create_form(today,error='name',name=raw_name[:NAME_MAX]),400,'text/html')
        try:selected=special_date(data.get('specialDate'),today)
        except ValueError:return ret(create_form(today,error='date',name=name),400,'text/html')
        tree=str(uuid.uuid4())
        try:
            call('create_for_day',owner=uid,tree=tree,data={'specialDate':selected.isoformat(),'name':name},**new_links(tree))
        except Failure as exc:
            if exc.error not in ('daily_limit','active_limit','creation_paused'):
                raise
            if exc.error=='daily_limit':
                title=f'오늘은 트리를 최대 {exc.limit}그루까지 세울 수 있어요.' if type(exc.limit) is int else '오늘 세울 수 있는 트리를 모두 세웠어요.'
            else:
                title='지금 열어 둘 수 있는 트리가 가득 찼어요.' if exc.error=='active_limit' else '지금은 잠시 새 트리를 만들 수 없어요.'
            return ret(document('<main><h1>'+title+'</h1><a href="/#my-trees">내 트리 목록으로</a></main>'),exc.status,'text/html')
        return go('/t/'+tree+'/manage')
    match=re.fullmatch(r'/t/('+UUID+r')/(invite|screen-invite|manage|join|screen)(?:/([a-z_]*))?/?',path)
    if not match:raise Failure(404)
    tree,surface,action=match.groups();action=action or '';prefix='/t/'+tree+'/'
    if surface in ('invite','screen-invite'):
        kind='invite' if surface=='invite' else 'screen'
        if not post and not action:
            call('guard');s.browser();return ret(landing(kind,prefix+surface+'/'),kind='text/html')
        if not post or action!='redeem':raise Failure(405)
        code=data.get('code','')
        if not isinstance(code,str) or not re.fullmatch('[a-f0-9]{64}',code):
            call('guard');raise Failure(403)
        receipt=call('exchange',tree=tree,role='exchange',digest=mac('verify',code),data={'kind':kind})
        if kind=='invite':
            s.cookie('winter_join',s.signed('join-v2',tree,s.browser()+':'+receipt['version']),prefix+'join')
        else:s.cookie('winter_screen',s.signed('screen-session',tree,receipt['version']),prefix+'screen')
        return ret({'ok':True})
    if surface=='manage':
        if not s.get('winter_auth') and not action and not post:return go('/account')
        uid=s.user();ctx=dict(role='owner',owner=uid,guest=mac('author',tree,uid))
    elif surface=='join':
        credential=s.verify('join-v2',tree,s.get('winter_join'))
        sid,_,version=credential.partition(':')
        if not (sid and version):call('guard');raise Failure(403)
        ctx=dict(role='guest',guest=mac('guest',tree,sid),version=version)
    else:
        version=s.verify('screen-session',tree,s.get('winter_screen'))
        if not version:call('guard');raise Failure(403)
        ctx=dict(role='screen',version=version)
    if not post:
        if action=='export' and surface=='manage':
            result=call('export',tree=tree,**ctx)
            s.headers.append(('Content-Disposition','attachment; filename="winter-letters.json"'))
            return ret(result)
        if action not in ('','state'):raise Failure(405)
        state=call('state',tree=tree,**ctx)
        if surface=='manage':
            for kind,target in [('invite','joinPath'),('screen','screenPath')]:
                nonce=state.pop(kind+'_nonce')
                state[target]=prefix+('invite' if kind=='invite' else 'screen-invite')+'#'+mac(kind,tree,nonce)
            if not state.pop('invite_on'):state['joinPath']=None
        if action:return ret(state)
        page=(ASSETS/'solstice-atelier.html').read_text().replace('<html lang="ko">','<html lang="ko" data-shared>',1)
        page=page.replace('<meta charset=', '<base href="'+prefix+surface+'/"><meta charset=',1)
        for name in STATIC:page=page.replace('"'+name+'"','"/'+name+'"')
        if state.get('name'):
            name=html.escape(state['name'])
            page=page.replace('<title>그날 밤에 만나요 · 크리스마스 트리</title>','<title>'+name+' · 그날 밤에 만나요</title>',1)
            page=page.replace('<section class="await-light" hidden><small>그날 밤에 만나요</small>','<section class="await-light" hidden><small>'+name+'</small>',1)
        boot=json.dumps(state,ensure_ascii=True).replace('<',r'\u003c')
        return ret(page.replace('<script>','<script>window.atelierState='+boot+';</script><script>',1),kind='text/html')
    if surface=='screen' or surface=='join' and action not in ('letter','report'):raise Failure(403)
    if action not in ('letter','rename','moderate','publish','settings','control','rotate','screen_rotate','disable','close','report','ack_report','delete_tree'):raise Failure(405)
    data=validate(action,data)
    if action=='letter':ctx['fingerprint']=mac('payload',compact(data))
    if action in ('rotate','screen_rotate'):ctx.update(new_links(tree,('invite' if action=='rotate' else 'screen',)))
    return ret(call(action,tree=tree,data=data,**ctx))

def app(environ,start_response):
    # Native same-origin form submissions must preserve their Origin header.
    # Cross-origin referrers remain suppressed, and null origins remain denied.
    headers=[('Cache-Control','private, no-store, max-age=0'),('Vercel-CDN-Cache-Control','no-store'),
             ('Referrer-Policy','same-origin'),('X-Content-Type-Options','nosniff'),('Vary','Cookie')]
    try:
        session=Session(environ)
        try:status,kind,body=dispatch(session)
        finally:headers.extend(session.headers)
    except Failure as e:
        status,kind,body=e.status,'application/json',compact({'error':e.error or ERRORS.get(e.status,'잠시 처리하지 못했어요. 다시 한 번 시도해 주세요.')})
        if status==429:headers.append(('Retry-After',str(e.retry or 60)))
    except (ValueError,KeyError,TypeError,AttributeError,UnicodeError):
        status,kind,body=400,'application/json','{"error":"invalid_request"}'
    except Exception:
        status,kind,body=503,'application/json','{"error":"temporarily_unavailable"}'
    if status>=500 or status==429:
        # Aggregate alerts by status. Never log URLs, headers, payloads or upstream exceptions.
        print(compact({'event':'winter_request_error','status':status}),file=sys.stderr)
    raw=body.encode()
    start_response(f'{status} {HTTPStatus(status).phrase}',headers+[('Content-Type',kind+'; charset=utf-8'),('Content-Length',str(len(raw)))])
    return [raw]
