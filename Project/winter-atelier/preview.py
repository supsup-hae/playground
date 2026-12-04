"""Local preview against an explicitly configured rehearsal Supabase project."""
import os
from socketserver import ThreadingMixIn
from wsgiref.simple_server import make_server, WSGIServer, WSGIRequestHandler
from api.index import app
class Workers(ThreadingMixIn, WSGIServer):
    daemon_threads=True
class Quiet(WSGIRequestHandler):
    def log_message(self, *args):
        pass
if __name__=='__main__':
    port=int(os.environ.get('PORT','8765'))
    print(f'http://127.0.0.1:{port}/',flush=True)
    with make_server('127.0.0.1',port,app,Workers,Quiet) as server:server.serve_forever()
