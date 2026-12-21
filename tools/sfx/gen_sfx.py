"""TASK FORCE ECHO - original procedural sound effects.

Every sound here is synthesized from noise and oscillators by this script: no samples, no recordings,
no third-party audio. The output is original work owned by the project and safe to upload to Roblox.

    python tools/sfx/gen_sfx.py            -> writes assets/audio/<group>/<name>.wav (mono, 44.1 kHz, 16-bit)

After uploading (Creator Hub > Development Items > Audio, or Studio Asset Manager > Bulk Import), paste each
returned "rbxassetid://<id>" into src/ReplicatedStorage/Shared/Config/Audio.luau next to the matching file
name listed in docs/ASSET_MANIFEST.md (section "Original synthesized audio"). Re-running the script with the
same SEED produces byte-identical files.
"""

from __future__ import annotations

import os
import sys
import wave

import numpy as np

SR = 44100
SEED = 15
rng = np.random.default_rng(SEED)
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")


# ---------------------------------------------------------------- building blocks
def t(dur: float) -> np.ndarray:
    return np.arange(int(SR * dur)) / SR


def noise(dur: float) -> np.ndarray:
    return rng.uniform(-1.0, 1.0, int(SR * dur))


def env(dur: float, attack: float, decay: float, hold: float = 0.0) -> np.ndarray:
    x = t(dur)
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    d = np.exp(-np.clip(x - attack - hold, 0, None) / max(decay, 1e-4))
    return a * d


def band(sig: np.ndarray, lo: float, hi: float) -> np.ndarray:
    """Brick-wall band filter in the frequency domain (fine for SFX)."""
    spec = np.fft.rfft(sig)
    f = np.fft.rfftfreq(len(sig), 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    return np.fft.irfft(spec, len(sig))


def tilt(sig: np.ndarray, corner: float) -> np.ndarray:
    """Gentle one-pole style low-pass (1 / sqrt(1 + (f/fc)^2))."""
    spec = np.fft.rfft(sig)
    f = np.fft.rfftfreq(len(sig), 1 / SR)
    spec /= np.sqrt(1 + (f / corner) ** 2)
    return np.fft.irfft(spec, len(sig))


def sweep(dur: float, f0: float, f1: float, shape: str = "sine") -> np.ndarray:
    freq = np.geomspace(max(f0, 1), max(f1, 1), int(SR * dur))
    ph = 2 * np.pi * np.cumsum(freq) / SR
    if shape == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1) - 1
    if shape == "square":
        return np.sign(np.sin(ph))
    return np.sin(ph)


def tone(dur: float, f: float, shape: str = "sine") -> np.ndarray:
    return sweep(dur, f, f, shape)


def pad(sig: np.ndarray, dur: float) -> np.ndarray:
    n = int(SR * dur)
    return np.pad(sig, (0, max(0, n - len(sig))))[:n]


def mix(*parts: tuple[np.ndarray, float]) -> np.ndarray:
    n = max(len(p) for p, _ in parts)
    out = np.zeros(n)
    for p, at in parts:
        i = int(at * SR)
        seg = p[: max(0, n - i)]
        out[i : i + len(seg)] += seg
    return out


def place(dur: float, *parts: tuple[np.ndarray, float]) -> np.ndarray:
    out = np.zeros(int(SR * dur))
    for p, at in parts:
        i = int(at * SR)
        seg = p[: max(0, len(out) - i)]
        out[i : i + len(seg)] += seg
    return out


def drive(sig: np.ndarray, amount: float) -> np.ndarray:
    return np.tanh(sig * amount) / np.tanh(amount)


def loopable(sig: np.ndarray, fade: float = 0.25) -> np.ndarray:
    """Crossfade the tail into the head so the clip loops without a click."""
    n = int(SR * fade)
    head, body, tail = sig[:n], sig[n:-n], sig[-n:]
    w = np.linspace(0, 1, n)
    return np.concatenate([tail * (1 - w) + head * w, body])


