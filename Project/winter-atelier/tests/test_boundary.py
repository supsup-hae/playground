"""WSGI boundary checks with only the downstream Auth/PostgREST transport replaced."""
import io,json,os,sys,unittest,uuid
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from api import index as app

class Boundary(unittest.TestCase):
 def setUp(self):
    self.origin='http://127.0.0.1:8765'
    self.a=str(uuid.uuid4());self.b=str(uuid.uuid4())
    self.addCleanup(patch.stopall)
    patch.dict(os.environ,{'APP_ORIGIN':self.origin,'WINTER_SECRET':'x'*36}).start()
    self.rpc=patch.object(app,'rpc',return_value={'ok':True,'version':'v'}).start()
 def req(self,path,body=None,cookie='',origin=None):
    data=b'' if body is None else json.dumps(body).encode()
    env=dict(REQUEST_METHOD='GET' if body is None else 'POST',PATH_INFO=path,HTTP_COOKIE=cookie,REMOTE_ADDR='127.0.0.1',HTTP_ORIGIN=self.origin if origin is None else origin,CONTENT_TYPE='application/json',CONTENT_LENGTH=str(len(data)))
    env['wsgi.input']=io.BytesIO(data);out=[]
    raw=b''.join(app.app(env,lambda status,h:out.extend([int(status[:3]),h])))
    return out[0],out[1],raw
 def test_links_and_scope(self):
    token=app.mac('invite',self.a,'n')
    base='/t/'+self.a
    code,h,raw=self.req(base+'/invite/#'+token)
    self.assertEqual(code,404)
    _,h,_=self.req(base+'/invite/')
    browser=next(v.split(';')[0] for k,v in h if k=='Set-Cookie')
    code,h,_=self.req(base+'/invite/redeem',{'code':token},browser)
    self.assertEqual(code,200)
    params=self.rpc.call_args.args[0];self.assertNotIn(token,str(params))
    join_cookie=next(v for k,v in h if k=='Set-Cookie' and v.startswith('winter_join='))
    self.assertIn('Path='+base+'/join;',join_cookie)
    guest=join_cookie.split(';')[0]
    for path,expected in [(base+'/join',200),(base+'/join/state',200),('/t/'+self.b+'/join/state',403),(base+'/screen/state',403),(base+'/manage/export',401),(base+'/join/export',405)]:
        self.assertEqual(self.req(path,cookie=guest)[0],expected,path)
    self.assertEqual(self.req(base+'/join/moderate',{'hidden':True},guest)[0],403)
    self.assertEqual(self.req(base+'/join/letter',{'text':'x'*4097},guest)[0],413)
    self.assertEqual(self.req(base+'/join/letter',{},guest,origin='https://other.invalid')[0],403)
    valid=dict(text='눈'*80,name='',color='#e48390',model=1,requestKey='f'*32)
    self.assertEqual(self.req(base+'/join/letter',valid,guest)[0],200)
    self.assertEqual(self.req(base+'/join/letter',dict(valid,text='눈'*81),guest)[0],400)
    self.assertEqual(self.req(base+'/join/letter',dict(valid,model=True),guest)[0],400)
    self.assertEqual(self.req(base+'/join/letter',dict(valid,requestKey=None),guest)[0],400)
    self.rpc.side_effect=app.Failure(429,retry=21)
    code,h,_=self.req(base+'/join/letter',valid,guest)
    self.assertEqual((code,dict(h)['Retry-After']),(429,'21'))
    self.assertIn('no-store',dict(h)['Cache-Control'])
    self.rpc.side_effect=None
    self.rpc.return_value={'version':'v'}
    status,h,_=self.req(base+'/screen-invite/redeem',{'code':token})
    self.assertEqual(status,200)
    self.assertTrue(any(k=='Set-Cookie' and 'Path='+base+'/screen;' in v for k,v in h))
 def test_login_and_preview(self):
    self.assertEqual(self.req('/create',{})[0],303)
    self.assertEqual(self.rpc.call_args.args[0]['op'],'guard')
    auth=patch.object(app,'auth',return_value={'id':str(uuid.uuid4()),'is_anonymous':True}).start()
    self.assertEqual(self.req('/create',{},'winter_auth=x')[0],403)
    auth.return_value={'app_metadata':{'provider':'google'},'email_confirmed_at':'now','id':str(uuid.uuid4())}
    request={'specialDate':app.seoul_today().isoformat()}
    self.assertEqual(self.req('/create',request,'winter_auth=x')[0],303)
    self.assertEqual(self.rpc.call_args.args[0]['op'],'create_for_day')
    self.assertNotIn('winter_auth',str(self.rpc.call_args.args[0]))
 def test_owner_deletes_tree_from_home(self):
    patch.object(app.Session,'user',return_value='owner-1').start()
    self.rpc.return_value={'trees':[{'id':self.a,'closes':None}]}
    code,_,raw=self.req('/',cookie='winter_auth=x')
    self.assertEqual(code,200)
    self.assertIn(('data-tree="'+self.a+'"').encode(),raw)
    self.assertIn(b"/manage/delete_tree",raw)
    self.rpc.return_value={'ok':True}
    self.assertEqual(self.req('/t/'+self.a+'/manage/delete_tree',{},'winter_auth=x')[0],200)
    params=self.rpc.call_args.args[0]
    self.assertEqual((params['op'],params['role'],params['tree'],params['owner']),('delete_tree','owner',self.a,'owner-1'))
    self.assertEqual(self.req('/t/'+self.a+'/manage/delete_tree',{},'winter_auth=x',origin='https://other.invalid')[0],403)
if __name__=='__main__':unittest.main()
