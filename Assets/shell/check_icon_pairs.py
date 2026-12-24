#!/usr/bin/env python3
"""Check the typed icon registry against the two bundled fonts (requires hb-shape)."""

import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REGISTRY = ROOT / "Qml/Core/Utils/IconMap.qml"
FONTS = {
    "material": ROOT / "Assets/fonts/material/MaterialSymbolsRounded.ttf",
    "phosphor": ROOT / "Assets/fonts/phosphor/Phosphor.ttf",
}
PAIR = re.compile(
    r"readonly property IconPair (?P<name>\w+): IconPair \{(?P<body>[^{}]*)\}"
)


def main():
    if not shutil.which("hb-shape"):
        sys.exit("hb-shape is required (available in the Nix dev shell)")

    source = REGISTRY.read_text(encoding="utf-8")
    pairs = list(PAIR.finditer(source))
    errors = []
    if not pairs or len(pairs) != source.count("property IconPair "):
        errors.append("expected every IconPair property to declare an inline pair")

    glyphs = {family: [] for family in FONTS}
    seen = set()
    for pair in pairs:
        name = pair["name"]
        if name in seen:
            errors.append(f"{name}: duplicate icon ID")
        seen.add(name)

        for family, pattern in (("material", r"[a-z0-9_]+"), ("phosphor", r"[a-z0-9-]+")):
            values = re.findall(rf'^\s*{family}:\s*"({pattern})"\s*$', pair["body"], re.MULTILINE)
            if len(values) != 1:
                errors.append(f"{name}: expected exactly one nonempty {family} ligature")
                continue
            value = values[0]
            glyphs[family].append((name, value))
            if family == "material":
                expected = re.sub(r"_([a-z0-9])", lambda m: m[1].upper(), value)
                if expected in {"delete", "print", "public"}:
                    expected += "Icon"  # Reserved QML identifiers.
                if name != expected:
                    errors.append(f"{name}: expected ID {expected!r} for {value!r}")

    # qmllint reports unknown properties, but warnings do not fail this project's CI.
    # Check registry references here as well so misspelled icon IDs fail the build.
    reference = re.compile(r'//[^\n]*|/\*[\s\S]*?\*/|"(?:\\.|[^"\\])*"|'
                           r"'(?:\\.|[^'\\])*'|\bIconMap\.(\w+)")
    bad_references = []
    for path in sorted((ROOT / "Qml").rglob("*.qml")):
        source = path.read_text(encoding="utf-8")
        for match in reference.finditer(source):
            name = match[1]
            if name is not None and name not in seen and name != "nameFor":
                line = source.count("\n", 0, match.start()) + 1
                bad_references.append(f"{path.relative_to(ROOT)}:{line}: unknown icon ID {name!r}")

    for family, font in FONTS.items():
        if not glyphs[family]:
            continue
        output = subprocess.run(
            ["hb-shape", str(font), "--no-glyph-names", "--text-file=/dev/stdin"],
            input="".join(f"{value}\n" for _, value in glyphs[family]),
            text=True, capture_output=True, check=True,
        ).stdout.splitlines()
        for (name, value), shaped in zip(glyphs[family], output, strict=True):
            if not re.fullmatch(r"\[[1-9][0-9]*=[^|\[\]]+\]", shaped):
                errors.append(f"{name}: {value!r} does not shape to a single {family} glyph")

    if errors or bad_references:
        sys.exit("\n".join([*(f"Qml/Core/Utils/IconMap.qml: {error}" for error in errors), *bad_references]))
    print(f"Verified {len(pairs)} Material Symbols / Phosphor pairs")


if __name__ == "__main__":
    main()
