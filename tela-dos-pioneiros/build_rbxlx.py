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


def part_item(class_name, name, size, position, color_rgb, can_collide, extra_props=""):
    """Gera um Part ancorado, liso, na posição dada (sem rotação)."""
    r, g, b = color_rgb
    color_uint = 0xFF000000 + (r << 16) + (g << 8) + b
    sx, sy, sz = size
    px, py, pz = position
    return (
        f'<Item class="{class_name}" referent="{next_ref()}">'
        "<Properties>"
        f'<string name="Name">{escape(name)}</string>'
        '<bool name="Anchored">true</bool>'
        f'<bool name="CanCollide">{"true" if can_collide else "false"}</bool>'
        f'<Vector3 name="size"><X>{sx}</X><Y>{sy}</Y><Z>{sz}</Z></Vector3>'
        f'<CoordinateFrame name="CFrame">'
        f"<X>{px}</X><Y>{py}</Y><Z>{pz}</Z>"
        "<R00>1</R00><R01>0</R01><R02>0</R02>"
        "<R10>0</R10><R11>1</R11><R12>0</R12>"
        "<R20>0</R20><R21>0</R21><R22>1</R22>"
        "</CoordinateFrame>"
        f'<Color3uint8 name="Color3uint8">{color_uint}</Color3uint8>'
        '<token name="Material">272</token>'
        '<token name="TopSurface">0</token>'
        '<token name="BottomSurface">0</token>'
        f"{extra_props}"
        "</Properties>"
        "</Item>"
    )


items = []

# Workspace já com o mundo minimalista visível no Studio. O script do
# servidor só cria estas peças se estiverem faltando (e cria sozinho as
# telas novas que forem habilitadas no Config).
items.append(
    f'<Item class="Workspace" referent="{next_ref()}">'
    "<Properties>"
    '<string name="Name">Workspace</string>'
    '<bool name="StreamingEnabled">false</bool>'
    "</Properties>"
    + part_item("Part", "Chao", (2048, 4, 2048), (0, -2, 0), (248, 248, 248), True)
    + part_item(
        "SpawnLocation",
        "Spawn",
        (12, 1, 12),
        (0, 0.5, 0),
        (240, 240, 240),
        True,
        '<bool name="Neutral">true</bool><int name="Duration">0</int>',
    )
    # Tela dos Pioneiros (mesma posição/tamanho do Config.luau)
    + part_item("Part", "Moldura_pioneiros", (102, 102, 0.5), (0, 75, -139.5), (30, 30, 30), False)
    + part_item("Part", "Tela_pioneiros", (100, 100, 0.5), (0, 75, -140), (255, 255, 255), False)
    + "</Item>"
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
