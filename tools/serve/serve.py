"""Serves build/web, gzipped, for trying the web build on this computer or the LAN.

usage: python3 tools/serve/serve.py [port] [--tls]
--tls needs build/dev-cert.pem and build/dev-key.pem. Browsers only run the game from localhost or over https.
"""
import functools, gzip, http.server, os, ssl, sys

BUILD = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../build'))
TYPES = {'html': 'text/html; charset=utf-8', 'js': 'text/javascript', 'wasm': 'application/wasm', 'png': 'image/png'}
SERVED = functools.lru_cache(maxsize=None)(lambda path, stamp: gzip.compress(open(path, 'rb').read(), 6))


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def do_GET(self):
        web = os.path.join(BUILD, 'web')
        path = os.path.realpath(os.path.join(web, self.path.split('?')[0].lstrip('/') or 'index.html'))
        found = path.startswith(os.path.realpath(web) + os.sep) and os.path.isfile(path)
        body = SERVED(path, os.path.getmtime(path)) if found else b''
        self.send_response(200 if found else 404)
        if found:
            self.send_header('Content-Type', TYPES.get(path.rsplit('.', 1)[-1], 'application/octet-stream'))
            self.send_header('Content-Encoding', 'gzip')
            self.send_header('Cache-Control', 'no-cache')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)


class Server(http.server.ThreadingHTTPServer):
    ctx = None

    def finish_request(self, request, address):      # TLS handshake in the worker thread, so one slow client blocks nobody
        request.settimeout(30)
        if self.ctx:
            request = self.ctx.wrap_socket(request, server_side=True)
        self.RequestHandlerClass(request, address, self)

    def handle_error(self, request, address):
        pass


ports = [a for a in sys.argv[1:] if a.isdigit()]
server = Server(('0.0.0.0', int(ports[0]) if ports else 8060), Handler)
if '--tls' in sys.argv:
    server.ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server.ctx.load_cert_chain(BUILD + '/dev-cert.pem', BUILD + '/dev-key.pem')
print('http%s://localhost:%d' % ('s' if server.ctx else '', server.server_port))
server.serve_forever()