def norm(sig: np.ndarray, peak: float = 0.89) -> np.ndarray:
    sig = sig - np.mean(sig)
    m = np.max(np.abs(sig)) or 1.0
    edge = min(len(sig) // 4, int(SR * 0.004))
    if edge > 0:  # tiny fade-in/out: no clicks at the clip edges
        sig[:edge] *= np.linspace(0, 1, edge)
        sig[-edge:] *= np.linspace(1, 0, edge)
    return sig / m * peak


def write(group: str, name: str, sig: np.ndarray, peak: float = 0.89) -> None:
    folder = os.path.join(ROOT, group)
    os.makedirs(folder, exist_ok=True)
    data = (norm(sig.astype(np.float64), peak) * 32767).astype("<i2")
    with wave.open(os.path.join(folder, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    MADE.append(f"{group}/{name}.wav  {len(data) / SR:.2f}s")


MADE: list[str] = []


# ---------------------------------------------------------------- weapons
def shot(dur: float, crack_hi: float, body_f: float, body_amt: float, tail: float, grit: float) -> np.ndarray:
    crack = band(noise(0.03), 1500, crack_hi) * env(0.03, 0.0005, 0.006)
    blast = tilt(noise(dur), 2400) * env(dur, 0.001, 0.035) * 1.2
    thump = sweep(0.18, body_f * 2.2, body_f) * env(0.18, 0.001, 0.05) * body_amt
    room = tilt(noise(dur), 700) * env(dur, 0.01, tail) * 0.35
    return drive(mix((crack, 0), (blast, 0), (thump, 0), (room, 0.004)), grit)


def weapons() -> None:
    write("weapons", "fire_pistol", shot(0.45, 9000, 120, 0.9, 0.09, 2.5))
    write("weapons", "fire_smg", shot(0.32, 10000, 150, 0.6, 0.06, 3.0))
    write("weapons", "fire_assault", shot(0.55, 9000, 95, 1.1, 0.12, 3.2))
    write("weapons", "fire_lmg", shot(0.6, 8000, 80, 1.3, 0.14, 3.6))
    write("weapons", "fire_sniper", shot(1.3, 11000, 60, 1.6, 0.32, 4.0))
    write("weapons", "fire_shotgun", shot(0.9, 6000, 55, 1.8, 0.22, 4.5))
    # launcher: soft pop + rushing air
    pop = sweep(0.2, 180, 60) * env(0.2, 0.001, 0.05)
    rush = band(noise(0.7), 400, 3000) * env(0.7, 0.05, 0.25) * 0.5
    write("weapons", "fire_launcher", mix((pop, 0), (rush, 0.02)))
    # suppressed: dull puff + action clack
    puff = tilt(noise(0.25), 900) * env(0.25, 0.001, 0.03)
    clack = band(noise(0.02), 2000, 6000) * env(0.02, 0.0005, 0.004) * 0.6
    write("weapons", "fire_suppressed", mix((puff, 0), (clack, 0.012)))

    def click(hi: float, dur: float = 0.03, amt: float = 1.0) -> np.ndarray:
        return band(noise(dur), hi * 0.4, hi) * env(dur, 0.0003, dur / 5) * amt

    def slide(dur: float) -> np.ndarray:
        return band(noise(dur), 1500, 5000) * env(dur, dur * 0.3, dur * 0.4) * 0.5

    write("weapons", "empty", place(0.15, (click(7000, 0.02), 0), (click(3500, 0.03, 0.5), 0.008)))
    write(
        "weapons",
        "reload",
        place(
            1.6,
            (click(5000, 0.05), 0.05),
            (slide(0.18), 0.12),
            (tilt(noise(0.08), 800) * env(0.08, 0.001, 0.02), 0.55),
            (click(6000, 0.04, 1.2), 0.62),
            (slide(0.12), 1.15),
            (click(8000, 0.03, 1.3), 1.3),
        ),
    )
    shell = place(0.25, (click(6000, 0.04), 0), (tilt(noise(0.06), 1200) * env(0.06, 0.001, 0.015), 0.07))
    write("weapons", "reload_shell", shell)
    write("weapons", "equip", place(0.5, (slide(0.15), 0), (click(7000, 0.03, 1.2), 0.2), (click(4000, 0.03), 0.3)))
    whoosh = band(noise(0.35), 300, 2500) * np.sin(np.linspace(0, np.pi, int(SR * 0.35))) ** 2
    write("weapons", "melee_swing", whoosh)
    hit = mix((tilt(noise(0.2), 600) * env(0.2, 0.001, 0.03), 0), (sweep(0.15, 140, 70) * env(0.15, 0.001, 0.04), 0))
    write("weapons", "melee_hit", drive(hit, 2))


# ---------------------------------------------------------------- UI
def ui() -> None:
    def blip(f: float, dur: float, shape: str = "sine") -> np.ndarray:
        return tone(dur, f, shape) * env(dur, 0.002, dur / 4)

    write("ui", "click", mix((blip(1800, 0.05), 0), (blip(3600, 0.03) * 0.3, 0)), 0.6)
    write("ui", "hover", blip(2400, 0.03) * 0.5, 0.35)
    write("ui", "notify", place(0.4, (blip(880, 0.15), 0), (blip(1320, 0.2), 0.1)), 0.6)
    lvl = place(1.0, *[(blip(f, 0.35, "square") * 0.3 + blip(f, 0.35), i * 0.12) for i, f in enumerate([523, 659, 784, 1047])])
    write("ui", "levelup", lvl, 0.7)
    write("ui", "hit", band(noise(0.04), 2000, 6000) * env(0.04, 0.0005, 0.008) + blip(2200, 0.04) * 0.5, 0.55)
    write("ui", "headshot", place(0.25, (blip(2600, 0.06), 0), (blip(3900, 0.12), 0.045)), 0.65)
    write("ui", "kill", place(0.3, (blip(1200, 0.08, "square") * 0.4, 0), (blip(1800, 0.18), 0.06)), 0.6)


# ---------------------------------------------------------------- zombies (formant-ish growls, not human speech)
def growl(dur: float, f0: float, f1: float, rough: float, formant: tuple[float, float]) -> np.ndarray:
    jitter = 1 + 0.06 * np.sin(2 * np.pi * 7 * t(dur)) + 0.04 * rng.standard_normal(int(SR * dur)).cumsum() / 400
    freq = np.geomspace(f0, f1, int(SR * dur)) * np.clip(jitter, 0.7, 1.3)
    src = 2 * ((np.cumsum(freq) / SR) % 1) - 1
    src = src + rough * noise(dur)
    voiced = band(src, formant[0], formant[1]) + 0.4 * band(src, 80, formant[0])
    shape = np.sin(np.linspace(0, np.pi, len(voiced))) ** 0.6
    return drive(voiced * shape, 2.5)


def zombies() -> None:
    write("zombies", "idle", growl(1.6, 70, 60, 0.5, (300, 1100)))
    write("zombies", "alert", growl(0.9, 90, 150, 0.7, (400, 1800)))
    write("zombies", "attack", growl(0.6, 120, 80, 0.9, (500, 2200)))
    write("zombies", "hurt", growl(0.35, 160, 110, 0.6, (500, 2000)))
    write("zombies", "death", growl(1.4, 110, 40, 0.6, (250, 1200)))
    roar = growl(2.2, 55, 45, 1.0, (150, 900)) + 0.5 * tilt(noise(2.2), 300) * env(2.2, 0.2, 0.9)
    write("zombies", "boss_roar", roar)


# ---------------------------------------------------------------- vehicles
def vehicles() -> None:
    d = 4.0
    rpm = 32  # firing pulses per second
    pulses = (np.sin(2 * np.pi * rpm * t(d)) > 0.6).astype(float)
    engine = tilt(pulses * (0.6 + 0.4 * noise(d)), 350) + 0.4 * tone(d, rpm * 2, "saw")
    write("vehicles", "engine", loopable(tilt(engine, 500)))
    horn = (tone(0.7, 392, "square") + tone(0.7, 494, "square")) * env(0.7, 0.01, 2, 0.5)
    write("vehicles", "horn", tilt(horn, 1500), 0.7)
    crash = drive(tilt(noise(1.2), 3000) * env(1.2, 0.001, 0.25) + band(noise(1.2), 2000, 8000) * env(1.2, 0.01, 0.5) * 0.6, 3)
    write("vehicles", "crash", crash)
    write("vehicles", "mg", shot(0.35, 8000, 90, 1.0, 0.07, 3.5))
    write("vehicles", "cannon", shot(2.0, 6000, 40, 2.5, 0.6, 5))
    boom = mix((tilt(noise(2.5), 500) * env(2.5, 0.002, 0.6), 0), (sweep(1.0, 90, 30) * env(1.0, 0.002, 0.3) * 1.5, 0))
    write("vehicles", "explode", drive(boom, 3))
    chop = (np.sin(2 * np.pi * 11 * t(d)) ** 8) * tilt(noise(d), 400) * 2 + 0.3 * tilt(noise(d), 200)
    write("vehicles", "rotor", loopable(chop))
    winch = tone(2.0, 140, "saw") * (0.8 + 0.2 * np.sin(2 * np.pi * 9 * t(2.0))) + 0.2 * band(noise(2.0), 1000, 3000)
    write("vehicles", "winch", loopable(tilt(winch, 900)), 0.6)


# ---------------------------------------------------------------- ambience beds (loops, quiet by design)
def bed(dur: float, notes: list[float], dark: float, noise_amt: float, wobble: float, loop: bool = True) -> np.ndarray:
    x = t(dur)
    out = np.zeros(len(x))
    for i, f in enumerate(notes):
        lfo = 1 + wobble * np.sin(2 * np.pi * (0.05 + 0.03 * i) * x)
        out += np.sin(2 * np.pi * f * np.cumsum(lfo) / SR) / (i + 1)
    out += noise_amt * tilt(noise(dur), dark)
    return loopable(out, 1.0) if loop else out


def ambience() -> None:
    write("ambience", "Safe", bed(16, [110, 165, 220], 400, 0.2, 0.002), 0.5)
    write("ambience", "Exploration", bed(16, [98, 147, 196, 294], 300, 0.25, 0.003), 0.5)
    write("ambience", "Tension", bed(16, [55, 58.3, 110], 250, 0.35, 0.006), 0.55)
    pulse = (np.sin(2 * np.pi * 2.2 * t(16)) > 0.9).astype(float)
    combat = bed(16, [73, 110, 146], 600, 0.3, 0.004, False) + tilt(pulse * noise(16), 200) * 1.5
    write("ambience", "Combat", loopable(combat, 1.0), 0.6)
    boss = bed(16, [41, 61.7, 82, 87], 300, 0.4, 0.01, False) + tilt((np.sin(2 * np.pi * 1.1 * t(16)) > 0.95) * noise(16), 150) * 2
    write("ambience", "Boss", loopable(boss, 1.0), 0.65)
    crickets = band(noise(16), 4000, 5200) * ((np.sin(2 * np.pi * 18 * t(16)) > 0.3) * (np.sin(2 * np.pi * 0.7 * t(16)) > 0))
    write("ambience", "Night", loopable(bed(16, [65, 98], 250, 0.3, 0.003, False) + crickets * 0.5, 1.0), 0.45)
    write("ambience", "rain", loopable(band(noise(12), 500, 9000) + 0.6 * tilt(noise(12), 300), 1.0), 0.5)
    gust = 0.5 + 0.5 * np.sin(2 * np.pi * 0.11 * t(14)) * np.sin(2 * np.pi * 0.037 * t(14))
    write("ambience", "wind", loopable(band(noise(14), 150, 1200) * gust, 1.0), 0.5)


# ---------------------------------------------------------------- radio
def radio() -> None:
    sq = band(noise(0.12), 1500, 4000) * env(0.12, 0.002, 0.04) + tone(0.12, 1000) * env(0.12, 0.002, 0.03) * 0.5
    write("radio", "open", sq, 0.6)
    write("radio", "close", place(0.25, (band(noise(0.2), 800, 5000) * env(0.2, 0.002, 0.05), 0)), 0.6)
    write("radio", "static", loopable(band(noise(4), 600, 5000) * (0.7 + 0.3 * noise(4) ** 2), 0.3), 0.4)


# ---------------------------------------------------------------- footsteps
def footsteps() -> None:
    def step(lo: float, hi: float, dur: float, decay: float, extra: np.ndarray | None = None) -> np.ndarray:
        s = band(noise(dur), lo, hi) * env(dur, 0.002, decay) + tilt(noise(dur), 250) * env(dur, 0.001, 0.015) * 0.6
        if extra is not None:
            s = s + pad(extra, dur)
        return s

    write("footsteps", "hard", step(300, 4000, 0.18, 0.02), 0.5)
    ring = sum(tone(0.3, f) * env(0.3, 0.001, 0.08) / (i + 1) for i, f in enumerate([1210, 1870, 2730]))
    write("footsteps", "metal", step(500, 6000, 0.3, 0.02, ring * 0.4), 0.5)
    knock = sweep(0.15, 260, 180) * env(0.15, 0.001, 0.03)
    write("footsteps", "wood", step(200, 2500, 0.2, 0.025, knock * 0.6), 0.5)
    write("footsteps", "dirt", step(150, 2000, 0.22, 0.04), 0.45)
    write("footsteps", "grass", step(1500, 7000, 0.25, 0.06), 0.4)
    write("footsteps", "sand", step(2000, 9000, 0.28, 0.08), 0.4)
    write("footsteps", "snow", step(800, 4000, 0.3, 0.07) * (1 + 0.6 * noise(0.3) ** 4), 0.45)
    slosh = band(noise(0.4), 300, 3000) * np.sin(np.linspace(0, np.pi, int(SR * 0.4)))
    write("footsteps", "water", slosh, 0.5)


# ---------------------------------------------------------------- world
def world() -> None:
    creak = tilt(sweep(0.8, 300, 520, "saw"), 1500) * (0.5 + 0.5 * np.sin(2 * np.pi * 23 * t(0.8)))
    write("world", "doorOpen", creak * np.sin(np.linspace(0, np.pi, len(creak))), 0.6)
    thud = mix((tilt(noise(0.4), 300) * env(0.4, 0.001, 0.06), 0), (sweep(0.3, 120, 60) * env(0.3, 0.001, 0.05), 0))
    write("world", "doorClose", place(0.6, (creak[: int(SR * 0.25)] * 0.4, 0), (thud, 0.2)), 0.7)
    splinter = band(noise(0.9), 1000, 7000) * env(0.9, 0.001, 0.12)
    write("world", "doorBreak", drive(mix((thud * 1.5, 0), (splinter, 0.01)), 2.5))

    def caw(dur: float) -> np.ndarray:
        return band(sweep(dur, 900, 600, "saw") + 0.3 * noise(dur), 700, 3500) * np.sin(np.linspace(0, np.pi, int(SR * dur))) ** 0.5

    write("world", "crow", place(1.4, (caw(0.3), 0), (caw(0.28), 0.45), (caw(0.33), 0.9)), 0.55)
    write("world", "crowFlush", place(1.6, *[(band(noise(0.08), 300, 2500) * env(0.08, 0.005, 0.02), i * 0.09 + 0.05 * rng.random()) for i in range(14)], (caw(0.3), 0.2)), 0.6)
    write("world", "rat", place(1.0, *[(sweep(0.06, 4000 + 300 * i, 5200, "sine") * env(0.06, 0.005, 0.02), 0.1 + i * 0.18) for i in range(4)], (band(noise(0.6), 2000, 6000) * 0.15, 0.2)), 0.4)
    gust = band(noise(3.0), 200, 1800) * np.sin(np.linspace(0, np.pi, int(SR * 3.0))) ** 2
    write("world", "windGust", gust, 0.55)
    buzz = tilt(tone(3.0, 120, "square") + 0.3 * tone(3.0, 240, "saw"), 1200) * (0.85 + 0.15 * (rng.random(int(SR * 3.0)) > 0.995))
    write("world", "lightBuzz", loopable(buzz, 0.3), 0.3)


def main() -> int:
    weapons()
    ui()
    zombies()
    vehicles()
    ambience()
    radio()
    footsteps()
    world()
    for m in MADE:
        print(m)
    print(f"{len(MADE)} files in {os.path.normpath(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
