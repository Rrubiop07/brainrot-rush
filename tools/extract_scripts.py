#!/usr/bin/env python3
"""Extract review copies of Luau scripts from a Studio XML place snapshot."""
from pathlib import Path
import argparse
import json
import re
import shutil
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
SUFFIXES = {"Script": ".server.luau", "LocalScript": ".client.luau", "ModuleScript": ".luau"}


def safe_name(value):
    name = re.sub(r'[^\w .-]', '_', value).strip(' .')
    return name or "Unnamed"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("snapshot", nargs="?", type=Path, default=ROOT / "places/BrainrotRush.rbxlx")
    args = parser.parse_args()
    if not args.snapshot.is_file():
        parser.error("Export the current Studio place to places/BrainrotRush.rbxlx first.")
    tree = ET.parse(args.snapshot)
    if tree.getroot().tag != "roblox":
        parser.error("Expected a Roblox XML place (.rbxlx).")
    staged = ROOT / ".scripts-export-staging"
    if staged.exists():
        shutil.rmtree(staged)
    staged.mkdir()
    manifest, used = [], set()

    def walk(item, ancestors):
        props = item.find("Properties")
        values = {child.attrib.get("name"): child for child in props} if props is not None else {}
        name = values.get("Name")
        name = name.text if name is not None and name.text else item.attrib.get("class", "Unnamed")
        names = ancestors + [name]
        cls = item.attrib.get("class")
        if cls in SUFFIXES:
            source = values.get("Source")
            if source is None:
                raise ValueError("Missing source: " + "/".join(names))
            relative = Path(*(safe_name(n) for n in names[:-1])) / (safe_name(name) + SUFFIXES[cls])
            if str(relative).casefold() in used:
                stem = safe_name(name) + "_" + safe_name(item.attrib.get("referent", str(len(manifest))))
                relative = relative.with_name(stem + SUFFIXES[cls])
            if str(relative).casefold() in used:
                raise ValueError("Duplicate script export path: " + str(relative))
            used.add(str(relative).casefold())
            target = staged / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text((source.text or "").replace("\r\n", "\n"), encoding="utf-8")
            disabled = values.get("Disabled")
            manifest.append({"instance_path": names, "class": cls, "file": "src/" + relative.as_posix(),
                             "disabled": disabled is not None and disabled.text == "true"})
        for child in item.findall("Item"):
            walk(child, names)

    try:
        for item in tree.getroot().findall("Item"):
            walk(item, [])
        if not manifest:
            raise ValueError("Snapshot contains no scripts; existing export was left untouched.")
    except Exception:
        shutil.rmtree(staged)
        raise
    destination = ROOT / "src"
    if destination.exists():
        shutil.rmtree(destination)
    staged.rename(destination)
    (ROOT / "docs").mkdir(exist_ok=True)
    (ROOT / "docs/script-manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Exported {len(manifest)} scripts from {args.snapshot.name}")


if __name__ == "__main__":
    main()
