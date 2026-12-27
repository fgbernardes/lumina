"""Abre o APK assinado num Android simulado e segue o botão do Google.

É o APK que se instala no telemóvel, ligado à produção. Não entra em conta
nenhuma: vai até à página verdadeira do Google e volta como quem cancela.
Uso: testar_assinado.py <apk>. Precisa de adb e de rede.
"""

import base64
import hashlib
import secrets
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

from simulador import (
    APP,
    RETORNO,
    abre_app,
    captura,
    corre,
    ecra,
    espera,
    espera_navegador,
    instala,
    passo,
    shell,
    toca,
)

AUTH = "https://eyksbutypmiavtmfodsf.supabase.co/auth/v1"


class SemSeguir(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *_):
        return None


def redireciona(url):
    try:
        urllib.request.build_opener(SemSeguir).open(url, timeout=30)
    except urllib.error.HTTPError as e:
        if e.headers["Location"]:
            return e.headers["Location"]
        raise
    raise AssertionError("A produção não redirecionou.")


def cancelamento():
    """O endereço a que o Google volta quando a pessoa cancela a entrada."""
    prova = hashlib.sha256(secrets.token_urlsafe(48).encode()).digest()
    google = redireciona(
        f"{AUTH}/authorize?"
        + urllib.parse.urlencode(
            {
                "provider": "google",
                "redirect_to": RETORNO,
                "code_challenge": base64.urlsafe_b64encode(prova).decode().rstrip("="),
                "code_challenge_method": "s256",
            }
        )
    )
    partes = urllib.parse.urlsplit(google)
    assert partes.hostname == "accounts.google.com", partes.hostname
    consulta = urllib.parse.parse_qs(partes.query)
    assert consulta["redirect_uri"] == [f"{AUTH}/callback"], consulta["redirect_uri"]
    return f"{AUTH}/callback?" + urllib.parse.urlencode(
        {"error": "access_denied", "state": consulta["state"][0]}
    )


def percurso(apk):
    volta = redireciona(cancelamento())
    assert volta.startswith(f"{RETORNO}?"), volta.split("?")[0]
    passo("A produção devolve a entrada com o Google à app, e não ao site")

    # O APK só traz o motor da app para arm64, o processador dos telemóveis. O
    # simulador é x86_64 mas sabe traduzir, desde que se lhe diga para o fazer.
    instala(apk, "--abi", "arm64-v8a")
    abre_app()
    espera("Entrar na Lumina", 180)
    botao = espera("Continuar com o Google")
    captura("1-assinado-entrada")
    passo("O APK assinado abre e mostra o botão do Google")

    toca(botao)
    espera_navegador()
    time.sleep(15)
    captura("2-assinado-google")
    textos = "\n".join(n[0] for n in ecra())
    print("Na página:", textos.split("\n")[:40])
    assert "accounts.google.com" in textos, "Não é a página do Google."
    assert "Error 400" not in textos and "Erro 400" not in textos, "Pedido recusado."
    passo("O botão abre a página verdadeira do Google, que aceita o pedido")

    shell(
        "am start -W -a android.intent.action.VIEW -p com.android.chrome "
        f"-d '{cancelamento()}'"
    )
    espera("A entrada foi cancelada")
    captura("3-assinado-de-volta")
    passo("O navegador volta ao APK assinado, que recebe a resposta")


corre(lambda: percurso(sys.argv[1]))
