"""Static cross-checks (no Luau runtime needed). Run: python tools/static_check.py
Checks: service Deps exist, remote names exist in Net/Defs, Config.get names exist, localization key parity,
Loc.t literal keys exist, require(Shared.<path>) targets exist, leftover `_ = x` hacks, TODO markers."""
import re, sys, pathlib
ROOT = pathlib.Path(__file__).resolve().parent.parent / "src"
errs = []
def read(p): return p.read_text(encoding="utf8")
luau = list(ROOT.rglob("*.luau"))

# --- services / controllers
def modules(dir_):
    return {p.stem for p in dir_.glob("*.luau")}
svc = modules(ROOT/"ServerScriptService/Server/Services")
ctl = modules(ROOT/"StarterPlayer/StarterPlayerScripts/Client/Controllers")
for d, names in ((ROOT/"ServerScriptService/Server/Services", svc), (ROOT/"StarterPlayer/StarterPlayerScripts/Client/Controllers", ctl)):
    for p in d.glob("*.luau"):
        m = re.search(r"\.Deps\s*=\s*\{([^}]*)\}", read(p))
        if m:
            for dep in re.findall(r'"(\w+)"', m.group(1)):
                if dep not in names: errs.append(f"{p.name}: missing dependency {dep}")

for d in (ROOT/"ServerScriptService/Server/Services", ROOT/"StarterPlayer/StarterPlayerScripts/Client/Controllers"):
    for p in d.glob("*.luau"):
        t = read(p)
        m = re.search(r"\.Deps\s*=\s*\{([^}]*)\}", t)
        deps = set(re.findall(r'"(\w+)"', m.group(1))) if m else set()
        # E33: LazyDeps = used only at run time (after boot), declared so a cycle in the boot order is avoided
        lz = re.search(r"\.LazyDeps\s*=\s*\{([^}]*)\}", t)
        if lz:
            names_here = svc if "Services" in str(d) else ctl
            for dep in re.findall(r'"(\w+)"', lz.group(1)):
                if dep not in names_here: errs.append(f"{p.name}: missing lazy dependency {dep}")
                deps.add(dep)
        for used in set(re.findall(r"\ball\.(\w+)", t)):
            if used not in deps: errs.append(f"{p.name}: uses all.{used} without declaring it in Deps")

# --- remotes
defs = set()
for p in (ROOT/"ReplicatedStorage/Shared/Net/Defs").glob("*.luau"):
    if p.stem != "init":
        defs |= set(re.findall(r"^\t(\w+) = \{", read(p), re.M))
for p in luau:
    t = read(p)
    for name in re.findall(r'Net\.(?:on|fire|fireAll|invoke)\(\s*(?:player,\s*)?"(\w+)"', t):
        if name not in defs: errs.append(f"{p.name}: unknown remote {name}")

# --- remote security: every client->server def needs a positive rate and burst; defs whose handlers take
#     arguments (detected from Net.on handler signatures) must declare a check.
import collections
defsrc = {}
for p in (ROOT/"ReplicatedStorage/Shared/Net/Defs").glob("*.luau"):
    if p.stem == "init": continue
    # a def's body runs from its "\tName = {" line to the next def line (handles multi-line defs)
    starts = list(re.finditer(r"^\t(\w+) = \{", read(p), re.M))
    text = read(p)
    for i, m in enumerate(starts):
        end = starts[i + 1].start() if i + 1 < len(starts) else len(text)
        defsrc[m.group(1)] = (p.name, text[m.end():end])
handler_args = collections.defaultdict(bool)
for p in luau:
    t = read(p)
    found = re.findall(r'Net\.on\(\s*"(\w+)",\s*function\s*\(([^)]*)\)', t)
    for name, fn in re.findall(r'Net\.on\(\s*"(\w+)",\s*([\w.]+)\s*\)', t):  # handler passed by name
        m = re.search(r"function\s+" + re.escape(fn) + r"\s*\(([^)]*)\)", t)
        if m: found.append((name, m.group(1)))
    for name, params in found:
        if len([x for x in params.split(",") if x.strip()]) > 1: handler_args[name] = True
