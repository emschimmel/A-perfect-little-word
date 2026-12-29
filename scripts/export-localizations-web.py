#!/usr/bin/env python3
"""Export shared localization/config files to JSON for the WebClient.

Source of truth stays in:
  App/Sources/APerfectLittleWorld/Resources/<lang>.lproj/Localizable.strings
  Shared/Sources/Shared/Resources/game-config.yml

Generated output (not hand-edited):
  WebClient/src/i18n/<lang>.json
  WebClient/src/i18n/index.json
  WebClient/src/config/game-config.json
"""

from __future__ import annotations

import json
import re
from pathlib import Path

try:
    import yaml  # type: ignore
except Exception:  # pragma: no cover
    yaml = None

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "App" / "Sources" / "APerfectLittleWorld" / "Resources"
OUT = ROOT / "WebClient" / "src" / "i18n"
CONFIG_SOURCE = ROOT / "Shared" / "Sources" / "Shared" / "Resources" / "game-config.yml"
CONFIG_OUT = ROOT / "WebClient" / "src" / "config"

LINE_RE = re.compile(r'^\s*"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;\s*$')


def unescape(value: str) -> str:
    return bytes(value, "utf-8").decode("unicode_escape")


def parse_strings(path: Path) -> dict[str, str]:
    data: dict[str, str] = {}
    for raw in path.read_text(encoding="utf-8").splitlines():
        m = LINE_RE.match(raw)
        if not m:
            continue
        key = unescape(m.group(1))
        value = unescape(m.group(2))
        data[key] = value
    return data


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    languages: list[str] = []
    for lproj in sorted(SOURCE.glob("*.lproj")):
        strings = lproj / "Localizable.strings"
        if not strings.exists():
            continue
        lang = lproj.stem
        languages.append(lang)
        data = parse_strings(strings)
        (OUT / f"{lang}.json").write_text(
            json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
            encoding="utf-8",
        )
        print(f"exported {lang}: {len(data)} keys")

    index = {"languages": languages, "default": "en" if "en" in languages else (languages[0] if languages else "en")}
    (OUT / "index.json").write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {OUT / 'index.json'}")

    CONFIG_OUT.mkdir(parents=True, exist_ok=True)
    if yaml is not None:
        config = yaml.safe_load(CONFIG_SOURCE.read_text(encoding="utf-8"))
        (CONFIG_OUT / "game-config.json").write_text(
            json.dumps(config, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        print(f"wrote {CONFIG_OUT / 'game-config.json'}")
    else:
        # Fallback: keep YAML copy so the build stays automatic; web can add a YAML parser later.
        target = CONFIG_OUT / "game-config.yml"
        target.write_text(CONFIG_SOURCE.read_text(encoding="utf-8"), encoding="utf-8")
        print(f"PyYAML not installed; copied {target}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
