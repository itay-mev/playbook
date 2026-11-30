#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

"${PYTHON_BIN:-python3}" - <<'PY'
from pathlib import Path

violations = []
for directory in ("scripts", "scenes", "resources", "tests"):
    for path in sorted(Path(directory).rglob("*.gd")):
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if line != line.rstrip():
                violations.append(f"{path}:{number}: trailing whitespace")
if violations:
    raise SystemExit("\n".join(violations))
PY

find scripts scenes resources tests -type f -name '*.gd' -print0 |
    while IFS= read -r -d '' script; do
        "${GODOT_BIN:-godot}" --headless --path . --script "res://$script" --check-only
    done
