import http.server, threading, subprocess, tempfile, pathlib, socket, time, os
root=pathlib.Path(__file__).resolve().parents[1]
class Backend(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200); self.end_headers(); self.wfile.write(f'<h1>{self.server.provider} Web Server</h1>\n'.encode())
    def log_message(self,*args): pass
class Server(http.server.ThreadingHTTPServer):
    allow_reuse_address=True

def start(provider,port=0):
    s=Server(('127.0.0.1',port),Backend); s.provider=provider
    threading.Thread(target=s.serve_forever,daemon=True).start(); return s
servers=[start(n) for n in ['AWS','Azure','GCP']]
ports=[s.server_port for s in servers]
with socket.socket() as sock:
    sock.bind(('127.0.0.1',0)); listen=sock.getsockname()[1]
with tempfile.TemporaryDirectory() as td:
    t=pathlib.Path(td)
    conf=(root/'nginx/multicloud.conf.template').read_text()
    for key,port in zip(['AWS','AZURE','GCP'],ports): conf=conf.replace(f'__{key}_IP__:80',f'127.0.0.1:{port}')
    conf=conf.replace('listen 80 default_server;',f'listen 127.0.0.1:{listen} default_server;')
    # Isolated runtime, no host configuration modifications.
    (t/'nginx.conf').write_text(f'pid {t}/nginx.pid;\nerror_log {t}/error.log;\nworker_processes 1;\nevents {{ worker_connections 128; }}\nhttp {{ access_log off; client_body_temp_path {t}/body; proxy_temp_path {t}/proxy; fastcgi_temp_path {t}/fastcgi; uwsgi_temp_path {t}/uwsgi; scgi_temp_path {t}/scgi;\n'+conf+'\n}\n')
    cmd=['nginx','-p',td,'-c',str(t/'nginx.conf')]
    subprocess.run(cmd+['-t'],check=True)
    p=subprocess.Popen(cmd+['-g','daemon off;'])
    try:
        url=f'http://127.0.0.1:{listen}'
        for _ in range(50):
            if subprocess.run(['curl','-fsS','--max-time','1',url],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode==0: break
            time.sleep(.1)
        else: raise RuntimeError('NGINX did not start')
        def test(script,*args):
            r=subprocess.run(['bash',str(root/'scripts'/script),url,*args],capture_output=True,text=True,check=True)
            print(script, r.stdout.splitlines()[-2:],flush=True)
        test('test-loadbalancing.sh','30')
        servers[1].shutdown(); servers[1].server_close()
        test('test-failover.sh','azure','30')
        servers[1]=start('Azure',ports[1])
        time.sleep(31)
        test('test-loadbalancing.sh','30')
        # Verify failover checker fails when supposedly excluded provider is actually healthy.
        r=subprocess.run(['bash',str(root/'scripts/test-failover.sh'),url,'azure','9'],capture_output=True,text=True)
        assert r.returncode==1, r.stdout
        print('Negative assertion: PASS (healthy excluded provider detected)',flush=True)
    finally:
        p.terminate(); p.wait(timeout=5)
        for s in servers: s.shutdown(); s.server_close()
