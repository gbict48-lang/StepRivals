"""Validates all translations against English.
Usage: python -I tools/validate_l10n.py [repo_root]
Checks per language and per file (app Localizable, app InfoPlist, widget Localizable):
.strings syntax, all keys present, no unknown keys, printf placeholders identical."""
import os, re, sys

root = sys.argv[1] if len(sys.argv) > 1 else "."
SETS = [
    (os.path.join(root, "StepRivals", "Resources"), "Localizable.strings"),
    (os.path.join(root, "StepRivals", "Resources"), "InfoPlist.strings"),
    (os.path.join(root, "Widget", "Resources"), "Localizable.strings"),
]
LANGS = ["nl", "de", "fr", "es", "it", "pt", "tr", "pl", "ru", "ar", "ja", "zh-Hans"]
LINE = re.compile(r'^\s*"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;\s*$')
PH = re.compile(r'%(?:\d+\$)?(?:l?[d@]|%)')


def parse(path):
    out, errors, in_comment = {}, [], False
    with open(path, encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            s = line.strip()
            if in_comment:
                if "*/" in s: in_comment = False
                continue
            if not s or s.startswith("//"): continue
            if s.startswith("/*"):
                if "*/" not in s: in_comment = True
                continue
            m = LINE.match(line.rstrip("\r\n"))
            if not m:
                errors.append(f"{path}:{n}: bad line: {s[:80]}")
                continue
            if m.group(1) in out: errors.append(f"{path}:{n}: duplicate key {m.group(1)}")
            out[m.group(1)] = m.group(2)
    return out, errors


def ph(s):
    # Positional (%1$@) and plain (%@) are equivalent; compare the ordered list of types per position.
    found = PH.findall(s)
    if any("$" in p for p in found):
        return sorted(found)
    return [f"%{i + 1}${p[1:]}" for i, p in enumerate(found)] if len(found) > 1 else found


def same(a, b):
    na, nb = ph(a), ph(b)
    if na == nb: return True
    strip = lambda xs: sorted(re.sub(r'\d+\$', '', x) for x in xs)
    return strip(na) == strip(nb) and (len(na) <= 1 or sorted(na) == sorted(nb))


problems = 0
for res, name in SETS:
    en, errs = parse(os.path.join(res, "en.lproj", name))
    if errs:
        print("\n".join(errs)); problems += len(errs)
    for lang in LANGS:
        path = os.path.join(res, f"{lang}.lproj", name)
        label = f"[{lang}] {os.path.relpath(path, root)}"
        if not os.path.exists(path):
            print(f"{label}: MISSING FILE"); problems += 1; continue
        s, p = parse(path)
        for k, v in en.items():
            if k not in s: p.append(f"missing key {k}")
            elif not same(v, s[k]): p.append(f"placeholder mismatch {k}: {s[k]!r}")
        p += [f"unknown key {k}" for k in s if k not in en]
        print(f"{label}: {'OK' if not p else f'{len(p)} problem(s)'}")
        for x in p[:20]: print("   ", x)
        problems += len(p)

print("TOTAL problems:", problems)
sys.exit(1 if problems else 0)
