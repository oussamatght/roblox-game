"""Phase E13: pre-publish release check.

Reads the Config sources (no Roblox needed) and lists what must change before a public release.
  BLOCKER  something a live server must not ship with (exit code 1)
  NOTE     known gaps that are allowed but should be a conscious choice

Usage: python tools/release_check.py          (validate.ps1 runs it as an advisory step)
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CFG = ROOT / "src" / "ReplicatedStorage" / "Shared" / "Config"


def read(name: str) -> str:
    return (CFG / name).read_text(encoding="utf-8")


def block(src: str, name: str) -> str:
    """Body of `name = { ... }` (brace matched)."""
    m = re.search(r"\b" + re.escape(name) + r"\s*=\s*\{", src)
    if not m:
        return ""
    depth, i = 0, m.end() - 1
    for j in range(i, len(src)):
        if src[j] == "{":
            depth += 1
        elif src[j] == "}":
            depth -= 1
            if depth == 0:
                return src[i + 1 : j]
    return ""


def flag(body: str, key: str) -> str | None:
    m = re.search(r"\b" + re.escape(key) + r"\s*=\s*(true|false)\b", body)
    return m.group(1) if m else None


def main() -> int:
    blockers: list[str] = []
    notes: list[str] = []

    fleet = block(read("Vehicles.luau"), "testFleet")
    enabled, studio_only = flag(fleet, "enabled"), flag(fleet, "studioOnly")
    if enabled == "true" and studio_only == "false":
        blockers.append(
            "Config/Vehicles testFleet: enabled = true and studioOnly = false gives every player free tanks, "
            "helicopters and jets on live servers. Set enabled = false (or studioOnly = true) before publishing."
        )
    elif enabled == "true":
        notes.append("Config/Vehicles testFleet is enabled but Studio-only (live servers refuse it).")

    yard = block(read("Vehicles.luau"), "testYard")
    if flag(yard, "enabled") == "true" and flag(yard, "studioOnly") == "true":
        notes.append("Config/Vehicles testYard is enabled but Studio-only (live servers have no free vehicles).")
    elif flag(yard, "enabled") == "true":
        notes.append(
            "Config/Vehicles testYard is open on live servers: every player can take the free car, tank, helicopter "
            "and plane at Fort Sentinel (owner decision; studioOnly = true closes it)."
        )

    balance = read("Balance.luau")
    admins = block(balance, "adminIds")
    if not re.search(r"\d", re.sub(r"--[^\n]*", "", admins)):
        notes.append("Config/Balance adminIds is empty: the admin console works in Studio only.")
    if flag(balance, "tutorialEnabled") == "false":
        notes.append("Config/Balance tutorialEnabled = false (disabled at the owner's request).")

    audio = re.sub(r"--[^\n]*", "", read("Audio.luau"))
    empty = len(re.findall(r'=\s*""', audio))
    filled = len(re.findall(r'"rbxassetid://\d+"', audio))
    if empty:
        notes.append(f"Config/Audio: {empty} literal sound slots are empty, {filled} filled (per-weapon/zombie slots are generated "
            "from category defaults; empty ones are PLACEHOLDER and silent, see the F7 overlay). Original synthesized "
            "files for every slot are in assets/audio (tools/sfx/gen_sfx.py): upload them and paste the ids.")

    for b in blockers:
        print("BLOCKER  " + b)
    for n in notes:
        print("NOTE     " + n)
    print(f"release check: {len(blockers)} blocker(s), {len(notes)} note(s)")
    return 1 if blockers else 0


if __name__ == "__main__":
    sys.exit(main())