for name, (fname, body) in defsrc.items():
    if "serverToClient = true" in body: continue
    rate = re.search(r"rate = ([\d.]+)", body); burst = re.search(r"burst = ([\d.]+)", body)
    if not rate or float(rate.group(1)) <= 0 or not burst or float(burst.group(1)) <= 0:
        errs.append(f"{fname}: client remote {name} needs rate > 0 and burst > 0")
    if handler_args[name] and "check =" not in body:
        errs.append(f"{fname}: client remote {name} takes arguments but has no check")

# --- configs
cfg = {p.stem for p in (ROOT/"ReplicatedStorage/Shared/Config").glob("*.luau") if p.stem != "init"}
cfg |= {p.parent.name for p in (ROOT/"ReplicatedStorage/Shared/Config").glob("*/init.luau")}  # a config in a folder (Chapters)
for p in luau:
    for name in re.findall(r'Config\.get\("(\w+)"\)', read(p)):
        if name not in cfg: errs.append(f"{p.name}: unknown config {name}")

# --- localization
loc = {}
for lang in ("en", "ar", "fr"):
    loc[lang] = set(re.findall(r'\["([\w.]+)"\]\s*=', read(ROOT/f"ReplicatedStorage/Shared/Localization/{lang}.luau") + read(ROOT/f"ReplicatedStorage/Shared/Localization/More/{lang}.luau")))
for lang in ("ar", "fr"):
    for k in loc["en"] - loc[lang]: errs.append(f"loc {lang} missing {k}")
    for k in loc[lang] - loc["en"]: errs.append(f"loc {lang} extra {k}")
for p in luau:
    if "Localization" in str(p) or "Tests" in str(p): continue
    for k in re.findall(r'(?:Loc\.t|t)\("([a-z]+\.[\w.]+)"', read(p)):
        if k.endswith("."):
            if not any(x.startswith(k) for x in loc["en"]): errs.append(f"{p.name}: no loc keys with prefix {k}")
            continue
        if k not in loc["en"]: errs.append(f"{p.name}: loc key not in en: {k}")
# nameKey references in configs
for p in (ROOT/"ReplicatedStorage/Shared/Config").rglob("*.luau"):
    for k in re.findall(r'nameKey = "(\w+\.[\w.]+)"', read(p)):
        if k.endswith("."):
            if not any(x.startswith(k) for x in loc["en"]): errs.append(f"{p.name}: no loc keys with prefix {k}")
            continue
        if k not in loc["en"]: errs.append(f"{p.name}: nameKey not localized: {k}")

# --- require paths: require(Shared.A.B) must resolve to A/B.luau or A/B/init.luau
shared = ROOT/"ReplicatedStorage/Shared"
for p in luau:
    for path in re.findall(r"require\(Shared\.([\w.]+)\)", read(p)):
        parts = path.split(".")
        base = shared.joinpath(*parts)
        if not (base.with_suffix(".luau").exists() or (base/"init.luau").exists()):
            errs.append(f"{p.name}: require(Shared.{path}) does not resolve")

# --- RTL (Phase E12): client UI must not hardcode Left/Right text or list alignment. Use Loc.alignStart(),
#     Loc.isRtl() or a UI/Rtl mark; a deliberately fixed alignment (numbers, Studio-only overlays) says "rtl-ok".
CLIENT = ROOT/"StarterPlayer"
for p in CLIENT.rglob("*.luau"):
    lines = read(p).splitlines()
    for n, line in enumerate(lines, 1):
        ctx = line + (lines[n - 2] if n > 1 else "")  # a formatter may wrap "x = Loc.isRtl() and A\n or B"
        if re.search(r"(TextXAlignment|HorizontalAlignment)\.(Left|Right)", line) and not re.search(r"isRtl|alignStart|Rtl\.|rtl-ok|fixAlign", ctx):
            errs.append(f"{p.name}:{n}: hardcoded Left/Right alignment (use Loc.alignStart / Loc.isRtl, or mark rtl-ok)")

# --- smells
for p in luau:
    t = read(p)
    if re.search(r"^\s*_ = \w+", t, re.M): errs.append(f"{p.name}: `_ = x` assignment (unknown global in strict)")
    if "TODO" in t: errs.append(f"{p.name}: TODO left")
    if not t.lstrip().startswith("--!strict"): errs.append(f"{p.name}: missing --!strict")

print("\n".join(errs) if errs else "static check OK")
print(f"{len(luau)} luau files, {len(defs)} remotes, {len(cfg)} configs, {len(loc['en'])} loc keys")
sys.exit(1 if errs else 0)
