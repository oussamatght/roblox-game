"""Write uploaded audio asset ids into the game's config.

Input: assets/audio/ids.json, { "<group>/<file>.wav": "rbxassetid://<id>", ... } with paths relative to assets/audio
(e.g. "weapons/fire_pistol.wav", "voice/en_1.wav"). Only ids that were really returned by a Roblox upload belong
there: never invent ids.
Fills Config/Audio.luau slots (matched by the file named in each slot's comment or its table) and the voice sheet
ids in Config/Voices.luau. Prints what it set and which files had no slot.

Usage (repo root):  python tools/audio/apply_ids.py
"""
from __future__ import annotations

import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
IDS = os.path.join(ROOT, "assets", "audio", "ids.json")
AUDIO = os.path.join(ROOT, "src", "ReplicatedStorage", "Shared", "Config", "Audio.luau")
VOICES = os.path.join(ROOT, "src", "ReplicatedStorage", "Shared", "Config", "Voices.luau")
ID_RE = re.compile(r"^rbxassetid://\d+$")

ONE_LINE = {"ui": "ui = {", "radio": "radio = {", "footsteps": "footsteps = {"}
BLOCKS = {"vehicles": "\tvehicles = {", "ambience": "\tambience = {", "world": "\tworld = {"}


def set_audio(lines: list[str], group: str, name: str, aid: str) -> bool:
    # 1) a slot whose comment names the file
    tag = f"-- {group}/{name}.wav"
    for i, line in enumerate(lines):
        if tag in line and '= ""' in line.split("--")[0]:
            code, _, comment = line.partition("--")
            lines[i] = code.replace('= ""', f'= "{aid}"', 1) + "--" + comment
            return True
    # 2) one-line tables: ui / radio / footsteps
    if group in ONE_LINE:
        for i, line in enumerate(lines):
            if ONE_LINE[group] in line:
                new = re.sub(rf"\b{re.escape(name)} = \"[^\"]*\"", f'{name} = "{aid}"', line, count=1)
                if new != line:
                    lines[i] = new
                    return True
    # 3) multi-line blocks: vehicles / ambience / world
    if group in BLOCKS:
        inside = False
        for i, line in enumerate(lines):
            if line.startswith(BLOCKS[group]):
                inside = True
                continue
            if inside and line.strip().startswith("}"):
                break
            if inside and re.match(rf"^\s*{re.escape(name)} = \"[^\"]*\",", line):
                lines[i] = re.sub(r"= \"[^\"]*\"", f'= "{aid}"', line, count=1)
                return True
    return False


def main() -> int:
    if not os.path.exists(IDS):
        print("no", os.path.relpath(IDS, ROOT))
        return 1
    with open(IDS, encoding="utf-8") as f:
        ids: dict[str, str] = json.load(f)
    with open(AUDIO, encoding="utf-8") as f:
        audio = f.read().split("\n")
    with open(VOICES, encoding="utf-8") as f:
        voices = f.read()
    done, missing = 0, []
    for path, aid in sorted(ids.items()):
        if not ID_RE.match(aid):
            print("skip (not an rbxassetid):", path, aid)
            continue
        group, _, file = path.partition("/")
        name = file[:-4] if file.endswith(".wav") else file
        if group == "voice":
            new = re.sub(rf'file = "{re.escape(file)}", id = "[^"]*"', f'file = "{file}", id = "{aid}"', voices)
            ok = new != voices or f'file = "{file}", id = "{aid}"' in voices
            voices = new
        else:
            ok = set_audio(audio, group, name, aid)
        if ok:
            done += 1
        else:
            missing.append(path)
    with open(AUDIO, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(audio))
    with open(VOICES, "w", encoding="utf-8", newline="\n") as f:
        f.write(voices)
    print(f"set {done} ids; no slot for: {missing or 'none'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
