"""Dedicated preview only. Requires psql and WINTER_TEST_DSN with rehearsal migration privileges."""
import concurrent.futures, json, os, subprocess, uuid
dsn=os.environ['WINTER_TEST_DSN']
tree=str(uuid.uuid4())
def sql(text):
    result=subprocess.run(['psql','-X','-qAt','-v','ON_ERROR_STOP=1'],env={**os.environ,'PGDATABASE':dsn},input=text,text=True,capture_output=True,check=True)
    return result.stdout.strip()
def request(**p):
    payload=json.dumps(dict(tree=tree,ip=tree,**p)).replace("'","''")
    return json.loads(sql("select public.winter_request('"+payload+"'::jsonb);"))
def send(i,key='k'):
    return request(op='letter',role='guest',guest='tester'+str(i),fingerprint='test',data=dict(text='임시',name='익명',trim='gold',model=1,color='#e48390',requestKey=key))
try:
    assert request(op='create',role='owner',owner=str(uuid.uuid4()),invite_nonce='test',invite_digest='test',screen_nonce='test',screen_digest='test')['id']==tree
    with concurrent.futures.ThreadPoolExecutor(12) as executor:
        ids=[r['id'] for r in executor.map(lambda _:send(0),range(12))]
        assert len(set(ids))==1
        # Advance only the counter on this synthetic tree to the penultimate slot.
        sql(f"update winter.trees set used=199 where id='{tree}';")
        results=list(executor.map(send,range(1,13)))
        assert sum(r.get('ok',False) for r in results)==1
        assert sum(r.get('error')=='tree_limit' for r in results)==11
    assert sql(f"select used from winter.trees where id='{tree}'")=='200'
    print('동일 요청 12개 → 1통, 마지막 1자리 경쟁 → 1통')
finally:
    sql(f"delete from winter.trees where id='{tree}';")
