#!/usr/bin/env python3
"""Validates Zone 01 Cloudinary manifest before APK build."""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "godot_project" / "manifest" / "zone_01_manifest.json"


def main() -> int:
    if not MANIFEST.exists():
        print(f"ERROR: Missing manifest at {MANIFEST}")
        return 1

    data = json.loads(MANIFEST.read_text(encoding="utf-8"))
    assets = data.get("assets", [])
    print(f"Manifest OK: {data.get('zone_id')} ({len(assets)} asset slots)")

    for item in assets:
        url = str(item.get("url", "")).strip()
        if url:
            if not url.startswith("https://"):
                print(f"ERROR: Asset '{item.get('id')}' URL must use https:// -> {url}")
                return 1
            if "<iframe" in url or "embed" in url.lower():
                print(f"ERROR: Asset '{item.get('id')}' must be a direct .glb URL, not an embed link.")
                return 1

    return 0


if __name__ == "__main__":
    sys.exit(main())
