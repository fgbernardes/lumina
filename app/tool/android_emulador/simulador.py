"""Comandos partilhados pelos testes no Android simulado. Precisa de adb."""

import pathlib
import re
import subprocess
import time
import xml.etree.ElementTree as ET

AQUI = pathlib.Path(__file__).parent
CAPTURAS = AQUI / "capturas"
APP = "pt.indole.lumina"
RETORNO = f"{APP}://login-callback"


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


def abre_app():
    shell(f"am start -W -n {APP}/.MainActivity")


def passo(texto):
    print(f"OK  {texto}", flush=True)


def instala(apk, *opcoes):
    # O simulador acabado de arrancar é lento e o próprio Android abre avisos
    # («Pixel Launcher isn't responding») por cima da app. Os bloqueios da Lumina
    # continuam a contar: procuram-se no registo, no fim.
    shell("settings put global hide_error_dialogs 1")
    shell("am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS", check=False)
    # O Chrome acabado de instalar pede para configurar uma conta antes de abrir
    # a primeira página.
    shell(
        "echo 'chrome --disable-fre --no-first-run --no-default-browser-check'"
        " > /data/local/tmp/chrome-command-line"
    )
    shell("am set-debug-app --persistent com.android.chrome")
    # E pergunta pelas notificações por cima da página, se não as tiver já.
    shell(
        "pm grant com.android.chrome android.permission.POST_NOTIFICATIONS",
        check=False,
    )
    adb("install", "-r", *opcoes, apk)
    # O registo de origem é curto: numa espera longa perdia-se o que a causou.
    adb("logcat", "-G", "16M")
    adb("logcat", "-c")


def espera_navegador():
    for _ in range(30):
        frente = shell("dumpsys activity activities | grep -m1 ResumedActivity")
        if APP not in frente:
            break
        time.sleep(1)
    assert "chrome" in frente or "browser" in frente, frente


def guarda_registo():
    """Guarda o registo inteiro e o estado da app. Nada aqui esconde a falha."""
    pedidos = {
        "logcat.txt": ["logcat", "-b", "main,system,crash,events", "-d"],
        "processos.txt": ["shell", "ps -A -o PID,PPID,STAT,WCHAN,NAME"],
        "atividades.txt": ["shell", "dumpsys activity activities"],
        "app.txt": ["shell", f"dumpsys activity processes {APP}"],
    }
    for ficheiro, pedido in pedidos.items():
        try:
            (CAPTURAS / ficheiro).write_bytes(adb(*pedido, check=False))
        except subprocess.TimeoutExpired:
            print(f"Sem resposta ao pedir {ficheiro}.", flush=True)
    # Onde está parada cada tarefa da app, se ainda houver processo.
    try:
        adb("root", check=False)
        adb("wait-for-device")
        pilhas = shell(f"for p in $(pidof {APP}); do debuggerd -b $p; done", False)
        (CAPTURAS / "pilhas.txt").write_text(pilhas)
    except subprocess.TimeoutExpired:
        print("Sem resposta ao pedir as pilhas da app.", flush=True)


def corre(percurso):
    """Corre [percurso], confirma que a app não falhou e guarda o que se via."""
    CAPTURAS.mkdir(exist_ok=True)
    try:
        percurso()
        falhas = re.findall(
            rf"FATAL EXCEPTION.*\n.*Process: {re.escape(APP)}|ANR in {re.escape(APP)}",
            adb("logcat", "-d").decode(errors="replace"),
        )
        assert not falhas, "A app foi abaixo ou bloqueou durante o teste."
        passo("A app nunca foi abaixo nem bloqueou")
    except BaseException:
        captura("falha")
        guarda_registo()
        print(adb("logcat", "-b", "crash", "-d").decode(errors="replace"))
        raise
