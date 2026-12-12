"""Packs the Luau sources in ../src into a Roblox place file (.rbxlx) that opens in Studio."""
import os
import sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")

_ref = 0


def ref():
    global _ref
    _ref += 1
    return f"RBX{_ref:08X}"


def cdata(source):
    return "<![CDATA[" + source.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def read(rel):
    with open(os.path.join(SRC, rel), encoding="utf-8") as f:
        return f.read()


def script(cls, name, rel):
    return (
        f'<Item class="{cls}" referent="{ref()}"><Properties>'
        f'<string name="Name">{escape(name)}</string>'
        f'<ProtectedString name="Source">{cdata(read(rel))}</ProtectedString>'
        f"</Properties></Item>"
    )


def container(cls, name, children):
    return (
        f'<Item class="{cls}" referent="{ref()}"><Properties>'
        f'<string name="Name">{escape(name)}</string>'
        f"</Properties>{''.join(children)}</Item>"
    )


def build(out_path):
    modules = [
        script("ModuleScript", n, f"server/Modules/{n}.lua")
        for n in ["Analytics", "BlobbyFactory", "DataService", "GameService", "MapBuilder", "MonetizationService"]
    ]
    tree = [
        container("Workspace", "Workspace", []),
        container(
            "ReplicatedStorage",
            "ReplicatedStorage",
            [
                container(
                    "Folder",
                    "Shared",
                    [
                        script("ModuleScript", "Config", "shared/Config.lua"),
                        script("ModuleScript", "Format", "shared/Format.lua"),
                    ],
                )
            ],
        ),
        container(
            "ServerScriptService",
            "ServerScriptService",
            [
                script("Script", "Main", "server/Main.server.lua"),
                container("Folder", "Modules", modules),
            ],
        ),
        container(
            "StarterPlayer",
            "StarterPlayer",
            [
                container(
                    "StarterPlayerScripts",
                    "StarterPlayerScripts",
                    [script("LocalScript", "ClientMain", "client/ClientMain.client.lua")],
                )
            ],
        ),
    ]
    xml = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
        + "".join(tree)
        + "</roblox>"
    )
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(xml)


if __name__ == "__main__":
    build(sys.argv[1])
