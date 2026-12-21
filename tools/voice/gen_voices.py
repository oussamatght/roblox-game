"""Generate the spoken voice lines for TASK FORCE ECHO.

Every voiced line (radio transmissions, escort lines, NPC dialogue and barks, traders, recordings, intro/ending
narration) is rendered with the Windows built-in text-to-speech voices (tools/voice/tts.ps1), then given its
character: male characters are pitched down, radio transmissions and recordings go through a band-pass "radio"
filter with a little static, SIGNAL gets a wavering, echoing transmission. Lines are packed into a few long "voice
sheets" per language (assets/audio/voice/<lang>_<n>.wav) so the whole cast costs only a handful of audio uploads;
the game plays one slice of a sheet (Sound.PlaybackRegion). Output: the sheets + the generated
src/ReplicatedStorage/Shared/Config/Voices.luau (offsets; asset ids stay "" until the sheets are uploaded).

Usage (repo root):  python tools/voice/gen_voices.py            (re-packs every line: all sheets change)
                    python tools/voice/gen_voices.py --append   (keeps every existing sheet and offset; only lines
                    that have no voice yet are rendered, into NEW sheets <lang>_<n+1>.wav: upload just those)
Arabic has no installed Windows voice, so Arabic players hear the English voice with Arabic subtitles.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import tempfile
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LOC = os.path.join(ROOT, "src", "ReplicatedStorage", "Shared", "Localization")
STORY = os.path.join(ROOT, "src", "ReplicatedStorage", "Shared", "Config", "Story.luau")
OUT = os.path.join(ROOT, "assets", "audio", "voice")
WORK = os.path.join(tempfile.gettempdir(), "tfe_voice_lines")  # per-line renders (not kept in the repo)
CONFIG_OUT = os.path.join(ROOT, "src", "ReplicatedStorage", "Shared", "Config", "Voices.luau")

RATE = 22050
SHEET_MAX = 330.0  # seconds per sheet (well under the audio length limit, ~14.5 MB as 16-bit mono WAV)
GAP = 0.35
SEED = 1518

VOICES = {
    "en": {"a": "Microsoft Zira Desktop", "b": "Microsoft Hazel Desktop"},
    "fr": {"a": "Microsoft Hortense Desktop", "b": "Microsoft Hortense Desktop"},
}

# character -> (base voice "a"/"b", pitch factor, extra TTS rate). pitch < 1 = deeper (male characters).
CAST = {
    "voss": ("b", 0.93, 0),
    "kessler": ("a", 1.0, 0),
    "okafor": ("a", 0.96, 0),
    "tanaka": ("a", 1.05, 1),
    "lena": ("b", 1.1, 0),
    "signal": ("b", 0.97, -1),
    "anvil": ("a", 0.78, 3),
    "wrench": ("b", 0.8, 3),
    "halvorsen": ("b", 0.76, 2),
    "narrator": ("b", 0.88, 0),
    "survivor": ("a", 0.84, 3),
    "medic": ("b", 1.0, 1),
    "man": ("a", 0.8, 3),
    "man2": ("b", 0.78, 3),
    "woman": ("a", 1.02, 0),
    "woman2": ("b", 1.0, 0),
}

TRADERS = {  # trader shop -> character voice
    "armory": "woman2",
    "medical": "woman",
    "garage": "man",
    "workshop": "woman",
    "mess": "man2",
    "general": "man",
    "outfit": "woman2",
    "store": "man2",
}

LOGS = {  # recording number -> speaker (from the recording titles)
    1: "okafor", 2: "man", 3: "kessler", 4: "signal", 5: "voss", 6: "wrench", 7: "woman", 8: "halvorsen",
    9: "tanaka", 10: "lena", 11: "man2", 12: "man", 13: "man2", 14: "signal", 15: "lena", 16: "man", 17: "halvorsen",
    18: "kessler", 19: "man2", 20: "man", 21: "woman2", 22: "woman", 23: "man2", 24: "man", 25: "halvorsen",
    26: "lena", 27: "kessler", 28: "man", 29: "man2", 30: "signal",
}

ENTRY = re.compile(r"""^\s*\["([^"]+)"\]\s*=\s*("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')\s*,?\s*$""")


def load_loc(lang: str) -> dict[str, str]:
    out: dict[str, str] = {}
    with open(os.path.join(LOC, lang + ".luau"), encoding="utf-8") as f:
        for line in f:
            m = ENTRY.match(line)
            if m:
                raw = m.group(2)[1:-1]
                out[m.group(1)] = raw.replace('\\"', '"').replace("\\'", "'").replace("\\n", " ")
    return out


def story_speakers() -> dict[str, str]:
    with open(STORY, encoding="utf-8") as f:
        text = f.read()
    return {k: who for who, k in re.findall(r'\{\s*"([a-z]+)"\s*,\s*"(r\.[a-z_.]+)"\s*\}', text)}


