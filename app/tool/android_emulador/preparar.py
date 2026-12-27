"""Prepara o Supabase local do teste no Android simulado.

  config  ajusta backend/supabase/config.jsonc, criado por `supabase init`
  dados   cria a dona do espaço e um convite, e escreve dados.json

Só fala com o Supabase da própria máquina.
"""

import json
import pathlib
import subprocess
import sys
import urllib.request

import google_falso

RAIZ = pathlib.Path(__file__).resolve().parents[3]
API = "http://127.0.0.1:54321"
RETORNO = "pt.indole.lumina://login-callback"
ESPACO = "Casa de teste"


def config():
    ficheiro = RAIZ / "backend/supabase/config.jsonc"
    texto = ficheiro.read_text()
    for antes, depois in [
        ('["https://127.0.0.1:3000"]', f'["{RETORNO}"]'),
        ('"enable_confirmations": false', '"enable_confirmations": true'),
        (
            '"external": {',
            '"external": {\n      "google": {"enabled": true, '
            '"client_id": "falso", "secret": "falso"},\n      '
            '"keycloak": {"enabled": true, "client_id": "falso", '
            f'"secret": "falso", "url": "{google_falso.URL}"}},',
        ),
    ]:
        if antes not in texto:
            sys.exit(f"config.jsonc mudou: falta {antes}")
        texto = texto.replace(antes, depois, 1)
    ficheiro.write_text(texto)


def pedir(caminho, corpo, chave, sessao=None):
    pedido = urllib.request.Request(
        API + caminho,
        data=json.dumps(corpo).encode(),
        headers={
            "apikey": chave,
            "Authorization": f"Bearer {sessao or chave}",
            "Content-Type": "application/json",
            "Prefer": "return=representation",
        },
    )
    with urllib.request.urlopen(pedido, timeout=30) as resposta:
        return json.load(resposta)


def dados():
    saida = subprocess.run(
        ["supabase", "status", "-o", "env"],
        cwd=RAIZ / "backend",
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    env = dict(l.split("=", 1) for l in saida.splitlines() if "=" in l)
    env = {k: v.strip('"') for k, v in env.items()}
    publica, servico = env["ANON_KEY"], env["SERVICE_ROLE_KEY"]

    conta = {"email": "dona@example.com", "password": "so-para-teste-1"}
    dona = pedir(
        "/auth/v1/admin/users", {**conta, "email_confirm": True}, servico
    )
    sessao = pedir("/auth/v1/token?grant_type=password", conta, publica)[
        "access_token"
    ]
    espaco = pedir(
        "/rest/v1/rpc/create_space", {"p_name": ESPACO}, publica, sessao
    )
    convites = [
        pedir(
            "/rest/v1/space_invites",
            {"space_id": espaco, "invited_by": dona["id"], "role": "member"},
            publica,
            sessao,
        )[0]["token"]
        for _ in range(2)
    ]
    destino = pathlib.Path(__file__).with_name("dados.json")
    destino.write_text(
        json.dumps(
            {
                "publica": publica,
                "servico": servico,
                "convite": convites[0],
                "convite_google": convites[1],
                "espaco": ESPACO,
            }
        )
    )


{"config": config, "dados": dados}[sys.argv[1]]()
