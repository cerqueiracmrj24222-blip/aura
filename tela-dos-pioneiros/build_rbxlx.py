#!/usr/bin/env python3
"""Gera o arquivo VanBlox.rbxlx a partir dos scripts em src/.

Uso:  python3 build_rbxlx.py
Saída: VanBlox.rbxlx (abra direto no Roblox Studio)

Faz o mesmo papel do `rojo build`, mas sem precisar instalar nada além
do Python. Se você editar os arquivos .luau, rode de novo para regenerar.
"""

import os
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, "src")
OUT = os.path.join(ROOT, "VanBlox.rbxlx")

_referent = 0


def next_ref():
    global _referent
    _referent += 1
    return f"RBX{_referent}"


def read_source(*path):
    with open(os.path.join(SRC, *path), encoding="utf-8") as handle:
        return handle.read()


def script_item(class_name, name, source):
    return (
        f'<Item class="{class_name}" referent="{next_ref()}">'
        f"<Properties>"
        f'<string name="Name">{escape(name)}</string>'
        f'<ProtectedString name="Source">{escape(source)}</ProtectedString>'
        f"</Properties>"
        f"</Item>"
    )


def folder_item(class_name, name, children):
    return (
        f'<Item class="{class_name}" referent="{next_ref()}">'
        f"<Properties>"
        f'<string name="Name">{escape(name)}</string>'
        f"</Properties>"
        f"{''.join(children)}"
        f"</Item>"
    )


items = []

# Workspace (vazio: o servidor constrói o mundo ao iniciar).
items.append(
    f'<Item class="Workspace" referent="{next_ref()}">'
    "<Properties>"
    '<string name="Name">Workspace</string>'
    '<bool name="StreamingEnabled">false</bool>'
    "</Properties>"
    "</Item>"
)

# ReplicatedStorage/Shared
items.append(
    folder_item(
        "ReplicatedStorage",
        "ReplicatedStorage",
        [
            folder_item(
                "Folder",
                "Shared",
                [
                    script_item("ModuleScript", "Config", read_source("shared", "Config.luau")),
                    script_item("ModuleScript", "Locale", read_source("shared", "Locale.luau")),
                    script_item("ModuleScript", "Remotes", read_source("shared", "Remotes.luau")),
                ],
            )
        ],
    )
)

# ServerScriptService/TelaDosPioneiros
items.append(
    folder_item(
        "ServerScriptService",
        "ServerScriptService",
        [
            folder_item(
                "Folder",
                "TelaDosPioneiros",
                [
                    script_item("Script", "Main", read_source("server", "Main.server.luau")),
                    script_item("ModuleScript", "PixelStore", read_source("server", "PixelStore.luau")),
                    script_item("ModuleScript", "PurchaseHandler", read_source("server", "PurchaseHandler.luau")),
                ],
            )
        ],
    )
)

# StarterPlayer/StarterPlayerScripts/TelaDosPioneirosClient
items.append(
    folder_item(
        "StarterPlayer",
        "StarterPlayer",
        [
            folder_item(
                "StarterPlayerScripts",
                "StarterPlayerScripts",
                [
                    folder_item(
                        "Folder",
                        "TelaDosPioneirosClient",
                        [
                            script_item("LocalScript", "Main", read_source("client", "Main.client.luau")),
                            script_item(
                                "ModuleScript", "CanvasRenderer", read_source("client", "CanvasRenderer.luau")
                            ),
                        ],
                    )
                ],
            )
        ],
    )
)

document = (
    '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
    'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
    + "".join(items)
    + "</roblox>"
)

with open(OUT, "w", encoding="utf-8") as handle:
    handle.write(document)

print(f"Gerado: {OUT} ({os.path.getsize(OUT)} bytes)")