def cast_for(key: str, story: dict[str, str]) -> tuple[str, str] | None:
    """(character, fx) for a voiced key, or None when the key is not a spoken line. fx: clean / radio / signal."""
    parts = key.split(".")
    if parts[0] == "r":
        if key in story:
            who = story[key]
        elif key.startswith("r.dawn."):
            who = "voss"
        elif key == "r.margaret.done":
            who = "wrench"
        else:
            who = "voss"
        return who, "signal" if who == "signal" else "radio"
    if parts[0] == "esc" and len(parts) == 3:
        return parts[1], "radio"
    if parts[0] == "dlg" and len(parts) == 3 and parts[1] in CAST:
        return parts[1], "clean"
    if key == "dlg.work.none":
        return "voss", "clean"
    if parts[0] == "bark" and len(parts) == 2:
        return parts[1], "clean"
    if parts[0] == "trader" and len(parts) == 3 and parts[1] in TRADERS and re.fullmatch(r"[gb]\d+", parts[2]):
        return TRADERS[parts[1]], "clean"
    if parts[0] == "log" and len(parts) == 3 and parts[2] == "d" and parts[1].isdigit():
        who = LOGS.get(int(parts[1]), "man")
        return who, "signal" if who == "signal" else "radio"
    if parts[0] == "cs" and key != "cs.skip":
        if parts[1] == "kessler":
            return "kessler", "clean"
        return "narrator", "clean"
    if parts[0] == "ending" and len(parts) == 3 and parts[2] == "d":
        return "narrator", "clean"
    return None


def speakable(text: str) -> str:
    # strip speaker prefixes like "Kessler: " used in captions, and symbols the TTS would read aloud
    text = re.sub(r"^[A-Z][a-zA-Z. ]{1,20}:\s+", "", text)
    return text.replace("—", ", ").replace("·", ", ").replace("...", "…").strip()


def read_wav(path: str) -> np.ndarray:
    with wave.open(path, "rb") as w:
        data = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768.0
    return data


def trim(x: np.ndarray) -> np.ndarray:
    idx = np.where(np.abs(x) > 0.012)[0]
    if len(idx) == 0:
        return x
    a = max(0, idx[0] - int(0.03 * RATE))
    b = min(len(x), idx[-1] + int(0.08 * RATE))
    return x[a:b]


def pitch(x: np.ndarray, factor: float) -> np.ndarray:
    if abs(factor - 1) < 1e-3:
        return x
    n = int(len(x) / factor)
    return np.interp(np.arange(n) * factor, np.arange(len(x)), x)


def bandpass(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / RATE)
    mask = np.clip((freqs - lo * 0.7) / (lo * 0.3), 0, 1) * np.clip((hi * 1.3 - freqs) / (hi * 0.3), 0, 1)
    return np.fft.irfft(spec * mask, len(x))


def radio(x: np.ndarray, rng: np.random.Generator) -> np.ndarray:
    y = bandpass(x, 320, 3200)
    y = np.tanh(y * 2.2) / np.tanh(2.2)
    lead = int(0.12 * RATE)
    y = np.concatenate([np.zeros(lead), y, np.zeros(lead)])
    noise = bandpass(rng.normal(0, 1, len(y)), 800, 5000)
    noise /= np.max(np.abs(noise)) + 1e-9
    return y + noise * 0.025


def signal_fx(x: np.ndarray, rng: np.random.Generator) -> np.ndarray:
    t = np.arange(len(x)) / RATE
    y = x * (1 - 0.3 * (0.5 + 0.5 * np.sin(2 * np.pi * 6.5 * t)))
    d = int(0.09 * RATE)
    echo = np.concatenate([np.zeros(d), y[:-d]]) * 0.38
    d2 = int(0.21 * RATE)
    echo2 = np.concatenate([np.zeros(d2), y[:-d2]]) * 0.18
    return radio(y + echo + echo2, rng)


def normalize(x: np.ndarray, peak: float = 0.89) -> np.ndarray:
    m = np.max(np.abs(x))
    return x if m < 1e-9 else x * (peak / m)


def write_wav(path: str, x: np.ndarray) -> None:
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def read_existing() -> dict[str, dict]:
    """Current Config/Voices.luau per language: {"files": [(file, id)], "lines": {key: {sheet, start, dur}}}."""
    out: dict[str, dict] = {}
    if not os.path.exists(CONFIG_OUT):
        return out
    src = open(CONFIG_OUT, encoding="utf-8").read()
    for lang in ("en", "fr"):
        m = re.search(r"\n\t\t\t" + lang + r" = \{(.*?)\n\t\t\t\},", src, re.S)
        if not m:
            continue
        body = m.group(1)
        files = re.findall(r'file = "([^"]+)", id = "([^"]*)"', body)
        lines = {}
        for key, sh, st, du in re.findall(
            r'\["([^"]+)"\] = \{ sheet = (\d+), start = ([\d.]+), dur = ([\d.]+) \}', body
        ):
            lines[key] = {"sheet": int(sh), "start": float(st), "dur": float(du), "who": ""}
        out[lang] = {"files": files, "lines": lines}
    return out


