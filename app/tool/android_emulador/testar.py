"""Percorre a app instalada num Android simulado, como uma pessoa faria.

Convite sem sessão, conta nova, confirmação por email que volta à app, entrada
no espaço, sessão mantida ao fechar e abrir, e saída para o Google.
Uso: testar.py <apk>. Precisa de adb, do Supabase local e de dados.json.
"""

import html
import json
import pathlib
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET

AQUI = pathlib.Path(__file__).parent
CAPTURAS = AQUI / "capturas"
APP = "pt.indole.lumina"
EMAIL = "convidado@example.com"
MAILPIT = "http://127.0.0.1:54324/api/v1"
DADOS = json.loads((AQUI / "dados.json").read_text())


def adb(*args, check=True):
    r = subprocess.run(["adb", *args], capture_output=True, timeout=120)
    if check and r.returncode:
        raise RuntimeError(f"adb {args[0]}: {r.stderr.decode()[:300]}")
    return r.stdout


def shell(comando, check=True):
    return adb("shell", comando, check=check).decode(errors="replace")


def ecra():
    """Os elementos visíveis: (texto, classe, centro)."""
    shell("uiautomator dump /sdcard/ui.xml", check=False)
    try:
        raiz = ET.fromstring(adb("exec-out", "cat", "/sdcard/ui.xml", check=False))
    except ET.ParseError:
        return []
    nos = []
    for n in raiz.iter("node"):
        texto = "\n".join(
            v for v in (n.get("text"), n.get("content-desc"), n.get("hint")) if v
        )
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", n.get("bounds")))
        nos.append((texto, n.get("class"), ((x1 + x2) // 2, (y1 + y2) // 2)))
    return nos


def espera(texto, segundos=60):
    """Espera por um elemento com [texto] e devolve o último que o tenha."""
    fim = time.time() + segundos
    nos = []
    while time.time() < fim:
        nos = ecra()
        certos = [n for n in nos if texto in n[0]]
        if certos:
            return certos[-1]
        time.sleep(1)
    vistos = [n[0] for n in nos if n[0]]
    raise AssertionError(f"Não apareceu «{texto}». No ecrã: {vistos}")


def espera_campos(quantos, segundos=30):
    """Espera por [quantos] campos de texto. Os nomes deles não vêm no ecrã."""
    fim = time.time() + segundos
    while time.time() < fim:
        campos = [n for n in ecra() if n[1] == "android.widget.EditText"]
        if len(campos) == quantos:
            return campos
        time.sleep(1)
    raise AssertionError(f"Esperava {quantos} campos, há {len(campos)}.")


def toca(no):
    shell("input tap {} {}".format(*no[2]))
    time.sleep(1)


def captura(nome):
    (CAPTURAS / f"{nome}.png").write_bytes(adb("exec-out", "screencap", "-p"))


def abre(ligacao):
    """Abre uma ligação sem dizer que app a trata: quem decide é o Android."""
    saida = shell(
        "am start -W -a android.intent.action.VIEW "
        f"-c android.intent.category.BROWSABLE -d '{ligacao}'"
    )
    assert APP in saida, f"A ligação não abriu a Lumina: {saida}"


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


def abre_app():
    shell(f"am start -W -n {APP}/.MainActivity")


def passo(texto):
    print(f"OK  {texto}", flush=True)


def percurso(apk):
    # O simulador acabado de arrancar é lento e o próprio Android abre avisos
    # («Pixel Launcher isn't responding») por cima da app. Os bloqueios da Lumina
    # continuam a contar: procuram-se no registo, no fim.
    shell("settings put global hide_error_dialogs 1")
    shell("am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS", check=False)
    adb("install", "-r", apk)
    adb("reverse", "tcp:54321", "tcp:54321")
    adb("logcat", "-c")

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
    assert volta.startswith(f"{APP}://login-callback?code="), volta.split("?")[0]
    abre(volta)
    espera("Aceitar convite")
    captura("4-de-volta-ao-convite")
    passo("O email volta à app, com sessão iniciada e no convite certo")

    toca(espera("Aceitar convite"))
    espera(DADOS["espaco"])
    captura("5-espaco")
    passo("O convite é aceite e o espaço aparece")

    shell(f"am force-stop {APP}")
    abre_app()
    espera(DADOS["espaco"], 120)
    captura("6-reaberta")
    passo("Ao fechar e abrir, a sessão mantém-se")

    # Limpar os dados é mais direto do que procurar o botão de sair.
    shell(f"pm clear {APP}")
    abre_app()
    toca(espera("Continuar com o Google", 120))
    for _ in range(30):
        frente = shell("dumpsys activity activities | grep -m1 ResumedActivity")
        if APP not in frente:
            break
        time.sleep(1)
    assert "chrome" in frente or "browser" in frente, frente
    time.sleep(5)  # O navegador ainda está a abrir.
    captura("7-google")
    passo("O botão do Google abre o navegador")


def main():
    CAPTURAS.mkdir(exist_ok=True)
    try:
        percurso(sys.argv[1])
        falhas = re.findall(
            rf"FATAL EXCEPTION.*\n.*Process: {re.escape(APP)}|ANR in {re.escape(APP)}",
            adb("logcat", "-d").decode(errors="replace"),
        )
        assert not falhas, "A app foi abaixo ou bloqueou durante o teste."
        passo("A app nunca foi abaixo nem bloqueou")
    except BaseException:
        captura("falha")
        (CAPTURAS / "logcat.txt").write_bytes(
            adb("logcat", "-d", "-t", "2000", check=False)
        )
        raise


main()
