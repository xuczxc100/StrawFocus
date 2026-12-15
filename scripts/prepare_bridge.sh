#!/bin/bash
set -euo pipefail
dir="App/BridgeResources"
mkdir -p "$dir"
python3 scripts/build_bridge.py --output "$dir/StrawFocus Bridge.unsigned.shortcut" --bundle-id "${BRIDGE_BUNDLE_ID:-com.strawcoding.strawfocus}" --team-id "${BRIDGE_TEAM_ID:-}"
rm -f "$dir/StrawFocus Bridge.shortcut"
# Prefer a real exported, Apple-signed file reviewed on the intended signing team.
if [[ -f "Shortcuts/StrawFocus Bridge.shortcut" ]]; then
  cp "Shortcuts/StrawFocus Bridge.shortcut" "$dir/StrawFocus Bridge.shortcut"
elif [[ "$(uname -s)" == Darwin ]]; then
  # Hosted macOS runners commonly have no signed-in iCloud identity. Fail closed
  # for import availability, but still package the explicitly marked draft.
  python3 - "$dir" <<'PY'
import pathlib, subprocess, sys
p = pathlib.Path(sys.argv[1])
out = p / "StrawFocus Bridge.shortcut"
try:
    subprocess.run(["/usr/bin/shortcuts", "sign", "--mode", "anyone", "--input", str(p / "StrawFocus Bridge.unsigned.shortcut"), "--output", str(out)], check=True, timeout=60)
except (subprocess.SubprocessError, OSError) as e:
    out.unlink(missing_ok=True)
    print("Apple signing unavailable:", e)
PY
fi
python3 - "$dir" <<'PY'
import pathlib, sys
p = pathlib.Path(sys.argv[1]) / "StrawFocus Bridge.shortcut"
if p.exists() and p.read_bytes()[:4] != b"AEA1":
    p.unlink()
    print("Unexpected signature container; not exposing the file as importable.")
print("Bundled signed candidate:", p.exists())
PY
