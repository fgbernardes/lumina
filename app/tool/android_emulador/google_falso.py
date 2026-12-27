"""Uma conta Google a fingir, entre a app e o Supabase local.

O Supabase não deixa trocar o endereço do Google. Por isso esta porta passa tudo
ao Supabase tal e qual, menos uma palavra: quando a app pede `provider=google`,
o Supabase recebe `provider=keycloak`, um fornecedor igual por dentro (OAuth 2)
que aceita outro endereço, o desta página. Tudo o resto é verdadeiro: o botão, o
navegador, o toque, os redirecionamentos e a troca do código pela sessão.
"""

import json
import threading
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

SUPABASE = "http://127.0.0.1:54321"
PORTA = 54400
# Endereço da máquina visto do contentor do Supabase e do Android simulado.
URL = f"http://172.17.0.1:{PORTA}/google"
OIDC = "/google/protocol/openid-connect/"
EMAIL = "convidado.google@example.com"
BOTAO = "Usar a conta a fingir"


class SemSeguir(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *_):
        return None


ABRE = urllib.request.build_opener(SemSeguir).open


class Pedido(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def responde(self, estado, corpo, cabecalhos):
        self.send_response(estado)
        for nome, valor in cabecalhos:
            self.send_header(nome, valor)
        self.send_header("Content-Length", str(len(corpo)))
        self.end_headers()
        self.wfile.write(corpo)

    def json(self, valor):
        corpo = json.dumps(valor).encode()
        self.responde(200, corpo, [("Content-Type", "application/json")])

    def pagina(self, consulta):
        volta = urllib.parse.urlencode(
            {"code": "codigo-falso", "state": consulta["state"][0]}
        )
        corpo = (
            "<!doctype html><meta name=viewport content='width=device-width'>"
            "<title>Google a fingir</title><h1>Google a fingir</h1>"
            f"<p><a href='{consulta['redirect_uri'][0]}?{volta}' "
            "style='display:block;padding:24px;border:1px solid'>"
            f"{BOTAO}</a>"
        )
        self.responde(
            200, corpo.encode(), [("Content-Type", "text/html; charset=utf-8")]
        )

    def passa(self, corpo):
        caminho = self.path
        if caminho.startswith("/auth/v1/authorize?"):
            caminho = caminho.replace("provider=google", "provider=keycloak")
        cabecalhos = {
            n: v
            for n, v in self.headers.items()
            if n.lower() not in ("connection", "content-length", "accept-encoding")
        }
        pedido = urllib.request.Request(
            SUPABASE + caminho, corpo, cabecalhos, method=self.command
        )
        try:
            resposta = ABRE(pedido, timeout=30)
        except urllib.error.HTTPError as e:
            resposta = e
        with resposta:
            fora = ("connection", "content-length", "transfer-encoding")
            self.responde(
                resposta.status,
                resposta.read(),
                [(n, v) for n, v in resposta.headers.items() if n.lower() not in fora],
            )

    def trata(self):
        corpo = self.rfile.read(int(self.headers.get("Content-Length") or 0)) or None
        endereco = urllib.parse.urlsplit(self.path)
        if endereco.path == OIDC + "auth":
            self.pagina(urllib.parse.parse_qs(endereco.query))
        elif endereco.path == OIDC + "token":
            self.json({"access_token": "falso", "token_type": "bearer"})
        elif endereco.path == OIDC + "userinfo":
            self.json(
                {
                    "sub": "google-falso-1",
                    "name": "Convidado do Google",
                    "email": EMAIL,
                    "email_verified": True,
                }
            )
        else:
            self.passa(corpo)

    do_GET = do_POST = do_PATCH = do_PUT = do_DELETE = do_HEAD = trata


def arranca():
    servidor = ThreadingHTTPServer(("0.0.0.0", PORTA), Pedido)
    threading.Thread(target=servidor.serve_forever, daemon=True).start()


def contas_criadas(servico):
    """Emails das contas do Supabase local que entraram por esta página."""
    pedido = urllib.request.Request(
        SUPABASE + "/auth/v1/admin/users",
        headers={"apikey": servico, "Authorization": f"Bearer {servico}"},
    )
    with urllib.request.urlopen(pedido, timeout=30) as r:
        contas = json.load(r)["users"]
    return [c["email"] for c in contas if c["app_metadata"]["provider"] == "keycloak"]