def main() -> int:
    append = "--append" in sys.argv
    os.makedirs(WORK, exist_ok=True)
    story = story_speakers()
    en = load_loc("en")
    rng = np.random.default_rng(SEED)
    manifest: dict[str, dict] = {}
    existing = read_existing() if append else {}
    for lang in ("en", "fr"):
        loc = load_loc(lang)
        old = existing.get(lang, {"files": [], "lines": {}})
        jobs, meta = [], []
        for key in sorted(en):
            c = cast_for(key, story)
            text = loc.get(key) or ""
            if not c or not text or "{" in text:
                continue
            if key in old["lines"]:
                continue  # --append: already voiced in an uploaded sheet
            who, fx = c
            base, pf, extra = CAST.get(who, CAST["man"])
            out = os.path.join(WORK, f"{lang}__{key}.wav")
            jobs.append({"out": out, "voice": VOICES[lang][base], "rate": extra, "text": speakable(text)})
            meta.append((key, who, fx, pf, out))
        job_file = os.path.join(WORK, f"jobs_{lang}.json")
        with open(job_file, "w", encoding="utf-8") as f:
            json.dump(jobs, f, ensure_ascii=False)
        res = subprocess.run(
            ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
             os.path.join(ROOT, "tools", "voice", "tts.ps1"), "-Jobs", job_file],
            capture_output=True, text=True)
        if res.returncode != 0:
            print(res.stdout, res.stderr)
            return 1
        print(lang, res.stdout.strip())
        if not meta:
            manifest[lang] = {"files": [f for f, _ in old["files"]], "lines": dict(old["lines"])}
            print(lang, "nothing new to voice")
            continue
        first = len(old["files"])  # --append: new sheets are numbered after the existing ones
        sheets: list[list[np.ndarray]] = [[]]
        lens = [0.0]
        lines = dict(old["lines"])
        for key, who, fx, pf, out in meta:
            x = trim(read_wav(out))
            x = pitch(x, pf)
            if fx == "radio":
                x = radio(x, rng)
            elif fx == "signal":
                x = signal_fx(x, rng)
            x = normalize(x)
            dur = len(x) / RATE
            if lens[-1] + dur + GAP > SHEET_MAX:
                sheets.append([])
                lens.append(0.0)
            start = lens[-1]
            sheets[-1].append(x)
            sheets[-1].append(np.zeros(int(GAP * RATE)))
            lens[-1] += dur + GAP
            lines[key] = {"sheet": first + len(sheets), "start": round(start, 3), "dur": round(dur, 3), "who": who}
        files = [f for f, _ in old["files"]]
        for i, parts in enumerate(sheets, first + 1):
            name = f"{lang}_{i}.wav"
            write_wav(os.path.join(OUT, name), np.concatenate(parts))
            files.append(name)
            print(lang, "wrote", name)
        manifest[lang] = {"files": files, "lines": lines}
        print(lang, len(meta), "new lines;", len(lines), "lines in", len(files), "sheets", [round(v, 1) for v in lens])
    write_config(manifest)
    return 0


def write_config(manifest: dict) -> None:
    old_ids: dict[str, str] = {}
    if os.path.exists(CONFIG_OUT):
        with open(CONFIG_OUT, encoding="utf-8") as f:
            for file, aid in re.findall(r'file = "([^"]+)", id = "([^"]*)"', f.read()):
                old_ids[file] = aid
    out = [
        "--!strict",
        "-- GENERATED by tools/voice/gen_voices.py (do not edit by hand; re-run the tool). Spoken voice lines:",
        "-- Windows text-to-speech voices given character (pitch, radio filter, SIGNAL effect), packed into voice",
        "-- sheets. A line plays sheet[sheet] from `start` for `dur` seconds (Sound.PlaybackRegion). id = the",
        "-- uploaded sheet's asset id; \"\" = not uploaded yet (the line stays subtitle-only). Arabic falls back to en.",
        "return {",
        '\tschema = { languages = "table", fallback = "string", volume = "number", radioVolume = "number" },',
        "\tdata = {",
        '\t\tfallback = "en",',
        "\t\tvolume = 0.9,",
        "\t\tradioVolume = 0.75,",
        "\t\tlanguages = {",
    ]
    for lang, m in manifest.items():
        out.append(f"\t\t\t{lang} = {{")
        out.append("\t\t\t\tsheets = {")
        for f in m["files"]:
            out.append(f'\t\t\t\t\t{{ file = "{f}", id = "{old_ids.get(f, "")}" }},')
        out.append("\t\t\t\t},")
        out.append("\t\t\t\tlines = {")
        for key in sorted(m["lines"]):
            l = m["lines"][key]
            out.append(f'\t\t\t\t\t["{key}"] = {{ sheet = {l["sheet"]}, start = {l["start"]}, dur = {l["dur"]} }},')
        out.append("\t\t\t\t},")
        out.append("\t\t\t},")
    out += ["\t\t},", "\t},", "}", ""]
    with open(CONFIG_OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))
    print("wrote", os.path.relpath(CONFIG_OUT, ROOT))


if __name__ == "__main__":
    sys.exit(main())
