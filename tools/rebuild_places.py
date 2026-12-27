#!/usr/bin/env python3
"""
Syncs all edited .luau scripts from src/lobby/ and src/forest/ back into
places/SurviveTheNight_Lobby_v8.rbxlx and places/SurviveTheNight_Forest_v6.rbxlx.
Run from project root: python3 tools/rebuild_places.py
"""
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

AMETHYST_ICON_ID = "rbxassetid://91120331642779"

def sync_place(place_key: str, rbxlx_name: str):
    rbxlx = ROOT / "places" / rbxlx_name
    tree = ET.parse(rbxlx)
    xml_root = tree.getroot()
    src_root = ROOT / "src" / place_key

    luau_files = {}
    for f in src_root.rglob("*.luau"):
        stem = f.name.replace(".server.luau", "").replace(".client.luau", "").replace(".luau", "")
        luau_files[stem] = f.read_text(encoding="utf-8")

    updated = 0
    for cls in ("Script", "LocalScript"):
        for item in xml_root.findall(f".//Item[@class='{cls}']"):
            name_el = item.find("./Properties/string[@name='Name']")
            if name_el is not None and name_el.text in luau_files:
                src_el = item.find("./Properties/ProtectedString[@name='Source']")
                src_el.text = luau_files[name_el.text]
                updated += 1

    icon_synced = 0
    for item in xml_root.findall(".//Item[@class='StringValue']"):
        name_el = item.find("./Properties/string[@name='Name']")
        if name_el is not None and name_el.text == "AmethystIconId":
            val_el = item.find("./Properties/string[@name='Value']")
            if val_el is not None:
                val_el.text = AMETHYST_ICON_ID
                icon_synced += 1

    # Ensure Lighting.Technology = 3 (ShadowMap) so Studio never pops up the deprecated Compatibility->Voxel migration alert
    lighting_fixed = 0
    for lighting_item in xml_root.findall(".//Item[@class='Lighting']"):
        props = lighting_item.find("./Properties")
        if props is not None:
            tech_el = props.find("./token[@name='Technology']")
            if tech_el is None:
                tech_el = ET.SubElement(props, "token", {"name": "Technology"})
            tech_el.text = "3"
            lighting_fixed += 1

    rbxlx.write_text(ET.tostring(xml_root, encoding="unicode"), encoding="utf-8")
    ET.parse(rbxlx)  # verify valid XML
    print(f"[OK] Synced {updated} scripts, {icon_synced} AmethystIconId & {lighting_fixed} Lighting.Technology=ShadowMap into {rbxlx.name}")

if __name__ == "__main__":
    sync_place("lobby", "SurviveTheNight_Lobby_v8.rbxlx")
    sync_place("forest", "SurviveTheNight_Forest_v6.rbxlx")
