"""Percorre a app instalada num Android simulado, como uma pessoa faria.

Convite sem sessão, conta nova, confirmação por email que volta à app, entrada
no espaço e sessão mantida ao fechar e abrir. Depois o mesmo com o Google, que
aqui é uma página a fingir (ver google_falso.py).
Uso: testar.py <apk>. Precisa de adb, do Supabase local e de dados.json.
"""

import html
import json
import re
import sys
import time
import urllib.error
import urllib.request

import google_falso
from simulador import (
    APP,
    AQUI,
    RETORNO,
    abre,
    abre_app,
    adb,
    captura,
    corre,
    espera,
    espera_campos,
    espera_navegador,
    instala,
    passo,
    shell,
    toca,
)

EMAIL = "convidado@example.com"
MAILPIT = "http://127.0.0.1:54324/api/v1"
DADOS = json.loads((AQUI / "dados.json").read_text())


def ligacao_do_email():
    for _ in range(30):
        with urllib.request.urlopen(f"{MAILPIT}/messages") as r:
            emails = json.load(r)["messages"]
        if emails:
            with urllib.request.urlopen(f"{MAILPIT}/message/{emails[0]['ID']}") as r:
                corpo = json.load(r)["HTML"]
            return html.unescape(re.search(r'href="([^"]+/verify[^"]+)"', corpo)[1])
        time.sleep(1)
    raise AssertionError("O email de confirmação não chegou.")


class SemSeguir(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *_):
        return None


def destino(ligacao):
    """Para onde o Supabase manda o navegador depois de confirmar o email."""
    try:
        urllib.request.build_opener(SemSeguir).open(ligacao, timeout=30)
    except urllib.error.HTTPError as e:
        return e.headers["Location"]
    raise AssertionError("A ligação do email não redirecionou.")


def percurso(apk):
    instala(apk)
    google_falso.arranca()
    adb("reverse", "tcp:54321", f"tcp:{google_falso.PORTA}")

    abre_app()
    espera("Entrar na Lumina", 120)
    captura("1-entrada")
    passo("A app abre no ecrã de entrada")

    abre(f"{APP}://invite/{DADOS['convite']}")
    toca(espera("Entrar para aceitar"))
    passo("A ligação de convite abre o convite")

    toca(espera("Criar conta"))
    for i, valor in enumerate(["Convidado", EMAIL, "so-para-teste-2"]):
        toca(espera_campos(3)[i])
        shell(f"input text {valor}")
    captura("2-criar-conta")
    toca(espera("Criar conta"))
    espera("enviámos um link")
    captura("3-confirmar-email")
    passo("A conta é criada e a app pede para confirmar o email")

    volta = destino(ligacao_do_email())
    assert volta.startswith(f"{RETORNO}?code="), volta.split("?")[0]
    abre(volta)
    espera("Aceitar convite")
    espera(DADOS["espaco"])
    captura("4-de-volta-ao-convite")
    passo("O email volta à app, com sessão iniciada e no convite certo")

    # O convite já mostra o nome do espaço: só o painel prova que se entrou.
    toca(espera("Aceitar convite"))
    espera("O meu dia")
    espera(DADOS["espaco"])
    captura("5-espaco")
    passo("O convite é aceite e o espaço aparece")

    shell(f"am force-stop {APP}")
    abre_app()
    espera("O meu dia", 120)
    espera(DADOS["espaco"])
    captura("6-reaberta")
    passo("Ao fechar e abrir, a sessão mantém-se")

    # Limpar os dados é mais direto do que procurar o botão de sair.
    shell(f"pm clear {APP}")
    abre_app()
    espera("Entrar na Lumina", 120)
    abre(f"{APP}://invite/{DADOS['convite_google']}")
    toca(espera("Entrar para aceitar"))
    toca(espera("Continuar com o Google"))
    espera_navegador()
    conta = espera(google_falso.BOTAO)
    captura("7-conta-google-falsa")
    passo("O botão do Google abre o navegador na página da conta")

    toca(conta)
    espera("Aceitar convite")
    captura("8-google-de-volta-ao-convite")
    passo("Depois do Google, o navegador volta à app, com sessão e no convite certo")

    toca(espera("Aceitar convite"))
    espera("O meu dia")
    espera(DADOS["espaco"])
    contas = google_falso.contas_criadas(DADOS["servico"])
    assert contas == [google_falso.EMAIL], contas
    passo("O convite é aceite com a conta que veio do Google")

    shell(f"am force-stop {APP}")
    abre_app()
    espera("O meu dia", 120)
    espera(DADOS["espaco"])
    captura("9-google-reaberta")
    passo("Ao fechar e abrir, a sessão do Google mantém-se")


corre(lambda: percurso(sys.argv[1]))
